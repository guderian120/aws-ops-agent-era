#!/usr/bin/env bash
#
# Revert failure injection by re-applying the instrumented stack.
#
# Usage:
#   scripts/recover.sh            # prompts for approval
#   AUTO_APPROVE=1 scripts/recover.sh
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="${SCRIPT_DIR}/../infra"
TFVARS="${TFVARS:-tracing.tfvars}"
AUTO_APPROVE="${AUTO_APPROVE:-0}"

ARGS=(-var-file="${TFVARS}")
if [[ "${AUTO_APPROVE}" == "1" ]]; then
  ARGS+=(-auto-approve)
fi

echo "Recovering with ${TFVARS}..."
terraform -chdir="${INFRA_DIR}" apply "${ARGS[@]}"
echo ""
echo "Recovered. FAIL_MODE is back to off."
