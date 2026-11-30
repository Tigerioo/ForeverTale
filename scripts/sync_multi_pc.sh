#!/usr/bin/env bash
set -euo pipefail

# One-click Multi-PC lossless sync via private Git repo (default: ~/.forevertale-sync)
# Usage:
#   ./scripts/sync_multi_pc.sh                     # uses ~/.forevertale-sync with --git
#   ./scripts/sync_multi_pc.sh /path/to/repo       # custom private repo path
#   ./scripts/sync_multi_pc.sh /path/to/dir --no-git

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_DIR="${1:-${HOME}/.forevertale-sync}"
shift || true

USE_GIT_FLAG="--git"
FILTERED_ARGS=()
for arg in "$@"; do
  if [[ "${arg}" == "--no-git" ]]; then
    USE_GIT_FLAG=""
  else
    FILTERED_ARGS+=("${arg}")
  fi
done

cd "${PROJECT_ROOT}/backend"
if [[ -n "${USE_GIT_FLAG}" ]]; then
  uv run --no-sync python -m azeroth_chronicle.merger --repo "${REPO_DIR}" --git ${FILTERED_ARGS[@]+"${FILTERED_ARGS[@]}"}
else
  uv run --no-sync python -m azeroth_chronicle.merger --repo "${REPO_DIR}" ${FILTERED_ARGS[@]+"${FILTERED_ARGS[@]}"}
fi
