---
name: skills-tap-workflow
description: Maintain the Hwacc/skills personal repo and distribute skills to all agents via Magpie Library (legacy Hermes/npx bootstrap included).
triggers:
  - skills tap
  - tap workflow
  - "更新我的 skills"
  - "更新我的 skill"
  - "更新 skill 仓库"
  - "更新技能仓库"
  - magpie-skills
  - magpie library
---

# Skills Workflow (Magpie + Hwacc/skills)

## Repo structure

```
Hwacc/skills/
├── dev-conventions/
├── hermes-behavior/
├── infra-couchdb/
├── infra-servers/
├── skills-tap-workflow/
├── vault-note/
├── scripts/install-all.sh        # legacy
├── compile-claude-md.sh          # legacy
├── compile-cursor-skills.sh      # legacy
├── hermes-soul-merge.sh          # legacy
├── HERMES-SOUL.md                # legacy
└── CLAUDE.md                     # legacy
```

Each skill is `<skill-name>/SKILL.md` with frontmatter `name` (matches directory) and `description`.

## Source of truth and distribution

- `~/workspace/skills` (GitHub `Hwacc/skills`) = versioned personal skill source.
- Magpie Library (`~/.config/magpie/library/skills/`) = distribution to local agents, ticked per agent. With Skill Router on, each agent sees one `magpie-skills` entry listing its assigned skills.
- Agent-native skill dirs (e.g. `~/.hermes/skills`, `~/.claude/skills`) = only that agent's private skills.
- Shared instructions, MCP servers, and skills are all managed by `magpie library` (`magpie library`, `magpie library sync`).

## Update or add a skill

1. `cd ~/workspace/skills && git pull`
2. Edit or create `<skill-name>/SKILL.md` (frontmatter `name` + `description`; write docs in English).
3. Validate discovery: `npx skills add ~/workspace/skills --list` (should list all skills).
4. Bring it into Magpie Library:
   - Existing linked skill (symlink to a source folder): edit the source in place; Magpie picks it up.
   - New skill from repo or agent dir: import via Magpie Library UI, or move an agent-local skill in with `magpie library skill take-over <name>`.
   - Assign agents: `magpie library skill agents <name> claude,copilot,cursor,dsh,grok,hermes,pi,zed`.
5. `magpie library sync`; restart/reload affected agents.
6. Commit and push to `Hwacc/skills`. After changing any repo file, update affected vault notes (search `skill_deps` or topic keywords) and refresh their `updated` frontmatter date.
7. Verify: `magpie library` shows the skill's assigned agents; each agent's `magpie-skills/SKILL.md` lists it.

## Legacy (only without Magpie or Hermes-only setups)

- Hermes tap: `hermes skills tap add Hwacc/skills && hermes skills update`.
- Claude/Cursor/Copilot bootstrap: `bash scripts/install-all.sh` (writes `CLAUDE.md`/rules and installs via `npx skills`).
- `hermes skills update` alone covers only Hermes.
- New machine without Magpie: clone the repo, then `npx skills add git@github.com:Hwacc/skills.git -g` (SSH URL for a private repo).
