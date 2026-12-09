#!/usr/bin/env bash
# Generates apps/macos/OpenUU.xcodeproj so the macOS app can be run and
# debugged from Xcode, then opens it.
#
#   ./scripts/open-xcode.sh              # 生成并打开
#   OPENUU_NO_OPEN=1 ./scripts/open-xcode.sh
#   OPENUU_SKIP_RUST_BUILD=1 ./scripts/open-xcode.sh   # 复用已有的 libopenuu_core.a
#
# Package.swift + build-macos.sh 仍然是发布构建的入口，本脚本只负责调试用的工程。
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="$ROOT_DIR/apps/macos"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "ERROR: xcodegen not found. Install it with:  brew install xcodegen" >&2
  exit 1
fi

if [ ! -f "$APP_DIR/project.yml" ]; then
  echo "ERROR: $APP_DIR/project.yml is missing" >&2
  exit 1
fi

# 版本号跟 build-macos.sh 保持一致，否则 AppUpdater 读到的 CFBundleShortVersionString 是空的
OPENUU_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/VERSION" 2>/dev/null || echo "0.0.0")"
if [ -z "$OPENUU_VERSION" ]; then
  OPENUU_VERSION="0.0.0"
fi
if [ -z "${OPENUU_BUILD:-}" ]; then
  OPENUU_BUILD="$(printf '%s' "$OPENUU_VERSION" | tr -cd '0-9')"
  [ -n "$OPENUU_BUILD" ] || OPENUU_BUILD="1"
fi
export OPENUU_VERSION OPENUU_BUILD

# 先把静态库编出来，免得第一次在 Xcode 里 Build 才撞上链接错误
if [ "${OPENUU_SKIP_RUST_BUILD:-0}" != "1" ]; then
  ARCH="$(uname -m)"
  case "$ARCH" in
    arm64)  RUST_TARGET="aarch64-apple-darwin" ;;
    x86_64) RUST_TARGET="x86_64-apple-darwin" ;;
    *) echo "ERROR: unsupported host arch '$ARCH'" >&2; exit 1 ;;
  esac
  echo "==> Building libopenuu_core.a ($RUST_TARGET, dev profile)..."
  cargo build --manifest-path "$ROOT_DIR/Cargo.toml" -p openuu-core --lib --profile dev --target "$RUST_TARGET"
  mkdir -p "$ROOT_DIR/target/debug"
  cp -f "$ROOT_DIR/target/$RUST_TARGET/debug/libopenuu_core.a" "$ROOT_DIR/target/debug/libopenuu_core.a"
fi

echo "==> Generating Xcode project (version ${OPENUU_VERSION} / build ${OPENUU_BUILD})..."
cd "$APP_DIR"
xcodegen generate --spec project.yml --project .

echo "==> Done: $APP_DIR/OpenUU.xcodeproj"
if [ "${OPENUU_NO_OPEN:-0}" != "1" ]; then
  open "$APP_DIR/OpenUU.xcodeproj"
fi
