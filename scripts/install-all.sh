#!/usr/bin/env bash
# 跨 Agent Skills 统一安装（Magpie 版）
# 把本仓库选中的 skill 装进 Magpie Library 并分配给指定 agents。
# 用法: bash scripts/install-all.sh [--skills a,b|--all] [--agents a,b|all] [--list] [--dry-run]
# 无参数进入交互式选择。旧版 Claude/Cursor/Hermes 自举脚本仅保留给未装 Magpie 的机器。
set -euo pipefail

DIR="$(cd "$(dirname "$0")/.." && pwd)"
exec bash "$DIR/scripts/install-skills.sh" "$@"
