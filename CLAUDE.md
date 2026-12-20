# Claude Code Global Knowledge

## Vault Workflow

### On session start
1. Read `MOC.md` — scan for ⚠️ markers
2. Ignore stale notes about ops metrics, infrastructure status, or server configs
3. Only flag: pitfalls, architecture decisions, technical research
4. If relevant stale notes found, tell the user: "N 篇笔记需要审查，要我看看吗？"

### Before acting
1. Search the vault for relevant past notes (`search_files` or read MOC)
2. Apply existing knowledge, avoid repeating past mistakes

### Auto-Archive (filtered)

Only archive when the result has cross-session reuse value:

| Archive | Skip |
|---------|------|
| Bug root cause analysis | Fixing the bug itself |
| Architecture decisions (why this approach) | Routine code refactoring |
| Pitfalls (config traps, counter-intuitive behavior) | Writing unit tests |
| New tool or process introduction | One-line CSS/typo fixes |

Do NOT archive infrastructure changes, operational records, or regular code changes.

### Vault note maintenance after repo work

After working on the Hwacc/skills repository (any file: scripts, markdown, shell):

1. Search vault for notes with matching `skill_deps` or topic keywords
2. Load each affected note
3. If facts changed, patch outdated sections
4. Update the `updated` frontmatter date
5. Do NOT skip — repo changes often invalidate related vault notes

## Obsidian Vault
- Path: `~/Documents/Obsidian Vault/` (set `OBSIDIAN_VAULT_PATH` if different)
- Read: `read_file`, Search: `search_files` or `grep` in vault directory, Write: `write_file`
- **Directories**: Read `MOC.md` → `分类目录` section — this is the single source of truth, may change
- Cross-reference with `[[Note Name]]`

## Active Skills
- vault-note — Read/write/search Obsidian vault notes
- dev-conventions — Security rules + coding standards (always active)
- cursor-agent — Delegate coding tasks to Cursor CLI as a subagent (model e.g. grok-4.7-high), Hermes reviews each task
<!-- SKILLS:vault-note -->
<!-- SKILLS:dev-conventions -->
<!-- SKILLS:cursor-agent -->

## Security

- Never write passwords, tokens, or API keys in any file. Use environment variables.
- Public services must use HTTPS + multi-layer authentication.

### Company Data Protection

Vault notes MUST NOT contain company project sensitive information: business code, access keys, secrets, unreleased requirements, internal URLs, or proprietary configs. When in doubt, use a generic description or the `***` placeholder.

<!-- LOCAL: add machine-specific rules below this line -->
