---
name: skills-tap-workflow
description: Maintain the Hwacc/skills personal repo and distribute skills to all agents via Magpie Library (selectable install script; legacy Hermes/npx bootstrap included).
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
├── scripts/install-all.sh        # Magpie bootstrap (delegates to install-skills.sh)
├── scripts/install-skills.sh     # choose skills + agents, install into Magpie Library
├── compile-claude-md.sh          # legacy (pre-Magpie Claude Code)
├── compile-cursor-skills.sh      # legacy (pre-Magpie Cursor)
├── hermes-soul-merge.sh          # legacy (Hermes)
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
   - Easiest: `bash scripts/install-skills.sh --skills <name> --agents <a,b>` (or `--all`, or run without args for an interactive picker). The script stages the repo copy in `~/.agents/skills/<name>`, runs `magpie library skill hand-over`, sets `magpie library skill agents`, and syncs. Existing Library copies are backed up and replaced with the repo version.
   - Manual: edit a linked skill in place, or import via Magpie Library UI, or `magpie library skill take-over <name>`.
   - Assign agents: `magpie library skill agents <name> claude,copilot,cursor,dsh,grok,pi,zed`.
5. `magpie library sync`; restart/reload affected agents (the script does this unless `--no-sync`).
6. Commit and push to `Hwacc/skills`. After changing any repo file, update affected vault notes (search `skill_deps` or topic keywords) and refresh their `updated` frontmatter date.
7. Verify: `magpie library` shows the skill's assigned agents; each agent's `magpie-skills/SKILL.md` lists it.

## Bootstrap on another machine (Magpie)

```bash
git clone git@github.com:Hwacc/skills.git ~/workspace/skills
cd ~/workspace/skills
bash scripts/install-skills.sh --list                 # see repo skills vs Library state
bash scripts/install-skills.sh                        # interactive picker
# or non-interactive:
bash scripts/install-skills.sh --skills infra-couchdb,infra-servers,vault-note --agents pi,claude
bash scripts/install-skills.sh --all --agents all --dry-run   # preview
```

`--agents all` maps every agent detected by `magpie ls`; known ids: `claude copilot cursor dsh grok pi zed`. `MAGPIE=/path/to/magpie` overrides CLI lookup.

## Legacy (only without Magpie)

- Hermes tap: `hermes skills tap add Hwacc/skills && hermes skills update`; `bash hermes-soul-merge.sh`.
- Claude Code: `bash compile-claude-md.sh`; Cursor: `bash compile-cursor-rules.sh && bash compile-cursor-skills.sh`.
- New machine without Magpie: clone the repo, then `npx skills add git@github.com:Hwacc/skills.git -g` (SSH URL for a private repo).
- `npx skills add ~/workspace/skills --list` still validates SKILL.md discovery.
