#!/usr/bin/env bash
# 真昔 · 照片管理系统 —— 添加到应用菜单（银河麒麟 / 通用 Linux 桌面）
# 用法：双击运行或在终端执行；可重复执行（覆盖旧条目）。
# 效果：应用菜单/启动器出现「真昔 · 照片管理系统」图标；
#       卸载（删除程序目录）后可运行「从应用菜单移除.sh」清除。
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_DIR="$(cd "$HERE/../../.." && pwd)"      # resources → photo_manager → _internal → <程序根>
EXE="$APP_DIR/PhotoManager"
TEMPLATE="$HERE/photo-manager.desktop.template"
ICON="$HERE/icons/photo-manager-256.png"

if [ ! -x "$EXE" ]; then
    echo "错误：未找到主程序 $EXE，请把本脚本留在安装目录内运行。" >&2
    exit 1
fi
[ -f "$TEMPLATE" ] || { echo "错误：缺少 $TEMPLATE" >&2; exit 1; }
[ -f "$ICON" ] || ICON="$HERE/icons/photo-manager-48.png"

DESKTOP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
mkdir -p "$DESKTOP_DIR"
OUT="$DESKTOP_DIR/zhenxi-photo-manager.desktop"

sed -e "s|@EXEC@|$EXE|g" -e "s|@ICON@|$ICON|g" "$TEMPLATE" > "$OUT"
chmod 644 "$OUT"

# 刷新桌面数据库（尽力而为，失败不影响结果）
update-desktop-database "$DESKTOP_DIR" 2>/dev/null || true

echo "完成：已添加到应用菜单 → $OUT"
echo "如需取消，运行同目录下的「从应用菜单移除.sh」。"
