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

Two agents can edit the SAME note within minutes. A whole-file write silently discards
the other side's work.

1. **Re-read the file immediately before writing**, even if you read it minutes ago.
   Compare against what you last saw; if it changed, merge instead of overwriting.
2. **Concurrent merge** (the other side changed the note since your read): keep their
   content, merge additively (`patch`), and mark only the *conflicting* superseded points
   `~~…~~ ❌ 已证伪` with a dated note. Do not delete their work.
3. **Outdated current-state note** (nobody else is editing — the note is simply stale,
   e.g. after a refactor/migration): **rewrite the body to the current state**. Keep the
   old facts only in a short `## 历史（已废弃）` section or a separate historical note.
   Do NOT stack date-stamped status banners on top while the old contradictory body stays.
4. **Historical / pitfall / post-mortem notes**: do not rewrite the record; prepend at most
   a one-line status banner and leave the body intact.
5. **Status lines are state, not changelogs**: current state + date + key decision. Commit
   hashes and step-by-step history belong in git (or the task ledger via `task-ledger`), not in the note.
6. **Prefer targeted `patch`** for small additions; a full rewrite is justified when the
   note's core facts changed — re-read first (rule 1) and keep valid frontmatter.
7. If a note is co-maintained, leave a one-line warning at the top:
   `> ⚠️ 双端并发编辑：写前必须重读整个文件。`
8. After writing, **verify by re-reading** the anchors you inserted (grep for them);
   an overwrite looks like a successful write from the tool's side.

## Vault Path

Read from `OBSIDIAN_VAULT_PATH` env var. Default paths:
- macOS/Linux: `~/Documents/Obsidian Vault/`
- Windows: `%USERPROFILE%/Documents/Obsidian Vault/`

Resolve the env var before passing to file tools — they don't expand shell variables.

## Current vault, archive vault, and tidy artifacts

- **Main vault** (`~/Documents/Obsidian Vault`): current, valid knowledge only. Read and
  cite notes from here by default.
- **Archive vault** (a separate Obsidian vault, `~/Documents/Obsidian Archive`, synced by
  LiveSync on its own database): archived notes live in `归档/` (frontmatter
  `status: archived` with `archived_at`/`archived_reason`, or `status: superseded` with
  `superseded_by`), and `vault-tidy` output lives under `vault-tidy-reports/<YYYY-MM-DD>/`.
  Do **not** read the archive vault as current knowledge. Open it only when the user
  explicitly asks about history/“以前/旧方案”, and never treat its content as current fact.
- Never add a `[[wikilink]]` from a main-vault note to an archived note; point to the
  current canonical note instead.
- `vault-tidy-reports/` (reports, proposals, applied logs) is not knowledge — do not cite it.
- Optional note frontmatter for lifecycle: `status: active|archived|superseded` (default
  active), `pinned: true` (never auto-edit), `archived_at`, `archived_reason`,
  `superseded_by`.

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

- Every top-level folder is a MOC section. To add, rename, or reorder a section, edit the
  folder and its row in `分类目录`; `index.py` keeps that table's order and descriptions and
  appends new folders with a placeholder. Never hard-code folder names in `index.py`.
- **Projects** live under `个人项目/` or `公司项目/`:
  - Personal = the user's own products and side projects. Company = work for the employer:
    company repos and products, and the user's own tooling built for company workflows
    (e.g. Jira automation). Outsourced client work goes in `外包/`.
  - A project with more than one note: `<项目目录>/<Project>.md` is the overview (what it is,
    repos, links to its notes, where current status lives) and `<项目目录>/<Project>/` holds the
    detail notes. The overview's file name is the project name. A one-note project stays a
    single file in the section.
  - Renaming a note breaks `[[...]]` links: add the old name to `aliases` and update the
    links that point to it. Moving a note keeps links working.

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
