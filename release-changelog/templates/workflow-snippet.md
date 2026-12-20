# Workflow changes for release.yml

Assumes the workflow already triggers on `push: tags: ['v*.*.*']`, has a `check` job, and publishes a GitHub Release.

## changelog job

```yaml
  changelog:
    needs: check
    runs-on: ubuntu-latest
    timeout-minutes: 5
    permissions:
      contents: write
    steps:
      - uses: actions/checkout@<pinned>
        with:
          fetch-depth: 0   # tags and history are required

      - uses: actions/setup-node@<pinned>
        with:
          node-version: 22

      - name: Generate notes
        env:
          CURSOR_API_KEY: ${{ secrets.CURSOR_API_KEY }}
        run: sh .github/scripts/generate-notes.sh > notes.md

      - uses: softprops/action-gh-release@<pinned>
        with:
          body_path: notes.md
          prerelease: ${{ contains(github.ref_name, '-') }}
```

## version job (stable tags only)

```yaml
  version:
    needs: [check, changelog]
    if: ${{ !contains(github.ref_name, '-') }}
    runs-on: ubuntu-latest
    permissions:
      contents: write
    steps:
      - uses: actions/checkout@<pinned>
        with:
          ref: ${{ github.event.repository.default_branch }}

      - name: Add release notes to CHANGELOG.md
        env:
          GH_TOKEN: ${{ github.token }}
        run: gh release view "${GITHUB_REF_NAME}" --json body --jq .body | sh .github/scripts/update-changelog.sh "${GITHUB_REF_NAME}"

      - name: Commit on default branch
        run: |
          git add CHANGELOG.md
          if git diff --staged --quiet; then exit 0; fi
          git config user.name 'github-actions[bot]'
          git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
          git commit -m "chore: update CHANGELOG for ${GITHUB_REF_NAME#v}"
          git push
```

If the repo already has a version-bump job (as `Hwacc/localness` does), add `CHANGELOG.md` to its `git add` instead of creating a second job.

Pin third-party actions by commit SHA, as the rest of the repo does.
