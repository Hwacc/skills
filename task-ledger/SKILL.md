---
name: task-ledger
description: Cross-entry task ledger in the Obsidian vault — read it at session start, report/resume open items, and safely append or update rows when work is left pending.
triggers:
  - 任务台账
  - task ledger
  - 跨入口
  - 续接
  - continuation
  - 悬而未答
---

# Task Ledger (`任务台账.md`)

Path: `~/Documents/Obsidian Vault/任务台账.md` (vault root). It is the single source of truth for unfinished work across entry points (QQ, CLI, agents).

## Session start

1. Read `任务台账.md` first.
2. If there are any `进行中` or `搁置` rows, proactively report them and ask whether to resume — do not wait for the user to restate context.
3. When the user refers to a prior discussion you do not recall, check the ledger and vault notes before saying it does not exist.

## Write trigger (turn-end self-check)

Before ending a turn, ask: "Is anything still unresolved?" If any of these applies, log/update a row immediately:

- You asked the user a question and are waiting for a reply.
- The user assigned a task that was not finished this turn, or left a half-stated request.
- The user says "next time / later / hold on".

Record the exact stopping point (last question/answer), not just a vague title — that lets a new session resume without searching old sessions.

Row format: `| 来源 | 任务 | 进展 / 下一步 | 更新 |`, source `QQ` or `CLI`, date `YYYY-MM-DD`.

## Updating safely (multi-agent concurrency)

- Re-read the file from disk immediately before every edit; never overwrite the whole file (`write`/`write_file` erases concurrent edits).
- Prefer a targeted patch/replace anchored on a **full row** (or a unique substring inside the row, with the matched text preserved in the replacement). Never anchor on a partial row prefix: markdown table rows are separated only by `|` and newline, and prefix anchors can merge or corrupt the next row.
- For bulk cleanup of multiple rows, replace the target block using the exact text just read; if it does not match, fail loudly instead of overwriting. After editing, verify the row count changed as expected and report which rows were removed.
- Record status and pointers only; never write passwords or secrets. Lessons and details belong in vault notes or skills, not the ledger.
- When a task is finished, delete its row. Do not keep a done/archive section — the ledger holds only open items.
