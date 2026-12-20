---
name: release-changelog
description: Add AI-written, grouped release notes and CHANGELOG.md write-back to a GitHub tag-release workflow, using the Cursor SDK with a commit-list fallback.
triggers:
  - release changelog
  - changelog workflow
  - "生成 changelog"
  - "发版 changelog"
  - "自动生成 CHANGELOG"
---

# Release changelog (tag workflow + Cursor SDK)

Tag push → existing build/publish flow stays unchanged. Two extra steps:

1. **changelog job**: summarise commits since the previous tag into grouped, user-facing English notes and publish them as the GitHub Release body.
2. **version job** (stable tags only): append the same notes to `CHANGELOG.md` on the default branch, in the same commit that bumps the version.

Any AI failure falls back to a plain commit list. Release is never blocked.

Reference implementation: `Hwacc/localness` → `.github/scripts/` + `.github/workflows/release.yml`.

## Adopt in a repo

1. Copy `templates/*.sh` and `templates/changelog-ai.mjs` into `.github/scripts/`.
2. Edit the prompt in `changelog-ai.mjs`: product description and preferred group headings (the template still has Localness's).
3. Add the workflow changes from `templates/workflow-snippet.md`.
4. Ensure `CHANGELOG.md` has a `## [Unreleased]` heading.
5. Create a Cursor **Fine-grained API Key** with **Run agents** granted (without it: `403 permission_denied` on `GET /v1/models`; "Sign in to the Cursor CLI and SDK" alone is not enough). Store it as repo secret `CURSOR_API_KEY`. Never put it in the repo.
6. Test: push a `-rc.N` tag (no write-back, no `:latest`). Then a stable tag to verify write-back.

## Design decisions

- **Do not edit docs after the tag.** The tag and image are fixed; CHANGELOG write-back goes to the default branch afterwards, so the tagged commit does not contain its own entry.
- **local mode, not cloud agents.** Text summarisation only; no VM or repo grant needed. `model: { id: 'auto' }`.
- **No human review.** Deliberate; the fallback and `No user-facing changes.` keep it safe.
- **All commits go to the model**, not only feat/fix/perf. Filtering by prefix drops non-conventional commits and makes the call skip on refactor-only ranges. The prompt does the filtering.

## Pitfalls

1. **Base tag must skip pre-releases for stable tags.** Otherwise `v1.2.0` is compared with `v1.2.0-rc.3` and misses the cycle. Use `git -c versionsort.suffix=- tag --sort=-version:refname`, take the entry after the current tag, skipping tags containing `-` when current is stable.
2. **The SDK logs to stdout** (e.g. `INFO Resolved the fallback encoding…`). Write the result to `OUT_FILE`; send SDK stdout to stderr.
3. **SDK errors dump the minified bundle** into the log and bury the message. Wrap the call in try/catch and print one line: name, message, status, code, endpoint.
4. **`process.exit(0)` after writing**, since the SDK may keep handles open.
5. **`String.replace` with `$&` in the body** corrupts text. Use a replacer function.
6. **CRLF `CHANGELOG.md`**: match the heading with `\r?\n`.
7. **Windows**: ExperimentalWarning (SQLite) in the console is harmless.
8. `setup-node` must be ≥ 22.13 (SDK engine requirement) in the changelog job.

## Local debugging (faster than pushing tags)

```powershell
$env:GITHUB_REF_NAME="v1.2.3"; $env:GITHUB_REPOSITORY="owner/repo"; $env:CURSOR_API_KEY="<key>"
sh .github/scripts/generate-notes.sh > notes.md
```

Needs an existing tag range. Keep the key out of chat and files.
