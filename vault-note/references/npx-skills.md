# npx skills — Cross-Agent Skill Ecosystem

> Source: Vercel Labs — `github.com/vercel-labs/skills`
> CLI: `npx skills`

## What it is

A unified skill installer for 70+ AI coding agents (Claude Code, Codex, Cursor, OpenCode, etc.). One GitHub repo can serve skills to all agents.

## Key commands

```bash
# Install all skills from a repo (global)
npx skills add git@github.com:owner/repo.git -g

# Install specific skills per agent
npx skills add git@github.com:owner/repo.git -g --skill vault-note --skill skills-tap-workflow -a claude-code

# List skills without installing
npx skills add owner/repo --list
```

## Private repos

Works with `git@github.com` SSH URLs. Requires SSH key configured for GitHub on the machine.

## Skill repo structure

```
repo/
├── skill-name/
│   └── SKILL.md       ← YAML frontmatter + markdown
├── another-skill/
│   └── SKILL.md
```

## vs Hermes skills

| | `npx skills` | `hermes skills` |
|--|-------------|----------------|
| Scope | All agents (Claude, Codex, Cursor...) | Hermes only |
| Install | `npx skills add` | `hermes skills install` |
| Filter | `--skill name --agent name` | All or nothing |
| Store | Per-agent config dir | `~/.hermes/skills/` |
