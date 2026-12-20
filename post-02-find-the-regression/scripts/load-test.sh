#!/usr/bin/env bash
#
# Load test the list route for the seeded customer.
#
# Usage:
#   API_URL=https://abc.execute-api.eu-north-1.amazonaws.com LABEL=v1 scripts/load-test.sh
#   scripts/load-test.sh https://abc.execute-api.eu-north-1.amazonaws.com
#
# Environment:
#   REQUESTS     number of requests (default 100)
#   CONCURRENCY  parallel workers (default 2)
#   CUSTOMER     seeded customer id (default cust-regression)
#   LABEL        label stored in the CSV (default run)
#   OUTPUT       CSV path (default results/<label>.csv)
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

API_URL="${API_URL:-}"
if [[ $# -gt 0 && "$1" != -* ]]; then
  API_URL="$1"
  shift
fi

if [[ -z "${API_URL}" ]]; then
  echo "Set API_URL or pass the API URL as the first argument." >&2
  echo "Example: API_URL=https://abc.execute-api.eu-north-1.amazonaws.com scripts/load-test.sh" >&2
  exit 2
fi

REQUESTS="${REQUESTS:-100}"
CONCURRENCY="${CONCURRENCY:-2}"
CUSTOMER="${CUSTOMER:-cust-regression}"
LABEL="${LABEL:-run}"
OUTPUT="${OUTPUT:-${SCRIPT_DIR}/../results/${LABEL}.csv}"

mkdir -p "$(dirname "${OUTPUT}")"

exec python3 "${REPO_ROOT}/shared/scripts/load_test.py" \
  --url "${API_URL}" \
  --path "/orders?customer=${CUSTOMER}" \
  --method GET \
  --requests "${REQUESTS}" \
  --concurrency "${CONCURRENCY}" \
  --label "${LABEL}" \
  --output "${OUTPUT}" \
  "$@"
