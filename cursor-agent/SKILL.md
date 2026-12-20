---
name: cursor-agent
description: "Delegate coding to Cursor CLI subagent with a model."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [windows, macos, linux]
metadata:
  hermes:
    tags: [Coding-Agent, Cursor, Subagent, Delegation, Automation]
    related_skills: [claude-code, plan]
---

# Cursor CLI (cursor-agent) — Hermes Orchestration

Hand a plan over to Cursor's CLI as a subagent (often a specific model such as `grok-4.7-high`)
while Hermes reviews each result. Same shape as the claude-code skill, different binary, different flags.

## When to Use

- User says to implement via Cursor CLI / names a model (e.g. `grok-4.7-high`) and wants Hermes to review and fix rather than write every file itself.
- You have an approved plan and want an external agent to do the task-by-task typing.

Retry helper: `scripts/run-agent.sh <prompt-file>` (wraps the TLS retry loop).

## Locate & check

- Windows binary is **not on PATH**: `%LOCALAPPDATA%\cursor-agent\cursor-agent.cmd` (msys: `/c/Users/<user>/AppData/Local/cursor-agent/cursor-agent.cmd`). `cursor` itself (the IDE launcher) is a different program.
- `--version`, `--list-models`.
- **Model ids on the CLI ≠ marketing names.** `--list-models | grep grok` → `grok-4.7-high`, `grok-4.7-xhigh-fast`, `gpt-5.3-codex-high`, `composer-2.5`… Always grep the list before invoking; if the requested name is absent, pick the closest and say so.

## Non-interactive invocation

```bash
CA="/c/Users/<user>/AppData/Local/cursor-agent/cursor-agent.cmd"
cd <repo>
"$CA" -p --model grok-4.7-high --output-format text --force --trust "$(cat .hermes/prompts/task01.txt)"
```

- `-p` print mode: one shot, exits, returns a summary. **`--force` is required** (otherwise write/shell calls wait for approval); `--trust` skips the workspace-trust prompt. `--workspace <path>` works instead of `cd`.
- Long prompts (Chinese, quotes, backticks) belong in a file: `.hermes/prompts/taskNN.txt` and `"$(cat …)"`. `.hermes/` must be gitignored first (`git check-ignore -v`).
- Runs take minutes and the terminal foreground cap is 600 s → launch `background=true, notify=true` and continue with other work; do not poll. An invocation can exceed the tool timeout — then the process may still be alive and still writing files: check `git status` before deciding it failed.
- Connection to `agentn.global.api5.cursor.sh` is flaky: `Error: [aborted] Client network socket disconnected before secure TLS connection was established` / `Connection lost, reconnecting…`. Wrap in a retry loop (see `scripts/run-agent.sh`): grep the output for `network socket|socket disconnected|ECONNRESET|ETIMEDOUT`, sleep, retry up to 6×. Other errors (bad model, auth) must fail fast, not retry.
- Session logs: `%TEMP%/cursor-agent-logs-<user>/session-*.log` (newest by mtime) — a stalled log = a hung process; kill it with `kill -9`, then check what landed on disk.

## Task-by-task loop (Hermes reviews, subagent writes)

1. Copy the approved plan into the repo (`.hermes/plans/<file>.md`) and keep one prompt per task in `.hermes/prompts/`.
2. Each prompt states: working dir; plan path; **only Task N**; allowed files; the exact test command; **the package manager by name**; 「不要 git commit / 不要动 .hermes/」; 「如有偏离写进总结」.
3. After it returns: `git status --short` → read the new files → run tests + `tsc --noEmit` + **`npm run build` yourself** (for an extension also `ls dist` and check the new artifact really exists and has the right shape — content bundle has no static `import`, `dist/popup/index.html` is there). The returned text is a self-report — "tests pass" is a claim until you run it.
4. Hermes commits per task (conventional message). Fix small gaps itself (missing `test` script, tsconfig `include`, a stray deviation) and commit; dispatch a second short prompt only for real remaining work.
5. **Reorder freely** when a later task supplies a contract an earlier one needs (e.g. LLM client before orchestration) — just edit the prompt; note the new order in the prompt file.
6. Retried/aborted runs leave partial state: inspect `git status`; if a run died mid-task, write a follow-up prompt that names exactly what is left ("实现已写，只补 tests/… 两个文件") instead of rerunning from scratch.

## Harness design tips that paid off

- One task = one prompt file = one call; keep prompts re-readable (they document the contract each task was built against) and archive/overwrite them as soon as the run finishes, so a completed prompt cannot be picked up as the next task.
- Contracts live in `src/…/types.ts`; every prompt says 「不要改 types.ts」 so later tasks build on a stable schema.
- Tell the subagent the build shape when it matters (e.g. content script must build as a self-contained IIFE, background stays ESM, `dist/popup/index.html` must exist) — it will otherwise pick a bundler default that breaks MV3.
- **Multi-entry MV3 builds**: every entry added later (content IIFE, popup HTML) gets its own vite config with its own `outDir` under `dist/` (e.g. `root: src/popup`, `base: './'`, `outDir: ../../dist/popup`) chained in the `build` script — a single config with `emptyOutDir` wipes the earlier outputs.
- When a helper's reply is JSON-parsed (e.g. a 「测试连接」 call going through the same LLM client), the prompt must demand JSON output — a plain-text `ok` reply throws in the parser.
- For a fresh repo the first task should include `"test": "vitest run"` and `tests/**` in tsconfig `include`; check both after Task 1 or every later `npm test` fails.

## Pitfalls

- Never assume `pnpm` works — check `pnpm -v`; the MSYS corepack shim (`Cannot find module C:\c\Program Files\…\pnpm.js`, a path-conversion symptom) is fixable in place (see `local-node-toolchain` pitfalls) — try that first; only if it still fails use `npm` and say so in the prompt.
- `--list-models` output is long (hundreds of ids) — grep it, don't print it all.
- Killing a running cursor-agent can cut a file write in half: re-check the working tree and, if half-written, ask the next run to finish that file rather than regenerating.
- Don't trust `--output-format text` alone for pass/fail — always re-run the project's test command.
- **Stale completion notifications**: a background run that was retried can later exit and deliver a completion message for a task you already reviewed and committed. Check `git log --oneline -3` / `git status --short` before acting; never redo a task on the strength of the notification text.
- Don't "verify" a built extension popup by opening `dist/popup/index.html` over `file://` — `chrome.tabs` / `chrome.storage` don't exist there, the screen stays blank and you will wrongly call a working build broken. Validate in an extension context (the subagent's own loaded-extension check) or test the pure render functions.
- **The subagent sometimes answers instead of doing — or strays to a neighbouring task.** A doc-only deliverable (README, changelog) can come back as an audit of the plan against its acceptance/risk sections; another run may do the work of a different `taskNN.txt` sitting in `.hermes/prompts/`. Fix: keep ONE overwritable prompt file (`.hermes/prompt.txt`) or archive a prompt the moment its run is done; write doc prompts as a one-sentence imperative naming the exact output path (no 「先读计划」 lead-in); if it balks twice, write that file yourself. Don't throw the stray audit away — mine it for real gaps the plan listed but no task implemented (a missing retry, an uncapped length) and turn each into a small follow-up prompt.
