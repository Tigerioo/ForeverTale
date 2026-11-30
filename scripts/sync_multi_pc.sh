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
EXTRA_ARGS=("${@:2}")

USE_GIT_FLAG="--git"
for arg in "${EXTRA_ARGS[@]:-}"; do
  if [[ "${arg}" == "--no-git" ]]; then
    USE_GIT_FLAG=""
  fi
done

FILTERED_ARGS=()
for arg in "${EXTRA_ARGS[@]:-}"; do
  if [[ -n "${arg}" && "${arg}" != "--no-git" ]]; then
    FILTERED_ARGS+=("${arg}")
  fi
done

cd "${PROJECT_ROOT}/backend"
if [[ -n "${USE_GIT_FLAG}" ]]; then
  uv run --no-sync python -m azeroth_chronicle.merger --repo "${REPO_DIR}" --git "${FILTERED_ARGS[@]}"
else
  uv run --no-sync python -m azeroth_chronicle.merger --repo "${REPO_DIR}" "${FILTERED_ARGS[@]}"
fi
