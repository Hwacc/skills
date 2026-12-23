---
name: task-ledger
description: Cross-entry task ledger via tasks-service (HTTP API/CLI/MCP) — read at session start, report/resume open items, and safely create/update/close tasks.
triggers:
  - 任务台账
  - task ledger
  - tasks-service
  - 跨入口
  - 续接
  - continuation
  - 悬而未答
---

# Task Ledger (`tasks-service`)

The ledger lives in **tasks-service** (`https://tasks.raxium.cc`, SQLite on internal-server), not in the Obsidian vault. The old vault `任务台账.md` is retired (archived outside the vault) — never read or edit it.

## Access

- **MCP** (Magpie server `tasks`): `tasks_list`, `tasks_get`, `tasks_create`, `tasks_update`, `tasks_comment`
- **CLI**: `tasks` (Go binary; reads `TASKS_API_URL`, default `https://tasks.raxium.cc`; token from `TASKS_API_TOKEN`, or on macOS the Keychain service `tasks-api`)
- **Windows**: `%USERPROFILE%\bin\tasks.exe` (on the user PATH); one-time setup `powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\bin\setup-tasks.ps1"` saves `TASKS_API_TOKEN` as a user environment variable and registers the Magpie MCP server `tasks` (the binary does not read DPAPI files or the macOS Keychain)
- **Web UI**: `https://tasks.raxium.cc/` (Basic auth)
- **REST API**: `https://tasks.raxium.cc/api/tasks` (Bearer token); source repo `github.com/Hwacc/tasks-service`

## Session start

1. Call `tasks_list` (or `tasks list`) to read the ledger. Default hides done tasks; include `status=open,waiting,blocked` and `status=shelved` as needed.
2. If there are any open/waiting/blocked/shelved tasks, proactively report them and ask whether to resume — do not wait for the user to restate context.
3. When the user refers to a prior discussion you do not recall, check the task ledger and vault notes before saying it does not exist.

## Write rules (turn-end self-check)

Before ending a turn, ask: "Is anything still unresolved?" If any of these applies, create/update a task immediately:

- You asked the user a question and are waiting for a reply → `status=waiting`
- The user assigned a task not finished this turn, or left a half-stated request → `status=open`
- The user says "next time / later / hold on" → `status=shelved`
- Blocked by external dependency → `status=blocked`

Fields: `title`, `status` (`open|waiting|blocked|shelved|done`), `next_step` (the exact stopping point / next action), `detail` (context), `source` (`CLI|QQ|web|agent`), `project`, `priority`, `due`, `tags`, `related_refs`.
Pass only fields you are changing; use `note` for a dated comment (audit trail).

## Concurrency and lifecycle

- Updates go through the API (no full-file rewrites); still read the task before changing fields you did not intend to touch.
- Record the **exact stopping point / last question** in `next_step` or `note`, not just a vague title.
- Finished work: set `status=done` (keeps event history) — do NOT delete rows routinely. Deletion (`tasks delete --yes` / `DELETE /api/tasks/{id}`) is only for mistakes/test data.
- Never write passwords, tokens, or secrets into task fields.
- Lessons and technical details belong in vault notes or skills; tasks hold status and pointers only.
