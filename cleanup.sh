#!/usr/bin/env bash
# =============================================================================
#  cleanup.sh   (run at the END of the lab — frees all cost)
# -----------------------------------------------------------------------------
#  Deletes ONLY your isolated lab resource group. As a safety guard it refuses
#  to delete anything whose name does not start with 'rg-copilotlab-'.
#
#  Usage:   ./cleanup.sh --rg rg-copilotlab-<id> [--yes] [--wait]
# =============================================================================
set -euo pipefail

LAB_RG="${LAB_RG:-}"
ASSUME_YES="false"
WAIT="false"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --rg)   LAB_RG="${2:-}"; shift 2;;
    --yes)  ASSUME_YES="true"; shift;;
    --wait) WAIT="true"; shift;;
    -h|--help) sed -n '2,11p' "$0"; exit 0;;
    *) echo "Unknown option: $1" >&2; exit 1;;
  esac
done

[[ -n "$LAB_RG" ]] || { echo "ERROR: --rg rg-copilotlab-<id> is required." >&2; exit 1; }

# ---- SAFETY GUARD: only ever delete lab resource groups --------------------
if [[ "$LAB_RG" != rg-copilotlab-* ]]; then
  echo "REFUSED: '$LAB_RG' does not start with 'rg-copilotlab-'." >&2
  echo "This script only deletes lab resource groups, never production ones." >&2
  exit 2
fi

command -v az >/dev/null || { echo "ERROR: az not found." >&2; exit 1; }
az account show >/dev/null 2>&1 || { echo "ERROR: run 'az login' first." >&2; exit 1; }

if ! az group show -n "$LAB_RG" >/dev/null 2>&1; then
  echo "Nothing to do: resource group '$LAB_RG' does not exist (already clean)."
  exit 0
fi

echo "About to DELETE resource group: $LAB_RG"
az resource list -g "$LAB_RG" --query "[].{name:name,type:type}" -o table 2>/dev/null || true

if [[ "$ASSUME_YES" != "true" ]]; then
  read -r -p "Type the RG name to confirm deletion: " CONFIRM
  [[ "$CONFIRM" == "$LAB_RG" ]] || { echo "Confirmation did not match. Aborted."; exit 1; }
fi

if [[ "$WAIT" == "true" ]]; then
  az group delete -n "$LAB_RG" --yes
  az group show -n "$LAB_RG" >/dev/null 2>&1 \
    && { echo "WARN: '$LAB_RG' still present." >&2; exit 1; } \
    || echo "Deleted. '$LAB_RG' is gone — cost returns to \$0."
else
  az group delete -n "$LAB_RG" --yes --no-wait
  echo "Deletion started for '$LAB_RG' (running in background)."
  echo "Verify later with:  az group show -n $LAB_RG   (should error once removed)"
fi
