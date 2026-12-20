#!/bin/bash
# 跨 Agent Skills 统一安装
# 一条命令给所有 agent 装上共享 skills
# 用法: bash scripts/install-all.sh

set -e

# Find skills clone (cross-machine)
DIR="$(cd "$(dirname "$0")/.." && pwd)"
_find_skills_repo() {
    CACHE="$HOME/.hermes/.skills-repo-path"
    [ -f "$CACHE" ] && [ -d "$(cat "$CACHE")" ] && { cat "$CACHE"; return; }
    if git remote get-url origin 2>/dev/null | grep -q "Hwacc/skills"; then echo "$(pwd)"; return; fi
    for gitdir in $(find "$HOME" -maxdepth 5 -name ".git" -type d 2>/dev/null); do
        dir="$(dirname "$gitdir")"
        git -C "$dir" remote get-url origin 2>/dev/null | grep -q "Hwacc/skills" && { echo "$dir" | tee "$CACHE"; return; }
    done
    [ -d "$(pwd)/vault-note" ] && echo "$(pwd)" && return
    echo "$(pwd)"
}
DIR="$(_find_skills_repo)"

echo "=============================="
echo "  跨 Agent Skills 统一安装"
echo "=============================="

echo ""
echo "── Hermes ──"
hermes skills tap add Hwacc/skills 2>/dev/null && hermes skills update && echo "  ✅ hermes skills 已更新" || echo "  ⚠ hermes 未安装或已是最新"

echo ""
echo "── Claude Code ──"
bash "$DIR/compile-claude-md.sh"

echo ""
echo "── Cursor ──"
bash "$DIR/compile-cursor-rules.sh"
bash "$DIR/compile-cursor-skills.sh"

echo ""
echo "── Copilot / 通用 (~/.agents/skills) ──"
# Installs only skills that are missing; installed ones are refreshed by `npx skills update`.
# Installs from the local clone because remote clone can be blocked by GIT_EXEC_PATH.
if command -v npx >/dev/null 2>&1; then
    for skill_md in "$DIR"/*/SKILL.md; do
        name="$(basename "$(dirname "$skill_md")")"
        case "$name" in
            hermes-*|infra-*|skills-tap-workflow) continue ;; # Hermes/infra only
        esac
        if [ -d "$HOME/.agents/skills/$name" ]; then
            echo "  ⏭ $name 已安装"
        else
            (cd "$HOME" && npx --yes skills add "$DIR" --skill "$name" -g -y >/dev/null 2>&1) \
                && echo "  ✅ $name 已安装" || echo "  ⚠ $name 安装失败"
        fi
    done
else
    echo "  ⚠ 未找到 npx，跳过"
fi

echo ""
echo "=============================="
echo "  Done."
echo "=============================="
