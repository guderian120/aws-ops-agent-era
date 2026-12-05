#!/usr/bin/env bash
#
# Destroy the Post 1 stack.
#
# Usage:
#   scripts/teardown.sh                      # uses tracing.tfvars
#   TFVARS=baseline.tfvars scripts/teardown.sh --yes
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
POST_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
TFVARS="${TFVARS:-tracing.tfvars}"

exec "${REPO_ROOT}/shared/scripts/teardown.sh" "${POST_DIR}" --tfvars "${TFVARS}" "$@"
