#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
NAME="$(basename "$(dirname "${BASH_SOURCE[0]}")")"

echo "==> Setup: ${NAME}"
echo "    Repo root: ${ROOT}"
echo ""
echo "TODO: implement setup steps for ${NAME}"
