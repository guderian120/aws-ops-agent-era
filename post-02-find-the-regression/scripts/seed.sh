#!/usr/bin/env bash
#
# Seed one customer with enough orders for the list route to show the N+1 gap.
#
# Usage:
#   API_URL=https://abc.execute-api.eu-north-1.amazonaws.com scripts/seed.sh
#   scripts/seed.sh https://abc.execute-api.eu-north-1.amazonaws.com
#
# Environment:
#   COUNT     number of orders to create (default 500)
#   CUSTOMER  customer id (default cust-regression)
#
set -euo pipefail

API_URL="${API_URL:-}"
if [[ $# -gt 0 && "$1" != -* ]]; then
  API_URL="$1"
  shift
fi

if [[ -z "${API_URL}" ]]; then
  echo "Set API_URL or pass the API URL as the first argument." >&2
  exit 2
fi

COUNT="${COUNT:-500}"
CUSTOMER="${CUSTOMER:-cust-regression}"
URL="${API_URL%/}/orders"

echo "seeding ${COUNT} orders for ${CUSTOMER} at ${URL}"
for index in $(seq 1 "${COUNT}"); do
  curl -fsS -X POST "${URL}" \
    -H 'content-type: application/json' \
    -d "{\"customer\":\"${CUSTOMER}\",\"amount\":${index},\"note\":\"seed ${index}\"}" \
    >/dev/null
done
echo "seeded ${COUNT} orders"
