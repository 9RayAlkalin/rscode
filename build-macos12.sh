#!/bin/bash
# Rustium Studio Code —— macOS 12 (Monterey) 本地构建脚本
#
# 在一台只有 Command Line Tools、没有 Xcode 的 macOS 12 Intel 机器上跑通 README.md "Build" 的流程：
#   - gpui_apple 的 Metal 着色器用 runtime_shaders 在运行时编译（见 native/vendor/... 的 Cargo.toml），
#     因为这台机器没有 `xcrun metal`
#   - 目标三元组 x86_64-apple-darwin，最低系统 12.0
#   - native/target 放到内置 SSD（$TARGET_DIR），U 盘只放源码，否则链接要写上几个 GB
#
# 用法：  ./build-macos12.sh          # 完整构建 + 打包
#         ./build-macos12.sh build    # 只编译，不打包
set -euo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
export MACOSX_DEPLOYMENT_TARGET=12.0
export PATH="$HOME/rscode-tools/zig-x86_64-macos-0.17.1:$HOME/.bun/bin:$PATH"
# VS Code 1.150 的 .nvmrc 要求 Node 24.22.3，24.16 会被 preinstall 脚本拒绝。
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh" >/dev/null && nvm use 24.22.3 >/dev/null
# 内置盘留 23 GB，U 盘写盘只有 2 MB/s 左右：产物和中间文件都不放 U 盘。
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$HOME/rscode-build/target}"
export VSCODE_SRC="${VSCODE_SRC:-upstream}"
export CARGO_BUILD_JOBS="${CARGO_BUILD_JOBS:-2}"  # 双核 8 GB，别开满

cd "$REPO"

command -v bun >/dev/null || { echo "缺 bun 1.4.5：curl -fsSL https://bun.sh/install | bash"; exit 1; }
command -v zig >/dev/null || { echo "缺 zig：把 zig 0.17.1 解压到 ~/rscode-tools/"; exit 1; }
command -v cargo-gc >/dev/null || { echo "缺 cargo-gc 0.2.0：cargo install cargo-gc --version 0.2.0 --locked"; exit 1; }
[ -f upstream/package.json ] || { echo "缺 VS Code 源码：git clone --branch 1.150.0 --depth 1 https://github.com/microsoft/vscode upstream"; exit 1; }
[ -d upstream/node_modules ] || { echo "先在 upstream 里跑 npx -y pnpm@12.16.0 install && npx -y pnpm@12.16.0 run compile"; exit 1; }

echo "== 扩展宿主（bun）=="
bun port/tools/build-exthost

echo "== Rust 编译（release，x86_64-apple-darwin，最低 12.0）=="
cd native
cargo gc build --release -p app --target x86_64-apple-darwin

if [ "${1:-all}" = build ]; then
  echo "== 只编译，结束 =="
  exit 0
fi

echo "== 打包 .app =="
cd "$REPO"
ARCH=x64 \
REF="$REPO/upstream" \
VSCODE_GPUI_EXTENSIONS="$REPO/upstream/extensions" \
IDENTITY="-" \
OUT="$REPO/out/Rustium Studio Code.app" \
bun port/tools/package-app

echo
echo "产物：$REPO/out/Rustium Studio Code.app"
echo "试跑：open \"out/Rustium Studio Code.app\""
