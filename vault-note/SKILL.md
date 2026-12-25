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

## Check the vault before acting

Before a non-trivial task, read `MOC.md`, search the vault for the project, service, or
domain, and follow what matching notes document. Recurring work (deploy, release, infra,
debugging) usually has a note already.

Use whatever file tools the agent has. `MOC.md` indexes every note by folder and is faster
than full-text search; fall back to searching note contents or `*.md` file names. Open
notes by the file names its links give. After writing, run `index.py` (see below).

## When writing a note

After writing or updating a note and regenerating `MOC.md`, scan it for ⚠️ markers. If
any notes are marked stale, tell the user how many there are and name them. Do not start
reviewing them unless the user asks. After a review the user asked for, run `index.py`
again.

## After a discussion, a decision, or a skills-repo change

- After a major discussion or decision, search the vault for notes on that topic. If the
  facts changed, tell the user which notes are now wrong. Update them only after the user
  confirms.
- After changing the `Hwacc/skills` repo, search the vault for notes that mention the
  changed skills, including `skill_deps`. Tell the user which notes look outdated and
  which are missing `skill_deps`. Patch them only after the user confirms.

## Concurrency — the user drives several agents at once

Two agents can edit the SAME note within minutes. A whole-file write silently discards
the other side's work.

1. **Re-read the file immediately before writing**, even if you read it minutes ago.
   Compare against what you last saw; if it changed, merge instead of overwriting.
2. **Concurrent merge** (the other side changed the note since your read): keep their
   content, merge additively (targeted edit), and mark only the *conflicting* superseded points
   `~~…~~ ❌ 已证伪` with a dated note. Do not delete their work.
3. **Outdated current-state note** (nobody else is editing — the note is simply stale,
   e.g. after a refactor/migration): **rewrite the body to the current state**. Keep the
   old facts only in a short `## 历史（已废弃）` section or a separate historical note.
   Do NOT stack date-stamped status banners on top while the old contradictory body stays.
4. **Historical / pitfall / post-mortem notes**: do not rewrite the record; prepend at most
   a one-line status banner and leave the body intact.
5. **Status lines are state, not changelogs**: current state + date + key decision. Commit
   hashes and step-by-step history belong in git (or the task ledger via `task-ledger`), not in the note.
6. **Prefer targeted edits** for small additions; a full rewrite is justified when the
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

## Directory Convention

Folders are not fixed. `MOC.md` → `分类目录` lists the current top-level folders and what each
holds. Put a note where its content fits; when nothing fits, create a folder (top-level or
nested) and give it a one-line description in its `分类目录` row. `index.py` takes section order
and descriptions from that table and names no folders itself.

Moving a note keeps `[[...]]` links working; renaming breaks them, so add the old name to
`aliases` and update the links.

## Language Convention

Skills (SKILL.md) → **English** (reader is AI, more precise, fewer tokens)
Vault notes (.md in Obsidian) → **中文** (reader is human, user's native language)

## Frontmatter (mandatory)

Every vault note MUST include:

```yaml
---
tags: [topic1, topic2]
skill_deps: [skill-a, skill-b]   # skills this note documents or depends on; [] if none.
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
| Project status, plans, how-tos | +1 month | They drift as work moves |
| Architecture design, server config | +6 months | Infrastructure is stable |
| Bug fix, pitfall record, archived note | omit | Historical record, never "expires" |
| Tech research, solution analysis | +1 month | Tech stacks evolve |

After writing a note, update MOC with `python <this skill folder>/scripts/index.py` (in a repo clone: `python <repo>/vault-note/scripts/index.py`).

**MOC links must use the file name.** Obsidian resolves `[[...]]` by file name (or alias) — never by the H1 heading — so `index.py` links with the file name and keeps the H1 as display text (`[[file-name|H1 title]]`). Never hand-write a MOC link from a note's H1, and re-run `index.py` after renaming a note: a title-only link shows as an unresolved link and silently creates an empty note at that name, which LiveSync then propagates to every device.

**MOC is generated, and it syncs.** Re-run `index.py` on the machine whose frontmatter you changed — a MOC regenerated elsewhere goes stale (⚠️ markers disagreeing with the notes, missing entries) and syncs back as if it were current. The vault is not under `git`, and regeneration rewrites the whole file: `index.py` saves the
previous `MOC.md` outside the vault (it prints the path) so you can diff. Never put backups
or other scratch files in the vault — LiveSync carries them to every device.

## Rules

- `[[Note Name]]` for cross-references — the target is a **file name** (or alias), never an H1 title
- **Never include company sensitive info** — no business code, access keys, secrets, unreleased requirements, internal URLs, or proprietary configs. Use `***` placeholder or generic descriptions.
