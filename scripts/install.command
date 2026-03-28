#!/bin/bash
# BuddyPulse Installer
# Double-click this file to install BuddyPulse.app and set up the bp CLI command.
set -euo pipefail

APP_NAME="BuddyPulse"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_SRC="$SCRIPT_DIR/$APP_NAME.app"
APP_DST="/Applications/$APP_NAME.app"
BP_LINK="$HOME/.local/bin/bp"

echo ""
echo "╔══════════════════════════════════════╗"
echo "║     BuddyPulse 搭脉 — 安装向导      ║"
echo "╚══════════════════════════════════════╝"
echo ""

# ── Step 1: Install App ─────────────────────────────────
if [ ! -d "$APP_SRC" ]; then
    echo "❌ 未找到 $APP_NAME.app，请确保从 DMG 中运行此脚本。"
    echo ""
    read -n 1 -s -r -p "按任意键退出..."
    exit 1
fi

echo "📦 正在安装 $APP_NAME.app 到 /Applications ..."
if [ -d "$APP_DST" ]; then
    echo "   ⚠️  检测到已安装的旧版本，将先移除..."
    rm -rf "$APP_DST"
fi
cp -R "$APP_SRC" "$APP_DST"
echo "   ✅ $APP_NAME.app 已安装到 /Applications"

# ── Step 2: Install bp CLI symlink ──────────────────────
BP_BINARY="$APP_DST/Contents/MacOS/bp"

if [ ! -f "$BP_BINARY" ]; then
    echo "   ⚠️  App 内未包含 bp CLI 工具，跳过命令行安装。"
else
    echo ""
    echo "🔧 正在安装 bp 命令行工具..."

    # Ensure ~/.local/bin exists
    mkdir -p "$(dirname "$BP_LINK")"

    # Remove existing symlink or file
    if [ -L "$BP_LINK" ] || [ -f "$BP_LINK" ]; then
        rm -f "$BP_LINK"
        echo "   ♻️  已移除旧的 bp 链接"
    fi

    # Create symlink
    ln -s "$BP_BINARY" "$BP_LINK"
    echo "   ✅ bp 命令已安装到 $BP_LINK"

    # Check if ~/.local/bin is in PATH
    if ! echo "$PATH" | tr ':' '\n' | grep -q "$HOME/.local/bin"; then
        echo ""
        echo "   💡 提示: ~/.local/bin 可能不在你的 PATH 中。"
        echo "      请将以下内容添加到你的 shell 配置文件 (~/.zshrc 或 ~/.bashrc):"
        echo ""
        echo "      export PATH=\"\$HOME/.local/bin:\$PATH\""
        echo ""
    fi
fi

# ── Step 3: Launch App ──────────────────────────────────
echo ""
read -p "🚀 是否立即启动 $APP_NAME? [Y/n] " -n 1 -r REPLY
echo ""
if [[ -z "$REPLY" || "$REPLY" =~ ^[Yy]$ ]]; then
    open "$APP_DST"
    echo "   ✅ $APP_NAME 已启动"
fi

echo ""
echo "════════════════════════════════════════"
echo "  安装完成！你现在可以关闭此窗口。"
echo "  在终端中输入 'bp --version' 验证 CLI 安装。"
echo "════════════════════════════════════════"
echo ""
read -n 1 -s -r -p "按任意键关闭..."
