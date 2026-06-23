#!/usr/bin/env bash
# =============================================================================
#  admin-bootstrap.sh   (ADMIN / SE — run ONCE before the lab)
# -----------------------------------------------------------------------------
#  Provisions per-participant isolation for the "GitHub Copilot CLI for Azure
#  Infra Ops" hands-on lab, using the strict permission model (Option B):
#
#    For each participant it creates / ensures:
#      * an isolated resource group   rg-copilotlab-<id>   (tagged)
#      * a monthly Budget + email alert on that RG          (best-effort)
#      * role assignments:
#          - Reader                @ subscription   (can VIEW everything)
#          - Cost Management Reader @ subscription   (cost analysis; best-effort)
#          - Contributor           @ the lab RG      (WRITES confined to the RG)
#          - Resource Policy Contributor @ the lab RG (assign audit policy in M5;
#                                                      Contributor alone can't)
#
#  Net effect: a participant can look across the production subscription but can
#  only CREATE / CHANGE / DELETE inside their own rg-copilotlab-<id>.
#
#  Participants are read from a CSV with two columns:  id,assignee
#      id        short handle -> RG suffix (lowercase letters/digits), e.g. "kim"
#      assignee  Entra user (email / UPN) or objectId to grant access to
#
#  Usage:
#    ./admin-bootstrap.sh --subscription <SUB_ID> \
#        [--location koreacentral] [--participants participants.csv] \
#        [--budget 5] [--alert-email you@contoso.com] [--dry-run]
# =============================================================================
set -euo pipefail

LOCATION="koreacentral"
CSV="participants.csv"
BUDGET="5"
ALERT_EMAIL=""
SUBSCRIPTION=""
DRY_RUN="false"

usage() { sed -n '2,40p' "$0"; exit "${1:-0}"; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    --subscription) SUBSCRIPTION="${2:-}"; shift 2;;
    --location)     LOCATION="${2:-}"; shift 2;;
    --participants) CSV="${2:-}"; shift 2;;
    --budget)       BUDGET="${2:-}"; shift 2;;
    --alert-email)  ALERT_EMAIL="${2:-}"; shift 2;;
    --dry-run)      DRY_RUN="true"; shift;;
    -h|--help)      usage 0;;
    *) echo "Unknown option: $1" >&2; usage 1;;
  esac
done

# ---- run(): echo the command; execute it unless --dry-run ----
run() {
  echo "  + $*"
  if [[ "$DRY_RUN" == "true" ]]; then return 0; fi
  "$@"
}

# ---- assign_role(): idempotent role assignment (tolerates "already exists") ----
assign_role() {
  local assignee="$1" role="$2" scope="$3"
  echo "  + az role assignment create --assignee '$assignee' --role '$role' --scope '$scope'"
  if [[ "$DRY_RUN" == "true" ]]; then return 0; fi
  local err
  if err=$(az role assignment create --assignee "$assignee" --role "$role" \
            --scope "$scope" --only-show-errors 2>&1 >/dev/null); then
    return 0
  fi
  if echo "$err" | grep -qiE "already exists|RoleAssignmentExists"; then
    echo "    (already assigned)"
  else
    echo "    WARN: could not assign '$role' to '$assignee': $err" >&2
  fi
}

# ----------------------------- preflight -------------------------------------
command -v az >/dev/null || { echo "ERROR: Azure CLI (az) not found." >&2; exit 1; }
az account show >/dev/null 2>&1 || { echo "ERROR: run 'az login' first." >&2; exit 1; }
[[ -n "$SUBSCRIPTION" ]] || { echo "ERROR: --subscription <SUB_ID> is required." >&2; exit 1; }
[[ -f "$CSV" ]] || { echo "ERROR: participants file '$CSV' not found (columns: id,assignee)." >&2; exit 1; }

echo "Setting active subscription..."
run az account set --subscription "$SUBSCRIPTION"
SUB_SCOPE="/subscriptions/${SUBSCRIPTION}"
EXPIRY="$(date -u +%Y-%m-%d)"
BUDGET_START="$(date -u +%Y-%m-01)"
BUDGET_END="$(( $(date -u +%Y) + 1 ))-$(date -u +%m)-01"

echo "=============================================================="
echo " Lab bootstrap   subscription=$SUBSCRIPTION   location=$LOCATION"
echo " participants=$CSV   budget=\$$BUDGET   dry-run=$DRY_RUN"
echo "=============================================================="

# --------------------------- per participant ---------------------------------
# CSV format: id,assignee  (lines starting with # and the header are skipped)
while IFS=, read -r ID ASSIGNEE _rest; do
  ID="$(echo "${ID:-}" | tr -d '[:space:]')"
  ASSIGNEE="$(echo "${ASSIGNEE:-}" | tr -d '[:space:]')"
  [[ -z "$ID" || "${ID:0:1}" == "#" ]] && continue
  [[ "$ID" == "id" ]] && continue   # header row

  RG="rg-copilotlab-${ID}"
  echo
  echo "--- participant '$ID'  ->  $RG   (assignee: ${ASSIGNEE:-<none>}) ---"

  run az group create -n "$RG" -l "$LOCATION" \
      --tags lab=copilot-cli-infra-ops owner="$ID" expiry="$EXPIRY" >/dev/null

  RG_SCOPE="${SUB_SCOPE}/resourceGroups/${RG}"

  # Budget on the RG scope (best-effort: CLI surface varies across versions).
  if [[ -n "$ALERT_EMAIL" ]]; then
    echo "  + az consumption budget create (RG=$RG, amount=$BUDGET)"
    if [[ "$DRY_RUN" != "true" ]]; then
      az consumption budget create \
        --budget-name "budget-${ID}" --amount "$BUDGET" --category Cost \
        --time-grain Monthly --start-date "$BUDGET_START" --end-date "$BUDGET_END" \
        --resource-group "$RG" --only-show-errors >/dev/null 2>&1 \
        || echo "    WARN: budget not created automatically — set a \$$BUDGET RG budget in the portal." >&2
    fi
  else
    echo "  (skip budget: pass --alert-email to enable; or set one in the portal)"
  fi

  # Role assignments (skip if no assignee provided).
  if [[ -n "$ASSIGNEE" ]]; then
    assign_role "$ASSIGNEE" "Reader" "$SUB_SCOPE"
    assign_role "$ASSIGNEE" "Cost Management Reader" "$SUB_SCOPE"
    assign_role "$ASSIGNEE" "Contributor" "$RG_SCOPE"
    # M5 assigns a built-in AUDIT policy at the RG. Contributor excludes
    # Microsoft.Authorization/*/Write, so grant policy rights at the RG scope only.
    assign_role "$ASSIGNEE" "Resource Policy Contributor" "$RG_SCOPE"
  else
    echo "  WARN: no assignee in CSV for '$ID' — RG created but no access granted." >&2
  fi
done < "$CSV"

echo
echo "Done. Review the resource groups:  az group list --query \"[?tags.lab=='copilot-cli-infra-ops'].name\" -o tsv"
echo "Teardown after the lab:            ./cleanup.sh --rg rg-copilotlab-<id>   (per participant)"
