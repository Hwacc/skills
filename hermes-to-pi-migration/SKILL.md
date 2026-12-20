---
name: hermes-to-pi-migration
description: Migrate a Hermes personal-agent setup to Pi with Magpie as the shared Library (instructions, skills, MCP, memory boundary), covering inventory, Windows/macOS adaptation, QQ gateway cutover, verification, and rollback.
created_by: agent
---

# Hermes → Pi Personal Agent Migration

Use this playbook when replacing Hermes with Pi as a personal agent on a machine that has (or will use) Magpie. The company/Windows variant is the primary target; macOS notes mark personal-only features.

## Principles

- **Read-only inventory first.** Do not stop Hermes, edit configs, or install anything before Phase 0 is reviewed.
- **Never copy secrets.** No API keys, QQ AppSecret/openid, NAS passwords, Jira/Postman tokens, or personal credentials into repos, notes, or Magpie backups.
- **Keep Hermes recoverable.** Archive its data and keep `~/.hermes` (or `%USERPROFILE%\.hermes`) read-only for 1–2 weeks after cutover.
- **Magpie-first on company machines.** Use Magpie Library for shared instructions, skills, MCP servers, memory boundary, and routing; do not import a personal machine's full Magpie backup.
- **One QQ bot connection at a time.** Stop Hermes gateway before starting the Pi QQ gateway.
- **Company data stays private.** Do not put internal URLs, business code, keys, unreleased requirements, or proprietary configs into vault notes or shared memory.

## Phase 0 — Read-only inventory

Inspect the existing Hermes setup and write a decision table (`keep / migrate / rewrite / drop`):

- Hermes config (gateway platforms, toolsets, approvals, model providers, MCP servers)
- Enabled messaging platforms (e.g. QQ bot appId/openid policy) and current process/autostart state
- Skills (personal/custom vs bundled/generic; note OS-specific skills)
- Memory files and session history (`state.db`); do not migrate wholesale unless explicitly requested
- Plugins, cron/scheduled jobs, Kanban, helper scripts, backup jobs
- Autostart/service definitions and platform-specific paths
- Local helper scripts referenced from outside Hermes (e.g. vault backup)

Output a short plan listing exact files/services to change and what stays untouched. Wait for approval before Phase 1.

## Phase 1 — Magpie Library (shared base)

1. Confirm Magpie is installed and connected to all local agents (check `magpie --help` and `magpie library`).
2. Create/populate a sanitized company Library:
   - Shared instructions: concise behavior/safety/language/vault rules; remove personal paths/preferences; keep the Chinese-reply rule.
   - Skills: import only approved shared skills from `Hwacc/skills` or the company repo.
   - MCP servers: add `jira`, `postman`, `magpie-memory`, `magpie-sessions`, `magpie-web-search`, `magpie-vision`, `magpie-image`, `magpie-browser`, `cua-driver` with placeholder secrets; tick the required agents.
   - Memory: enable the summary/tool boundary, start empty, do not import personal memories.
3. Use `magpie library instructions set`, `magpie library skill ...`, `magpie library mcp add ...`, `magpie library sync`. Never hand-edit inside `<!-- magpie:begin -->` blocks.

## Phase 2 — Pi and packages

Install Pi (Node.js ≥ 22) and set Magpie as provider/router. Install packages in PowerShell (skip macOS-only ones such as `pi-reminders`):

```powershell
pi install npm:pi-subagents
pi install npm:@juicesharp/rpiv-todo
pi install npm:@juicesharp/rpiv-ask-user-question
pi install npm:pi-schedule-prompt
pi install npm:@gotgenes/pi-permission-system
pi install npm:cc-safety-net
pi install npm:pi-doc-reader
pi install npm:@nothumanwork/pi-create-document
pi install npm:pi-superpowers
pi install npm:@henryqw/pi-pr
```

- Configure `@gotgenes/pi-permission-system` for the actual shell on Windows (`powershell` rules, plus bash if Git Bash is used), with path/protection rules adjusted to Windows paths.
- `@henryqw/pi-pr` requires `gh auth login`.
- Windows: use PowerShell/cmd wrappers and Windows Credential Manager/Task Scheduler instead of macOS launchd/Keychain/`security`.

## Phase 3 — Shared skills and instructions

- Reuse only portable skills (e.g. `vault-note`, `task-ledger`, `cross-agent-skills`, `skills-tap-workflow`, `cua-driver`, `audio-tools`, generic `host-process-audit`).
- Skip or replace macOS-only skills: Apple Notes/Reminders/FindMy/iMessage, `macos-app-crash-diagnosis`, `macos-peripheral-diagnostics`, `obsidian-backup.sh`.
- Company-specific skills (release scripts, infra inventory) must be reviewed for secrets/internal paths before import.
- Add cross-entry task-ledger instructions if the personal assistant has QQ/CLI entries.

## Phase 4 — QQ gateway (Pi)

Use a maintained patched/forked `pi-qqbot` (not hand patches in global `node_modules`). The required local enhancements are:

- headless QQ sessions load MCP + codemode + subagents + doc tools (`noExtensions` issue upstream);
- `qq-interactions` / `qq-approvals` generic card + button interaction layer;
- permission-system UI prompted over QQ (buttons + text fallback), snooze/delay, Markdown cards;
- `/help`, `/status`, `/sessions` cards; proactive trigger directory for unsolicited/agent-initiated asks.

Windows adaptation:

- `pi-qqbot.json`: Windows `cwd`/`stateDir`, tools include `powershell` (and `bash` only if available); `markdown: true`, `streaming: false` initially.
- Store AppSecret in Windows Credential Manager or injected env; never commit it.
- Start via PowerShell wrapper + Task Scheduler/Startup; verify log shows WebSocket connected/READY.
- Adapt permission rules to PowerShell commands; test allow/deny/snooze buttons after cutover.

Cutover:

1. Archive Hermes `memories`, `state.db`, `skills`, `config`, old service definitions.
2. Disable/remove Hermes autostart, stop Hermes gateway; confirm no Hermes process.
3. Start Pi QQ gateway; verify QQ message round-trip, approval card buttons (allow/deny/snooze), Markdown rendering on desktop+mobile, proactive trigger, `/help` `/status` `/sessions` cards, MCP/web search/doc tools.
4. Keep Hermes read-only for 1–2 weeks, then delete its directory.

## Verification checklist

- `magpie library` shows expected instructions/skills/MCP per agent.
- `pi --print --no-session "Reply OK"` starts cleanly with no extension errors.
- Pi QQ session reports expected skill count and MCP tools.
- Approval: allow once, deny, deny-with-reason, snooze/custom delay, button interaction all work.
- Proactive trigger sends an agent-initiated approval card.
- No Hermes process or autostart entry remains.

## Pitfalls

- QQ inline keyboard callbacks require `action.type = 1` (type 2 = command button).
- QQ Markdown is client-rendered; avoid `**` spanning paragraphs and avoid list-marker-dependent numbering; use explicit numbered lines for cross-client consistency.
- Do not run two gateways on the same QQ bot credentials.
- `pi-qqbot` npm updates overwrite manual `dist/` patches; package as a fork/local overlay.
- macOS-only tools/skills/scripts must not be copied to Windows.
