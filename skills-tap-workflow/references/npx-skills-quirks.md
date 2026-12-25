# npx skills Ecosystem Quirks

## Per-Agent Installation Behavior

| Agent | `npx skills add -a <agent>` installs to | Agent reads from | Works? |
|-------|----------------------------------------|-----------------|--------|
| **claude-code** | `~/.claude/skills/` | `~/.claude/skills/` | ✅ direct |
| **cursor** | `~/.agents/skills/` | `~/.cursor/skills-cursor/` | ❌ needs symlink |
| **codex** (Copilot) | `~/.agents/skills/` | N/A (project-level) | ❌ manual only |

## Cursor Symlink Bridge

`npx skills add -a cursor` copies to `~/.agents/skills/` but Cursor discovers
skills from `~/.cursor/skills-cursor/`. The "copy → Cursor" message in the
install output is misleading — it means the skill is *registered* for Cursor,
not that files are copied to Cursor's directory.

Fix:
```bash
ln -sf ~/.agents/skills/vault-note ~/.cursor/skills-cursor/vault-note
ln -sf ~/.agents/skills/skills-tap-workflow ~/.cursor/skills-cursor/skills-tap-workflow
```

`npx skills experimental_sync` does NOT bridge this gap — it only syncs from
`node_modules/` (npm-installed skills), not from `~/.agents/skills/`.

## Idempotency

`npx skills add` with `-y` (yes flag) is idempotent — re-running copies over
existing files harmlessly. But it still runs the full clone + install pipeline,
wasting ~10 seconds. The bootstrap scripts check file existence first and skip
when all skills are already present.
