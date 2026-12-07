#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
bash "$SCRIPT_DIR/update-and-install-mod.sh" "$@"
echo ""
read -r -p "按回车键关闭窗口 (Press Return to close)..." _
