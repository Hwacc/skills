# Hwacc/skills

My personal cross-agent skills, distributed to every AI agent through the
[Magpie](https://magpie.dev) Library.

```
<skill-name>/SKILL.md      # one skill: frontmatter (name, description, triggers) + instructions
<skill-name>/references/   # optional supporting docs
<skill-name>/scripts/      # optional scripts used by that skill
<skill-name>/templates/    # optional templates used by that skill
install.sh                 # entry point: pick skills + agents, install into Magpie Library
scripts/install-skills.sh  # the installer itself (install.sh forwards to it)
scripts/install-all.sh     # same installer (legacy name kept as a convenience alias)
```

Each skill folder is **self-contained** (`SKILL.md` plus its own `references/`, `scripts/`, `templates/`), so it can be distributed on its own with Magpie Library or `npx skills add --skill <name>`.

## Skills

| Skill | Purpose |
|---|---|
| `cross-agent-skills` | How skills/instructions/MCP reach every agent via Magpie |
| `cursor-agent` | Use Cursor CLI as a subagent |
| `dev-conventions` | Universal security and coding conventions |
| `hermes-to-pi-migration` | Hermes → Pi migration playbook |
| `infra-couchdb` | CouchDB / Obsidian LiveSync ops (sanitized; values in vault) |
| `infra-servers` | Home-lab server ops (sanitized; values in vault) |
| `razer-design-guide` | Razer brand design system and style guide for Pencil design work |
| `release-changelog` | AI-written grouped release notes for GitHub tags |
| `skills-tap-workflow` | Repo maintenance + Magpie distribution workflow |
| `task-ledger` | Cross-entry task ledger via tasks-service (API/CLI/MCP) |
| `vault-note` | Obsidian vault reading/writing/search rules |

## Requirements

- **Magpie** installed and running, with its CLI available (`magpie` on `PATH`, or the
  macOS app at `/Applications/magpie.app/Contents/MacOS/magpie`). Override with `MAGPIE=/path/to/magpie`.
- **bash** — macOS, Linux, or Git Bash on Windows.
- Optional: `node`/`npx` only for validating skill discovery with `npx skills add . --list`.

## Install into Magpie (choose skills and agents)

```bash
git clone git@github.com:Hwacc/skills.git ~/workspace/skills
cd ~/workspace/skills

./install.sh                                   # interactive picker
./install.sh --list                            # repo skills vs Library state + agents
./install.sh --skills infra-servers,vault-note --agents pi,claude
./install.sh --all --agents all                # every repo skill, every detected agent
./install.sh --skills cursor-agent --agents pi --dry-run   # preview only
```

Options:

| Flag | Meaning |
|---|---|
| `--list` | Show repo skills, whether each is in the Library, and which agents have it |
| `--skills a,b,c` | Skills to install (names or numbers from `--list`) |
| `--all` | Every skill directory in the repo |
| `--agents a,b` / `--agents all` | Agents to tick; `all` = every agent `magpie ls` detects |
| `--dry-run` | Print what would happen, change nothing |
| `--no-sync` | Skip the final `magpie library sync` |
| `-h` / `--help` | Usage |

Known agent ids: `claude`, `copilot`, `cursor`, `dsh`, `grok`, `pi`, `zed`.

Interactive mode lists the skills and detected agents; enter numbers, names,
comma-separated, or `all`.

### What the script does

1. Copies the selected repo skill to `~/.agents/skills/<name>`.
2. `magpie library skill hand-over <name>` moves it into the Magpie Library.
3. `magpie library skill agents <name> <agents>` ticks the chosen agents.
4. `magpie library sync` writes the Library into every agent.

If the Library already has a skill with that name, it is removed first (Magpie keeps a
backup) and replaced with the repo copy.

## Adding or updating a skill

```bash
cd ~/workspace/skills && git pull
# edit or create <skill-name>/SKILL.md
npx skills add ~/workspace/skills --list        # validate discovery
git add -A && git commit -m "..." && git push
./install.sh --skills <skill-name> --agents pi,claude
```

See `skills-tap-workflow/SKILL.md` for the full maintenance workflow.


## Keeping docs in sync

`scripts/check-skills-docs.sh` verifies that every skill folder is listed in the table above
(and vice versa) and that each `SKILL.md` has a matching `name` + `description`.
CI (`.github/workflows/check-skills.yml`) runs it on every push; run it locally before pushing:

```bash
bash scripts/check-skills-docs.sh
```

When adding or removing a skill, update the README table in the same commit; `skills-tap-workflow/SKILL.md` intentionally keeps no static skill list.

## Distribution notes

- Magpie Library (`~/.config/magpie/library/skills/`) is the source of truth for what each
  agent sees; with Skill Router on, agents see one `magpie-skills` entry listing their
  assigned skills.
- Without Magpie: `npx skills add git@github.com:Hwacc/skills.git -g` still installs
  skills natively per agent.
- `infra-*` skills use documentation placeholders (`example.com`, `198.51.100.x`,
  `192.168.1.x`, `<PHONE_NUMBER>`, …). Real inventory, credentials and hostnames live in
  the private Obsidian vault, never in this public repo.
