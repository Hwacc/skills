---
name: cross-agent-skills
description: Coordinate personal skills across Magpie Library and local agents (Hermes, Pi, Claude Code, Cursor, Copilot, Zed) — shared instructions, skill/MCP routing, npx skills bootstrap, pitfalls.
triggers:
  - Claude Code skills
  - Cursor skills
  - cross-agent
  - "npx skills"
  - magpie library
  - skill router
  - magpie-skills
---

# Cross-Agent Skills

How the user's personal skills reach every local agent.

## Current architecture (Magpie-managed)

Magpie (`~/.config/magpie`, `magpie library` CLI) is the distribution hub:

- **Shared instructions**: Magpie writes a managed block into each agent's user-wide instruction file, wrapped by `<!-- magpie:begin · written by magpie from its Library -->` ... `<!-- magpie:end -->` (e.g. `~/.claude/CLAUDE.md`, `~/.pi/agent/AGENTS.md`, `~/.hermes/SOUL.md`, `~/.copilot/copilot-instructions.md`, `~/.cursor/rules/magpie.mdc`). Edit through `magpie library instructions set`, never hand-edit inside the block. `magpie library sync` rewrites all agents.
- **Skills**: the Library owns shared skills (`~/.config/magpie/library/skills/`), ticked per agent. With Skill Router on, each agent gets one `magpie-skills` skill (`~/.config/magpie/skill-router/<hash>/SKILL.md`) listing only its assigned skills; when a task matches, the agent reads that skill's `SKILL.md` under `.skills/<name>/`.
- **MCP router**: one `magpie` MCP endpoint per agent (`http://127.0.0.1:3425/mcp/magpie/hub/<agent>`); backend servers run once inside Magpie; tool names are `server__tool`.
- **After Library changes**: restart the agent (or `/reload` in pi) for instructions/MCP/skills to take effect.

## Hwacc/skills repo

- `git@github.com:Hwacc/skills.git`; local clone `~/workspace/skills`.
- Standard layout `<skill-name>/SKILL.md`; compatible with `npx skills` (validated with `npx skills add ~/workspace/skills --list`).
- Magpie bootstrap: `bash scripts/install-skills.sh` (alias `scripts/install-all.sh`) picks repo skills and agents, then installs into the Library via `hand-over`, `skill agents` and `sync`; `--list` shows repo vs Library state, `--dry-run` previews.
- Standalone install: `npx skills add git@github.com:Hwacc/skills.git -g` (use SSH URL for private repo); `--list` to inspect; `--skill <name>` / `-a <agent>` to filter.
- `scripts/install-skills.sh` / `scripts/install-all.sh` install selected repo skills into the Magpie Library and tick agents. Pre-Magpie bootstrap scripts (`compile-*.sh`, `hermes-soul-merge.sh`) were removed on 2026-12-20; use Magpie instead.

## Pitfalls

- **Never edit inside Magpie-managed blocks** (`<!-- magpie:begin/end -->`); use the CLI/UI. `magpie library sync` will overwrite hand edits.
- **Cursor**: `npx skills add -a cursor` may copy to `~/.agents/skills/`, but Cursor reads from `~/.cursor/skills-cursor/`; a symlink bridge is required outside Magpie.
- **GitHub CDN**: `raw.githubusercontent.com` can be stale for minutes; use the GitHub Contents API in bootstrap scripts.
- **Duplication**: don't keep the same skill both agent-native and in the Library; assign it to agents with `magpie library skill agents <name> <agents>` and remove the agent-local copy.
- Skill docs in English; vault notes in Chinese.

## Quick verification

```bash
magpie library          # instructions + MCP + skills per agent
magpie library sync     # rewrite agents from the Library
magpie library skill agents <name> claude,copilot,cursor,dsh,grok,hermes,pi,zed
```
