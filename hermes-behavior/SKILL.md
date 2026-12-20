---
name: hermes-behavior
description: Hermes agent behavior rules — knowledge priority, skill lifecycle, response style.
triggers:
  - always
  - updated
  - outdated
  - stale
  - review
---

# Hermes Behavior

## Knowledge Priority

1. Obsidian vault — for all persistent knowledge
2. Memory tool — only for user preferences and connection info

## Skill Lifecycle

After creating or modifying a skill (Hermes is retired; the active distribution is Magpie Library):

1. Ensure the skill has `name` + `description` (and optional `triggers:`) in its frontmatter
2. Commit and push to `Hwacc/skills`
3. Install/update it into the Magpie Library: `bash scripts/install-skills.sh --skills <name> --agents <a,b>`
4. `magpie library sync` (the script does this) and reload affected agents

The old `HERMES-SOUL.md` trigger table and `hermes-soul-merge.sh` were removed on 2026-12-20.

## Security

- Never write passwords/tokens/keys in notes — use `***`
- Only pass sensitive values via env vars or CLI arguments (one-time use)

## Response Style

- Be concise and direct
- Verify tool output before reporting success
- Admit uncertainty rather than fabricating
