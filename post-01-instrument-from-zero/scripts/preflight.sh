#!/usr/bin/env bash
#
# Read-only preflight for Post 1.
#
# Checks the local tools, AWS identity, region, and the read permissions that
# usually reveal an SCP or sandbox restriction before Terraform creates anything.
#
# Usage:
#   scripts/preflight.sh
#   scripts/preflight.sh --profile post1 --region us-east-2
#
# This script does not create, modify, or delete AWS resources.

set -uo pipefail

PROFILE="${AWS_PROFILE:-}"
REGION="${AWS_REGION:-${AWS_DEFAULT_REGION:-}}"
FAILURES=0
WARNINGS=0

usage() {
  sed -n '2,14p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile)
      PROFILE="${2:?--profile needs a value}"
      shift 2
      ;;
    --region)
      REGION="${2:?--region needs a value}"
      shift 2
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      echo "Unexpected argument: $1" >&2
      usage
      exit 2
      ;;
  esac
done

pass() { printf '  [ok]   %s\n' "$1"; }
warn() {
  printf '  [warn] %s\n' "$1"
  WARNINGS=$((WARNINGS + 1))
}
fail() {
  printf '  [fail] %s\n' "$1"
  FAILURES=$((FAILURES + 1))
}

check() {
  local label="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    pass "${label}"
  else
    fail "${label}"
  fi
}

warn_check() {
  local label="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    pass "${label}"
  else
    warn "${label}"
  fi
}

version_ge() {
  local required="$1"
  local actual="$2"
  [[ "$(printf '%s\n%s\n' "${required}" "${actual}" | sort -V | head -n1)" == "${required}" ]]
}

for tool in aws terraform python3; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "Missing required tool: ${tool}" >&2
    exit 2
  fi
done

export AWS_PAGER=""

AWS_ARGS=()
CONFIGURE_ARGS=()
if [[ -n "${PROFILE}" ]]; then
  AWS_ARGS+=(--profile "${PROFILE}")
  CONFIGURE_ARGS+=(--profile "${PROFILE}")
fi

if [[ -z "${REGION}" ]]; then
  REGION="$(aws "${CONFIGURE_ARGS[@]}" configure get region 2>/dev/null || true)"
fi
if [[ -n "${REGION}" ]]; then
  AWS_ARGS+=(--region "${REGION}")
fi

echo "Post 1 preflight"
echo "  profile: ${PROFILE:-default}"
echo "  region:  ${REGION:-not set}"
echo

echo "Local tools"
CLI_VERSION="$(aws --version 2>&1 | sed -n 's|aws-cli/\([0-9.]*\).*|\1|p')"
if [[ -n "${CLI_VERSION}" ]] && version_ge "2.32.0" "${CLI_VERSION}"; then
  pass "AWS CLI ${CLI_VERSION} supports aws login"
else
  warn "AWS CLI ${CLI_VERSION:-unknown} is older than 2.32.0; aws login is unavailable. Upgrade AWS CLI v2."
fi

if aws login help >/dev/null 2>&1; then
  pass "aws login command is available"
else
  warn "aws login command is not available; use a profile with static credentials or upgrade AWS CLI v2"
fi

TF_VERSION="$(terraform version 2>/dev/null | sed -n '1s/^Terraform v//p')"
if [[ -n "${TF_VERSION}" ]] && version_ge "1.6.0" "${TF_VERSION}"; then
  pass "Terraform ${TF_VERSION}"
else
  fail "Terraform ${TF_VERSION:-unknown} is older than 1.6.0"
fi

if python3 -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 12) else 1)'; then
  pass "Python $(python3 -c 'import sys; print(".".join(map(str, sys.version_info[:2])))')"
else
  warn "Python is older than 3.12; the local scripts may still work, but the Lambda runtime is python3.12"
fi

echo
echo "Identity and region"
if ! IDENTITY="$(aws "${AWS_ARGS[@]}" sts get-caller-identity --query '[Account,Arn]' --output text 2>&1)"; then
  fail "sts:GetCallerIdentity"
  echo "  ${IDENTITY}" >&2
  echo
  echo "No usable AWS credentials. Run: aws login --profile <name>"
  exit 1
fi
IFS=$'\t' read -r ACCOUNT ARN <<<"${IDENTITY}"
pass "sts:GetCallerIdentity (${ACCOUNT})"
echo "  caller: ${ARN}"

if [[ -z "${REGION}" ]]; then
  fail "Region is set"
else
  pass "Region ${REGION}"
fi

if [[ "${REGION}" == "us-east-1" || "${REGION}" == "us-west-2" ]]; then
  warn "Project SCPs often block API Gateway, DynamoDB, Lambda, and SNS in ${REGION}. Use the project's selected region instead."
fi

echo
echo "Service permissions (read-only checks)"
check "dynamodb:ListTables" aws "${AWS_ARGS[@]}" dynamodb list-tables --limit 1
check "lambda:ListFunctions" aws "${AWS_ARGS[@]}" lambda list-functions --max-items 1
check "apigateway:GET" aws "${AWS_ARGS[@]}" apigatewayv2 get-apis --max-results 1
check "sns:ListTopics" aws "${AWS_ARGS[@]}" sns list-topics
check "logs:DescribeLogGroups" aws "${AWS_ARGS[@]}" logs describe-log-groups --limit 1
check "cloudwatch:DescribeAlarms" aws "${AWS_ARGS[@]}" cloudwatch describe-alarms --max-items 1
check "iam:ListRoles" aws "${AWS_ARGS[@]}" iam list-roles --max-items 1

warn_check "xray:GetTraceSegmentDestination (needed for traces)" \
  aws "${AWS_ARGS[@]}" xray get-trace-segment-destination
warn_check "budgets:DescribeBudgets (needed when alarm_email is set)" \
  aws "${AWS_ARGS[@]}" budgets describe-budgets --account-id "${ACCOUNT}" --max-results 1
warn_check "tag:GetResources (used by the cost report)" \
  aws "${AWS_ARGS[@]}" resourcegroupstaggingapi get-resources --resource-type-filters lambda --resources-per-page 1

echo
if [[ "${FAILURES}" -gt 0 ]]; then
  echo "Preflight failed: ${FAILURES} required check(s) failed, ${WARNINGS} warning(s)."
  echo "If this is a Skill Builder lab or a restricted sandbox, use a normal sandbox account."
  exit 1
fi

echo "Preflight passed with ${WARNINGS} warning(s)."
echo "Read-only checks do not prove write permissions. The first terraform plan/apply is the real test."
