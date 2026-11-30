#!/usr/bin/env bash
# 真昔 · 照片管理系统 —— 从应用菜单移除（配合「添加到应用菜单.sh」使用）
set -euo pipefail

DESKTOP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
OUT="$DESKTOP_DIR/zhenxi-photo-manager.desktop"
if [ -f "$OUT" ]; then
    rm -f "$OUT"
    update-desktop-database "$DESKTOP_DIR" 2>/dev/null || true
    echo "已从应用菜单移除。"
else
    echo "未发现已注册的菜单项（$OUT 不存在），无需移除。"
fi
