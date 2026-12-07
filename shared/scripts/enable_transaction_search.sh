#!/usr/bin/env bash
#
# Enable, inspect, or revert CloudWatch Transaction Search for the current account.
#
# This implements the documented API flow:
#   1. logs:PutResourcePolicy so xray.amazonaws.com can write to aws/spans
#   2. xray:UpdateTraceSegmentDestination -> CloudWatchLogs
#   3. xray:UpdateIndexingRule -> Default (index a small percentage)
#
# Spans can take ~10 minutes to become searchable after enabling.
#
# Usage:
#   shared/scripts/enable_transaction_search.sh --status
#   shared/scripts/enable_transaction_search.sh --apply --region eu-north-1 --index-percentage 1
#   shared/scripts/enable_transaction_search.sh --revert --region eu-north-1
#
# Requires: awscli v2, jq-free (uses python3 for JSON), and IAM permissions for
# the actions listed in the Transaction Search getting-started docs.
#
set -euo pipefail

REGION="${AWS_REGION:-${AWS_DEFAULT_REGION:-eu-north-1}}"
INDEX_PERCENTAGE="1"
ACTION="status"
ASSUME_YES=0
POLICY_NAME="OpsAgentEraTransactionSearch"

usage() {
  sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --apply) ACTION="apply"; shift ;;
    --revert) ACTION="revert"; shift ;;
    --status) ACTION="status"; shift ;;
    --region) REGION="${2:?--region needs a value}"; shift 2 ;;
    --index-percentage) INDEX_PERCENTAGE="${2:?--index-percentage needs a value}"; shift 2 ;;
    --yes|-y) ASSUME_YES=1; shift ;;
    --help|-h) usage; exit 0 ;;
    *) echo "Unexpected argument: $1" >&2; usage; exit 2 ;;
  esac
done

command -v aws >/dev/null 2>&1 || { echo "awscli is not installed" >&2; exit 2; }

account_id() {
  aws sts get-caller-identity --query Account --output text
}

status() {
  aws xray get-trace-segment-destination --region "${REGION}"
}

POLICY_FILE=""

cleanup() {
  if [[ -n "${POLICY_FILE}" && -f "${POLICY_FILE}" ]]; then
    rm -f "${POLICY_FILE}"
  fi
}

apply() {
  local account
  account="$(account_id)"
  POLICY_FILE="$(mktemp)"
  trap cleanup EXIT

  python3 - "${account}" "${REGION}" >"${POLICY_FILE}" <<'PY'
import json
import sys

account, region = sys.argv[1], sys.argv[2]
policy = {
    "Version": "2012-10-17",
    "Statement": [
        {
            "Sid": "TransactionSearchXRayAccess",
            "Effect": "Allow",
            "Principal": {"Service": "xray.amazonaws.com"},
            "Action": "logs:PutLogEvents",
            "Resource": [
                "arn:aws:logs:{region}:{account}:log-group:aws/spans:*".format(region=region, account=account),
                "arn:aws:logs:{region}:{account}:log-group:/aws/application-signals/data:*".format(region=region, account=account),
            ],
            "Condition": {
                "ArnLike": {"aws:SourceArn": "arn:aws:xray:{region}:{account}:*".format(region=region, account=account)},
                "StringEquals": {"aws:SourceAccount": account},
            },
        }
    ],
}
print(json.dumps(policy))
PY

  echo "Account: ${account}  Region: ${REGION}"
  echo "1/3 Installing CloudWatch Logs resource policy '${POLICY_NAME}'..."
  aws logs put-resource-policy \
    --policy-name "${POLICY_NAME}" \
    --policy-document "file://${POLICY_FILE}" \
    --region "${REGION}"

  echo "2/3 Switching trace segment destination to CloudWatchLogs..."
  local destination_output
  if ! destination_output="$(aws xray update-trace-segment-destination \
    --destination CloudWatchLogs \
    --region "${REGION}" 2>&1)"; then
    if [[ "${destination_output}" == *"already set to CloudWatchLogs"* ]]; then
      echo "Destination is already CloudWatchLogs."
    else
      echo "${destination_output}" >&2
      exit 1
    fi
  fi

  echo "3/3 Indexing ${INDEX_PERCENTAGE}% of spans..."
  aws xray update-indexing-rule \
    --name "Default" \
    --rule "{\"Probabilistic\":{\"DesiredSamplingPercentage\":${INDEX_PERCENTAGE}}}" \
    --region "${REGION}"

  echo ""
  echo "Done. Spans may take ~10 minutes to appear in Transaction Search."
  status
}

revert() {
  if [[ "${ASSUME_YES}" -ne 1 ]]; then
    read -r -p "Revert Transaction Search to X-Ray and remove '${POLICY_NAME}'? [y/N] " answer
    case "${answer}" in
      y|Y|yes|YES) ;;
      *) echo "Aborted."; exit 1 ;;
    esac
  fi

  echo "Switching trace segment destination back to XRay..."
  aws xray update-trace-segment-destination --destination XRay --region "${REGION}" || true

  echo "Removing resource policy '${POLICY_NAME}' (if present)..."
  aws logs delete-resource-policy --policy-name "${POLICY_NAME}" --region "${REGION}" || true

  echo "Revert requested."
  status
}

case "${ACTION}" in
  status) status ;;
  apply) apply ;;
  revert) revert ;;
  *) echo "Unknown action: ${ACTION}" >&2; exit 2 ;;
esac
