#!/usr/bin/env bash
#
# Destroy a post's Terraform stack.
#
# Usage:
#   shared/scripts/teardown.sh post-01-instrument-from-zero --tfvars baseline.tfvars
#   shared/scripts/teardown.sh post-01-instrument-from-zero --tfvars tracing.tfvars --yes
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

POST_DIR=""
TFVARS=""
ASSUME_YES=0

usage() {
  sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --tfvars)
      TFVARS="${2:?--tfvars needs a value}"
      shift 2
      ;;
    --yes|-y)
      ASSUME_YES=1
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      if [[ -z "${POST_DIR}" ]]; then
        POST_DIR="$1"
      else
        echo "Unexpected argument: $1" >&2
        usage
        exit 2
      fi
      shift
      ;;
  esac
done

if [[ -z "${POST_DIR}" ]]; then
  usage
  exit 2
fi

if [[ "${POST_DIR}" != /* ]]; then
  POST_DIR="${REPO_ROOT}/${POST_DIR}"
fi

INFRA_DIR="${POST_DIR}/infra"
if [[ ! -d "${INFRA_DIR}" ]]; then
  echo "No infra directory at ${INFRA_DIR}" >&2
  exit 2
fi

if [[ -n "${TFVARS}" && "${TFVARS}" != /* ]]; then
  # terraform -chdir resolves -var-file relative to the working directory.
  TFVARS="${INFRA_DIR}/${TFVARS}"
fi
if [[ -n "${TFVARS}" && ! -f "${TFVARS}" ]]; then
  echo "Var file not found: ${TFVARS}" >&2
  exit 2
fi

command -v terraform >/dev/null 2>&1 || { echo "terraform is not installed" >&2; exit 2; }

echo "About to destroy: ${INFRA_DIR}"
[[ -n "${TFVARS}" ]] && echo "Using var file: ${TFVARS}"

if [[ "${ASSUME_YES}" -ne 1 ]]; then
  read -r -p "Destroy these resources? [y/N] " answer
  case "${answer}" in
    y|Y|yes|YES) ;;
    *) echo "Aborted."; exit 1 ;;
  esac
fi

if [[ -n "${TFVARS}" ]]; then
  terraform -chdir="${INFRA_DIR}" destroy -var-file="${TFVARS}" -auto-approve
else
  terraform -chdir="${INFRA_DIR}" destroy -auto-approve
fi

# Rebuilt on the next plan/apply.
rm -f "${REPO_ROOT}"/shared/infra/modules/lambda_api/build/*.zip 2>/dev/null || true

echo ""
echo "Destroy complete. Check for leftovers that still cost money:"
echo "  - CloudWatch log groups (retention matters)"
echo "  - DynamoDB tables with PITR or backups"
echo "  - The SNS email subscription"
echo "  - Budgets and anomaly monitors"
