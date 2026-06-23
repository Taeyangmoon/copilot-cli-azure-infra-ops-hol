#!/usr/bin/env bash
# =============================================================================
#  precheck.sh   (PARTICIPANT — run before the lab starts)
# -----------------------------------------------------------------------------
#  Verifies your machine and account are ready for the GitHub Copilot CLI
#  Azure infra-ops lab. It only READS — it changes nothing.
#
#  Usage:   ./precheck.sh [--rg rg-copilotlab-<id>]
# =============================================================================
set -uo pipefail   # NOTE: no 'e' — we want every check to run and report.

LAB_RG="${LAB_RG:-}"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --rg) LAB_RG="${2:-}"; shift 2;;
    -h|--help) sed -n '2,12p' "$0"; exit 0;;
    *) echo "Unknown option: $1" >&2; exit 1;;
  esac
done

PASS=0; FAIL=0; WARN=0
ok()   { echo "  [ OK ]  $*"; PASS=$((PASS+1)); }
bad()  { echo "  [FAIL]  $*"; FAIL=$((FAIL+1)); }
warn() { echo "  [WARN]  $*"; WARN=$((WARN+1)); }

echo "=== GitHub Copilot CLI Infra Ops — pre-flight check ==="

# 1) Required tooling --------------------------------------------------------
echo "-- tools --"
if command -v copilot >/dev/null 2>&1; then ok "copilot CLI: $(copilot --version 2>/dev/null | head -1)"; \
  else bad "copilot CLI not found — install GitHub Copilot CLI"; fi
if command -v az >/dev/null 2>&1; then ok "Azure CLI: $(az version --query '\"azure-cli\"' -o tsv 2>/dev/null)"; \
  else bad "Azure CLI (az) not found"; fi
if command -v node >/dev/null 2>&1; then ok "Node.js: $(node -v)"; else warn "Node.js not found (Copilot CLI may need it)"; fi
if command -v git >/dev/null 2>&1; then ok "git: $(git --version | awk '{print $3}')"; else warn "git not found"; fi
if command -v ssh-keygen >/dev/null 2>&1; then ok "ssh-keygen present (needed for the VM key)"; else warn "ssh-keygen not found"; fi

# 2) Azure sign-in & subscription -------------------------------------------
echo "-- azure sign-in --"
if az account show >/dev/null 2>&1; then
  SUB_NAME=$(az account show --query name -o tsv 2>/dev/null)
  SUB_ID=$(az account show --query id -o tsv 2>/dev/null)
  ok "Signed in — subscription: ${SUB_NAME} (${SUB_ID})"
else
  bad "Not signed in — run: az login"
fi

# 3) Read access across the subscription (Reader role) -----------------------
echo "-- read access (Reader) --"
if az group list --query "[0].name" -o tsv >/dev/null 2>&1; then
  ok "Can list resource groups (subscription read works)"
else
  warn "Could not list resource groups — confirm your Reader role"
fi

# 4) Your isolated lab resource group ----------------------------------------
echo "-- lab resource group --"
if [[ -z "$LAB_RG" ]]; then
  warn "No --rg provided. Re-run as: ./precheck.sh --rg rg-copilotlab-<your-id>"
else
  if az group show -n "$LAB_RG" >/dev/null 2>&1; then
    ok "Lab RG '$LAB_RG' exists and is visible"
    # Light, non-mutating write probe: validate (not deploy) an empty template.
    if az deployment group validate -g "$LAB_RG" \
         --template-content '{"$schema":"https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#","contentVersion":"1.0.0.0","resources":[]}' \
         >/dev/null 2>&1; then
      ok "Contributor write access to '$LAB_RG' confirmed (validate passed)"
    else
      warn "Could not validate a deployment in '$LAB_RG' — confirm Contributor on the RG"
    fi
  else
    bad "Lab RG '$LAB_RG' not found/visible — ask the instructor to bootstrap it"
  fi
fi

# 5) Network reachability ----------------------------------------------------
echo "-- network --"
probe() { # name url
  local code; code=$(curl -s -o /dev/null -w "%{http_code}" -m 12 "$2" 2>/dev/null)
  if [[ "$code" =~ ^(2|3|4)[0-9][0-9]$ ]]; then ok "$1 reachable (HTTP $code)"; \
    else bad "$1 NOT reachable (got '$code') — check firewall/proxy"; fi
}
probe "GitHub API"        "https://api.github.com"
probe "Azure management"  "https://management.azure.com/"
probe "Entra login"       "https://login.microsoftonline.com/"

# Summary --------------------------------------------------------------------
echo "============================================================"
echo "  PASS=$PASS  WARN=$WARN  FAIL=$FAIL"
if [[ "$FAIL" -gt 0 ]]; then
  echo "  -> Resolve the [FAIL] items before the lab."; exit 1
else
  echo "  -> You're ready. See you in the lab!"; exit 0
fi
