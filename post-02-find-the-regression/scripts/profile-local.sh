#!/usr/bin/env bash
#
# Record a local py-spy flame graph of the same shared app code while it calls
# the deployed DynamoDB table. CloudWatch Profiles does not support Lambda, so
# this is the language-native fallback for the post.
#
# Requirements: py-spy, AWS credentials, a deployed v2/v3 stack, seeded data.
#
# Usage:
#   AWS_PROFILE=ops-era-tf scripts/profile-local.sh
#   READ_STRATEGY=batch scripts/profile-local.sh
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
INFRA_DIR="${SCRIPT_DIR}/../infra"

if ! command -v py-spy >/dev/null 2>&1; then
  echo "py-spy is not installed. Install it with: pip install py-spy" >&2
  exit 2
fi

AWS_PROFILE="${AWS_PROFILE:-ops-era-tf}"
AWS_REGION="${AWS_REGION:-eu-north-1}"
if command -v aws >/dev/null 2>&1; then
  eval "$(aws configure export-credentials --profile "${AWS_PROFILE}" --format env)"
fi

export AWS_REGION AWS_DEFAULT_REGION="${AWS_REGION}"
export ORDERS_TABLE_NAME="${ORDERS_TABLE_NAME:-$(terraform -chdir="${INFRA_DIR}" output -raw orders_table_name)}"
export READ_STRATEGY="${READ_STRATEGY:-n_plus_one}"
export MAX_PAGE_SIZE="${MAX_PAGE_SIZE:-500}"
export CUSTOMER="${CUSTOMER:-cust-regression}"
export PROFILE_ITERATIONS="${PROFILE_ITERATIONS:-20}"
export PYTHONPATH="${REPO_ROOT}/shared/app"

OUTPUT="${OUTPUT:-${SCRIPT_DIR}/../results/flamegraph-${READ_STRATEGY}.svg}"
mkdir -p "$(dirname "${OUTPUT}")"

echo "profiling READ_STRATEGY=${READ_STRATEGY} customer=${CUSTOMER} table=${ORDERS_TABLE_NAME}"
py-spy record --idle --rate 100 --format flamegraph -o "${OUTPUT}" -- \
  python3 "${SCRIPT_DIR}/profile_once.py"
echo "wrote ${OUTPUT}"
