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

## Skill rules

- Scripts must be cross-platform (macOS + Windows) and must not hardcode absolute paths.
- Do not edit manually-authored skills unless the user asks.
- Skills created by an agent include `created_by: agent` in the frontmatter.

## Repo layout

Each skill is a self-contained folder: `<skill-name>/SKILL.md` (frontmatter `name` matches the directory + `description`) plus any of its own `references/`, `scripts/`, `templates/`.

Repo-level tooling lives outside skills: `install.sh` / `scripts/install-skills.sh` (Magpie installer), `scripts/check-skills-docs.sh` (doc drift check). The current skill inventory is the README table; do NOT keep a static directory listing here — run `./install.sh --list` for repo vs Library state.

## Source of truth and distribution

- `~/workspace/skills` (GitHub `Hwacc/skills`) = versioned personal skill source.
- Magpie Library (`~/.config/magpie/library/skills/`) = distribution to local agents, ticked per agent. With Skill Router on, each agent sees one `magpie-skills` entry listing its assigned skills.
- Agent-native skill dirs (e.g. `~/.hermes/skills`, `~/.claude/skills`) = only that agent's private skills.
- Shared instructions, MCP servers, and skills are all managed by `magpie library` (`magpie library`, `magpie library sync`). Never hand-edit inside Magpie-managed blocks (`<!-- magpie:begin · written by magpie from its Library -->` ... `<!-- magpie:end -->`); use `magpie library instructions set` / the CLI and `magpie library sync`. After Library changes, reload or restart affected agents for instructions/MCP/skills to take effect.

## Update or add a skill

1. `cd ~/workspace/skills && git pull`
2. Edit or create `<skill-name>/SKILL.md` (frontmatter `name` + `description`; write docs in English).
3. Validate discovery: `npx skills add ~/workspace/skills --list` (should list all skills).
4. Bring it into Magpie Library:
   - Easiest: `bash scripts/install-skills.sh --skills <name> --agents <a,b>` (or `--all`, or run without args for an interactive picker). The script stages the repo copy in `~/.agents/skills/<name>`, runs `magpie library skill hand-over`, sets `magpie library skill agents`, and syncs. Existing Library copies are backed up and replaced with the repo version.
   - Manual: edit a linked skill in place, or import via Magpie Library UI, or `magpie library skill take-over <name>`.
   - Assign agents: `magpie library skill agents <name> claude,copilot,cursor,dsh,grok,pi,zed`.
5. `magpie library sync`; restart/reload affected agents (the script does this unless `--no-sync`).
6. Run `bash scripts/check-skills-docs.sh` (README table, frontmatter name/description) then commit and push to `Hwacc/skills`; CI runs the same check. After changing any repo file, update affected vault notes (search `skill_deps` or topic keywords) and refresh their `updated` frontmatter date.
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

## Without Magpie

Pre-Magpie bootstrap scripts were removed on 2026-12-20; use Magpie on every machine.
If a machine truly has no Magpie, install skills natively with
`npx skills add git@github.com:Hwacc/skills.git -g` (SSH URL for a private repo).
`npx skills add ~/workspace/skills --list` still validates SKILL.md discovery. See `references/npx-skills-quirks.md` for per-agent install paths (e.g. Cursor needs a `~/.cursor/skills-cursor/` symlink bridge) and idempotency notes; see `references/github-cdn-caching.md` when bootstrap scripts fetch from `raw.githubusercontent.com` (Fastly cache can serve stale content — use the GitHub Contents API or a commit-specific URL).
