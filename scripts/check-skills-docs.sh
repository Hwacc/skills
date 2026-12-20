#!/usr/bin/env bash
# Check the repo stays self-consistent:
#  - every skill dir (has SKILL.md) is listed in the README table, and vice versa
#  - every SKILL.md has frontmatter name == directory name and a description
# Run before pushing; CI (.github/workflows/check-skills.yml) runs it too.
set -euo pipefail

DIR="$(cd "$(dirname "$0")/.." && pwd)"
TMPD="$(mktemp -d)"
trap 'rm -rf "$TMPD"' EXIT
STATUS=0

ACTUAL="$TMPD/actual"
LISTED="$TMPD/listed"

for d in "$DIR"/*/; do
  name="$(basename "$d")"
  [ -f "$d/SKILL.md" ] || continue
  echo "$name" >> "$ACTUAL"
done
sort -o "$ACTUAL" "$ACTUAL"

grep -oE '^\| `[a-z0-9][a-z0-9-]*` \|' "$DIR/README.md" 2>/dev/null \
  | sed -E 's/^\| `//; s/` \|$//' | sort -u > "$LISTED" || true

if ! diff -u "$LISTED" "$ACTUAL" > "$TMPD/diff" 2>&1; then
  echo "✗ README skill table is out of sync with the repo directories (- listed only, + dir only):" >&2
  cat "$TMPD/diff" >&2
  STATUS=1
fi

for name in $(cat "$ACTUAL"); do
  md="$DIR/$name/SKILL.md"
  fm="$(awk 'NR==1 && $0=="---" {inside=1; next} inside && $0=="---" {exit} inside {print}' "$md")"
  if ! printf '%s\n' "$fm" | grep -q "^name: *$name *$"; then
    echo "✗ $name/SKILL.md: frontmatter name does not match directory '$name'" >&2
    STATUS=1
  fi
  if ! printf '%s\n' "$fm" | grep -q "^description: *."; then
    echo "✗ $name/SKILL.md: missing frontmatter description" >&2
    STATUS=1
  fi
done

if [ "$STATUS" -eq 0 ]; then
  echo "✓ skills docs in sync ($(wc -l < "$ACTUAL" | tr -d ' ') skills)"
fi
exit "$STATUS"
