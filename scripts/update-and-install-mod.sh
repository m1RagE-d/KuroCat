#!/usr/bin/env bash
set -euo pipefail

# One-click updater & installer for KuroCat Timer + Notes Mods (macOS).
# Usage:
#   bash scripts/update-and-install-mod.sh            # Sync upstream -> rebase mod -> build -> install to /Applications
#   bash scripts/update-and-install-mod.sh --no-sync  # Skip git sync, just rebuild & install current code
#   bash scripts/update-and-install-mod.sh --push     # Also push updated main & mod branch to origin

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MOD_BRANCH="mod/timer-notes"
UPSTREAM_REMOTE="upstream"
ORIGIN_REMOTE="origin"
INSTALL_DIR="/Applications"
SYNC_UPSTREAM=1
PUSH_ORIGIN=0

while [ $# -gt 0 ]; do
    case "$1" in
        --no-sync) SYNC_UPSTREAM=0 ;;
        --push) PUSH_ORIGIN=1 ;;
        --branch)
            shift
            MOD_BRANCH="${1:-$MOD_BRANCH}"
            ;;
        --install-dir)
            shift
            INSTALL_DIR="${1:-$INSTALL_DIR}"
            ;;
        -h|--help)
            echo "Usage: $0 [--no-sync] [--push] [--branch <name>] [--install-dir <dir>]"
            exit 0
            ;;
        *)
            echo "[ERROR] Unknown argument: $1" >&2
            exit 1
            ;;
    esac
    shift
done

cd "$ROOT"

echo "=================================================="
echo "  KuroCat Mod — 一键更新并安装 (macOS)"
echo "=================================================="

if [ "$SYNC_UPSTREAM" = "1" ]; then
    if ! git diff-index --quiet HEAD --; then
        echo "[ERROR] 工作区有未提交改动，请先提交/暂存后再同步上游，或使用 --no-sync 仅编译安装。" >&2
        git status -s >&2
        exit 1
    fi

    if ! git remote get-url "$UPSTREAM_REMOTE" >/dev/null 2>&1; then
        echo "==> Adding upstream remote (chanke17/KuroCat)..."
        git remote add "$UPSTREAM_REMOTE" https://github.com/chanke17/KuroCat.git
    fi

    echo "==> [1/4] 拉取官方上游更新 ($UPSTREAM_REMOTE)..."
    git fetch "$UPSTREAM_REMOTE" --tags

    CURRENT_BRANCH="$(git rev-parse --abbrev-ref HEAD)"
    echo "==> [2/4] 同步本地 main 分支..."
    git checkout main
    git merge --ff-only "$UPSTREAM_REMOTE/main"

    echo "==> [3/4] 将 Mod 分支 ($MOD_BRANCH) 变基到最新 main..."
    git checkout "$MOD_BRANCH"
    if ! git rebase main; then
        echo "[ERROR] Rebase 遇到冲突，已自动中止 rebase 以保护仓库！" >&2
        git rebase --abort || true
        echo "请手动执行: git checkout $MOD_BRANCH && git rebase main 并解决冲突后再运行本脚本。" >&2
        exit 1
    fi

    if [ "$PUSH_ORIGIN" = "1" ] && git remote get-url "$ORIGIN_REMOTE" >/dev/null 2>&1; then
        echo "==> 推送更新后的 main 与 $MOD_BRANCH 到 $ORIGIN_REMOTE..."
        git push "$ORIGIN_REMOTE" main
        git push "$ORIGIN_REMOTE" "$MOD_BRANCH" --force-with-lease
    fi
else
    echo "==> 跳过上游同步 (--no-sync)，直接编译当前工作区..."
fi

echo "==> [4/4] 编译带 Mod 的 KuroCat.app..."
./build.sh

APP_SRC="$ROOT/KuroCat.app"
APP_DST="$INSTALL_DIR/KuroCat.app"
APP_TMP="$INSTALL_DIR/.KuroCat.app.new.$$"
APP_OLD="$INSTALL_DIR/.KuroCat.app.old.$$"

if [ ! -d "$APP_SRC" ]; then
    echo "[ERROR] 未找到编译产物: $APP_SRC" >&2
    exit 1
fi

OLD_REQ=""
if [ -d "$APP_DST" ]; then
    OLD_REQ="$(codesign -d -r- "$APP_DST" 2>&1 | grep -i 'designated =>' || true)"
fi
NEW_REQ="$(codesign -d -r- "$APP_SRC" 2>&1 | grep -i 'designated =>' || true)"

if echo "$NEW_REQ" | grep -q 'cdhash'; then
    echo "==> [提示] 当前为临时 ad-hoc 签名，建议运行一次 bash scripts/create-macos-signing-cert.sh 创建固定签名证书。" >&2
fi

echo "==> 关闭正在运行的 KuroCat..."
osascript -e 'tell application "KuroCat" to quit' >/dev/null 2>&1 || true
for _ in 1 2 3 4 5 6; do
    if ! pgrep -x "KuroCat" >/dev/null 2>&1; then
        break
    fi
    sleep 0.3
done
pkill -x "KuroCat" >/dev/null 2>&1 || true
sleep 0.2

echo "==> 安装到 $APP_DST..."
if [ ! -w "$INSTALL_DIR" ]; then
    echo "[ERROR] 没有权限写入 $INSTALL_DIR，请检查目录权限或手动拖入安装。" >&2
    exit 1
fi

rm -rf "$APP_TMP" "$APP_OLD"
cp -R "$APP_SRC" "$APP_TMP"
if [ -d "$APP_DST" ]; then
    mv "$APP_DST" "$APP_OLD"
fi
mv "$APP_TMP" "$APP_DST"
rm -rf "$APP_OLD"

SIG_CHANGED=0
if [ -n "$OLD_REQ" ] && [ -n "$NEW_REQ" ] && [ "$OLD_REQ" != "$NEW_REQ" ]; then
    SIG_CHANGED=1
    echo "==> 检测到代码签名要求发生变化，正在清理旧版「输入监控」TCC 缓存..."
    tccutil reset ListenEvent com.chanke.kurocat >/dev/null 2>&1 || true
fi

echo "==> 启动新的 KuroCat.app..."
open "$APP_DST"

APP_VER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_DST/Contents/Info.plist" 2>/dev/null || echo 'unknown')"
echo "=================================================="
echo "  完成！已安装 KuroCat v${APP_VER} (含 Pomodoro + Notes Mod)"
if [ "$SIG_CHANGED" = "1" ]; then
    echo "  ⚠️  本次因签名切换已自动清理失效的旧权限条目："
    echo "      请在「系统设置 → 隐私与安全性 → 输入监控」重新勾选 KuroCat，"
    echo "      然后点菜单栏「重启 KuroCat」。之后再次更新将自动保留权限！"
elif echo "$NEW_REQ" | grep -q 'certificate leaf'; then
    echo "  ✅  固定签名证书与旧版一致，「输入监控」权限已自动保留！"
else
    echo "  小提示：若首次替换为本地签名版导致按键无响应，请在"
    echo "  「系统设置 → 隐私与安全性 → 输入监控」先点「-」删除旧条目再重新添加。"
fi
echo "=================================================="
