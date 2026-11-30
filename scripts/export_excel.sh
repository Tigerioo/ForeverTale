#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUT_TARGET="${1:-${PROJECT_ROOT}/exports}"

cd "${PROJECT_ROOT}/backend"
uv run --no-sync python -m azeroth_chronicle.excel_export --output "${OUT_TARGET}" "${@:2}"
