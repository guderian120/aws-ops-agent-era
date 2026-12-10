#!/usr/bin/env bash
#
# Destroy the Post 2 stack.
#
# Usage:
#   scripts/teardown.sh --yes
#   TFVARS=v2.tfvars scripts/teardown.sh
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
POST_DIR="${SCRIPT_DIR}/.."
TFVARS="${TFVARS:-v3.tfvars}"

exec "${REPO_ROOT}/shared/scripts/teardown.sh" "${POST_DIR}" --tfvars "${TFVARS}" "$@"
