---
name: vault-note
description: Read, write, and search notes in the shared Obsidian vault across all AI tools.
triggers:
  - Obsidian
  - vault
  - OBSIDIAN_VAULT_PATH
  - ".md note"
---

# Vault Note

Access the shared Obsidian vault for reading and writing knowledge notes.

## Golden Rule — Check the vault BEFORE acting

**Before starting ANY non-trivial task, search the vault first.** The vault is your
long-term memory across sessions and agents. Most recurring tasks (deploy, infra,
project release, debugging) already have notes — read them before touching anything.

1. Read `MOC.md` to find the topic area
2. `search_files` the vault for relevant keywords (project name, service, domain)
3. Read matching notes, follow their documented steps
4. Only then act

> Skipping this is how you rebuild what's already documented, or use the wrong
> build/command (e.g. `pnpm build` vs `pnpm build:staging`). When in doubt, search first.

## Concurrency — the user drives several agents at once

Two agents (Windows Hermes, Mac Hermes, Cursor…) can edit the SAME note within minutes.
A whole-file write silently discards the other side's work.

1. **Re-read the file immediately before writing** (`read_file`), even if you read it
   minutes ago. Compare against what you last saw; if it changed, merge.
2. **Prefer targeted `patch`** over `write_file`. Never rewrite a note wholesale to add
   a section — anchor on a unique line and insert.
3. When merging, **keep the other side's content**: add your findings as a new section
   with a date and author marker (e.g. `## ✅ <结论>（2026-12-09 Mac agent 复核）`),
   and mark superseded text `~~…~~ ❌ 已证伪` instead of deleting it.
4. If a note is co-maintained, leave a one-line warning at the top:
   `> ⚠️ 双端并发编辑：写前必须重读整个文件。`
5. After writing, **verify by re-reading** the anchors you inserted (grep for them);
   an overwrite looks like a successful write from the tool's side.

## Vault Path

Read from `OBSIDIAN_VAULT_PATH` env var. Default paths:
- macOS/Linux: `~/Documents/Obsidian Vault/`
- Windows: `%USERPROFILE%/Documents/Obsidian Vault/`

Resolve the env var before passing to file tools — they don't expand shell variables.

## Operations

**Always start with the MOC index.** Before reading or searching individual notes, read `MOC.md` first. It contains a curated index of all vault notes organized by topic — faster than full-text search.

- **Read MOC**: `read_file` with vault path + `/MOC.md`
- **Read note**: `read_file` with full path (from MOC wikilinks)
- **Search**: `search_files` with `target: "content"` or `target: "files"` + `*.md` glob
- **Write**: `write_file` with full path. After writing, update MOC.

## Directory Convention

Read `MOC.md` → `分类目录` section for the current directory list and their purposes.
This is the single source of truth — directories may change over time.
Agent picks the best-matching directory based on note content.

## Language Convention

Skills (SKILL.md) → **English** (reader is AI, more precise, fewer tokens)
Vault notes (.md in Obsidian) → **中文** (reader is human, user's native language)

## Frontmatter (mandatory)

Every vault note MUST include:

```yaml
---
tags: [topic1, topic2]
skill_deps: [vault-note, ...]   # which skills this note depends on
stale_after: YYYY-MM-DD         # review after this date = updated + type period (below)
created: YYYY-MM-DD
updated: YYYY-MM-DD
---
```

### stale_after rules

Agent sets `stale_after` = **the note's `updated` date + the period below**:

| Content type | stale_after | Rationale |
|-------------|-------------|-----------|
| Metrics, status, doc counts (CouchDB, etc.) | +2 weeks | Ops data changes fast |
| Architecture design, server config | +6 months | Infrastructure is stable |
| Bug fix, pitfall record | omit | Historical record, never "expires" |
| Tech research, solution analysis | +1 month | Tech stacks evolve |

After writing a note, update MOC with `python <this skill folder>/scripts/index.py` (in a repo clone: `python <repo>/vault-note/scripts/index.py`).

**MOC links must use the file name.** Obsidian resolves `[[...]]` by file name (or alias) — never by the H1 heading — so `index.py` links with the file name and keeps the H1 as display text (`[[file-name|H1 title]]`). Never hand-write a MOC link from a note's H1, and re-run `index.py` after renaming a note: a title-only link shows as an unresolved link and silently creates an empty note at that name, which LiveSync then propagates to every device.

**MOC is generated, and it syncs.** Re-run `index.py` on the machine whose frontmatter you changed — a MOC regenerated elsewhere goes stale (⚠️ markers disagreeing with the notes, missing entries) and syncs back as if it were current. The vault is not under `git`: copy `MOC.md` aside and diff before/after, because regeneration rewrites the whole file.

## Rules

- `[[Note Name]]` for cross-references — the target is a **file name** (or alias), never an H1 title
- **Never include company sensitive info** — no business code, access keys, secrets, unreleased requirements, internal URLs, or proprietary configs. Use `***` placeholder or generic descriptions.
