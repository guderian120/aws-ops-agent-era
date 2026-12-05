#!/usr/bin/env bash
#
# Inject a deterministic 500 on POST /orders by applying failure.tfvars.
#
# Usage:
#   scripts/fail.sh            # prompts for approval
#   AUTO_APPROVE=1 scripts/fail.sh
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="${SCRIPT_DIR}/../infra"
TFVARS="${TFVARS:-failure.tfvars}"
AUTO_APPROVE="${AUTO_APPROVE:-0}"

ARGS=(-var-file="${TFVARS}")
if [[ "${AUTO_APPROVE}" == "1" ]]; then
  ARGS+=(-auto-approve)
fi

echo "Applying failure injection with ${TFVARS}..."
terraform -chdir="${INFRA_DIR}" apply "${ARGS[@]}"
echo ""
echo "Failure injection active (FAIL_MODE=error). Recover with scripts/recover.sh."
