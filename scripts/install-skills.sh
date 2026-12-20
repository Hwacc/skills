#!/usr/bin/env bash
# Install skills from this repo into the Magpie Library, then tick the chosen agents.
# Usage (from repo root: ./install.sh ...):
#   bash scripts/install-skills.sh                              # interactive picker
#   bash scripts/install-skills.sh --list                       # list repo skills + Library state
#   bash scripts/install-skills.sh --all --agents pi,claude
#   bash scripts/install-skills.sh --skills infra-servers,vault-note --agents pi
# Options: --skills a,b | --all | --agents a,b|all | --list | --no-sync | --dry-run | -h
set -euo pipefail

DIR="$(cd "$(dirname "$0")/.." && pwd)"

MAGPIE="${MAGPIE:-}"
if [ -z "$MAGPIE" ]; then
  if command -v magpie >/dev/null 2>&1; then
    MAGPIE="$(command -v magpie)"
  elif [ -x "/Applications/magpie.app/Contents/MacOS/magpie" ]; then
    MAGPIE="/Applications/magpie.app/Contents/MacOS/magpie"
  elif [ -x "/Applications/Magpie.app/Contents/MacOS/magpie" ]; then
    MAGPIE="/Applications/Magpie.app/Contents/MacOS/magpie"
  else
    echo "magpie CLI not found in PATH (and not at /Applications/magpie.app). Install/open Magpie first." >&2
    exit 1
  fi
fi

usage() {
  cat <<'USAGE'
Install skills from this repo into the Magpie Library, then tick the chosen agents.
Usage (from repo root: ./install.sh ...):
  bash scripts/install-skills.sh                              # interactive picker
  bash scripts/install-skills.sh --list                       # list repo skills + Library state
  bash scripts/install-skills.sh --all --agents pi,claude
  bash scripts/install-skills.sh --skills infra-servers,vault-note --agents pi
Options: --skills a,b | --all | --agents a,b|all | --list | --no-sync | --dry-run | -h
USAGE
}

ALL_SKILLS=()
for d in "$DIR"/*/; do
  name="$(basename "$d")"
  [ -f "$DIR/$name/SKILL.md" ] || continue
  case "$name" in
    .*|scripts) continue ;;
  esac
  ALL_SKILLS+=("$name")
done
if [ "${#ALL_SKILLS[@]}" -eq 0 ]; then
  echo "No skills (dirs with SKILL.md) found in $DIR" >&2
  exit 1
fi

# Known Magpie agent ids (as accepted by `magpie library skill agents`).
KNOWN_AGENTS="claude copilot cursor dsh grok pi zed"

detect_agents() {
  # Map display names from `magpie ls` to agent ids.
  "$MAGPIE" ls 2>/dev/null | awk '
    /^[[:space:]]+Claude Code/    { print "claude" }
    /^[[:space:]]+Pi[[:space:]]/   { print "pi" }
    /^[[:space:]]+Cursor CLI/     { print "cursor" }
    /^[[:space:]]+Copilot CLI|^[[:space:]]+GitHub Copilot/ { print "copilot" }
    /^[[:space:]]+DeepSeek Harness/ { print "dsh" }
    /^[[:space:]]+Grok Build CLI/ { print "grok" }
    /^[[:space:]]+Zed[[:space:]]/  { print "zed" }
  ' | sort -u | tr '\n' ' ' | sed 's/ $//'
}

# Library state: `<name> <agents-csv or empty>` from `magpie library` Skills section.
library_state() {
  "$MAGPIE" library 2>/dev/null | awk '
    /^Skills/ { in_skills=1; next }
    in_skills && /^[[:space:]]+[A-Za-z0-9._-]+ → / {
      name=$1
      rest=""
      for (i=3;i<=NF;i++) rest = rest (i>3 ? " " : "") $i
      gsub(/, /, ",", rest)
      if (rest == "no agent") rest = ""
      print name "\t" rest
    }
  '
}

skill_agents_in_library() {
  library_state | awk -F'\t' -v n="$1" '$1==n { print $2 }'
}

normalize_agents() {
  # Validate comma-separated agent ids; "all" = every detected agent.
  local raw="$1" out="" a
  if [ "$raw" = "all" ] || [ "$raw" = "*" ]; then
    raw="$(detect_agents)"
    [ -n "$raw" ] || raw="pi"
  fi
  raw="$(printf '%s' "$raw" | tr ',' ' ')"
  for a in $raw; do
    case " $KNOWN_AGENTS " in
      *" $a "*) ;;
      *) echo "Unknown agent '$a'. Known: $KNOWN_AGENTS (or all)" >&2; exit 2 ;;
    esac
    case ",$out," in
      *",$a,"*) ;;
      *) out="${out:+$out,}$a" ;;
    esac
  done
  [ -n "$out" ] || { echo "No agents selected" >&2; exit 2; }
  printf '%s' "$out"
}

resolve_skills() {
  # Split user input on commas/spaces; accept names or 1-based numbers or "all".
  local raw="$1" tok out="" idx total="${#ALL_SKILLS[@]}" i found
  raw="$(printf '%s' "$raw" | tr ',' ' ')"
  for tok in $raw; do
    if [ "$tok" = "all" ] || [ "$tok" = "*" ]; then
      for ((i=0; i<total; i++)); do
        case ",$out," in *",${ALL_SKILLS[$i]},"*) ;; *) out="${out:+$out,}${ALL_SKILLS[$i]}" ;; esac
      done
      continue
    fi
    if [[ "$tok" =~ ^[0-9]+$ ]]; then
      if [ "$tok" -lt 1 ] || [ "$tok" -gt "$total" ]; then
        echo "Skill number out of range: $tok" >&2; exit 2
      fi
      tok="${ALL_SKILLS[$((tok-1))]}"
    fi
    found=0
    for ((i=0; i<total; i++)); do
      if [ "${ALL_SKILLS[$i]}" = "$tok" ]; then found=1; break; fi
    done
    if [ "$found" -ne 1 ]; then
      echo "Unknown skill: $tok (use --list to see names)" >&2; exit 2
    fi
    case ",$out," in *",$tok,"*) ;; *) out="${out:+$out,}$tok" ;; esac
  done
  printf '%s' "$out"
}

print_list() {
  local state i name agents desc
  state="$(library_state)"
  echo "Repo skills in $DIR:"
  printf "  %-3s %-26s %-10s %s\n" "#" "SKILL" "LIBRARY" "AGENTS"
  for ((i=0; i<${#ALL_SKILLS[@]}; i++)); do
    name="${ALL_SKILLS[$i]}"
    agents="$(printf '%s\n' "$state" | awk -F'\t' -v n="$name" '$1==n { print $2 }')"
    if [ -n "$agents" ]; then
      printf "  %-3s %-26s %-10s %s\n" "$((i+1))" "$name" "installed" "$agents"
    elif printf '%s\n' "$state" | awk -F'\t' -v n="$name" '$1==n { found=1 } END { exit !found }'; then
      printf "  %-3s %-26s %-10s %s\n" "$((i+1))" "$name" "installed" "(none)"
    else
      printf "  %-3s %-26s %-10s %s\n" "$((i+1))" "$name" "-" "-"
    fi
  done
  echo ""
  echo "Detected agents: $(detect_agents)"
  echo "Known agent ids: $KNOWN_AGENTS"
}

pick_skills_interactive() {
  print_list
  echo ""
  printf "Select skills (numbers/names, comma-separated, or 'all'; empty to cancel): "
  local sel
  IFS= read -r sel || true
  [ -n "$sel" ] || { echo "Cancelled."; exit 0; }
  resolve_skills "$sel"
}

pick_agents_interactive() {
  local default_agents="$1" detected list i=1 a sel
  detected="$(detect_agents)"
  [ -n "$detected" ] || detected="pi"
  list="$detected $KNOWN_AGENTS"
  echo "Choose agents (numbers or ids, comma-separated, or 'all'):"
  for a in $detected; do printf "  %2d) %s\n" "$i" "$a"; i=$((i+1)); done
  printf "Agents [default: %s]: " "$default_agents"
  IFS= read -r sel || true
  if [ -z "$sel" ]; then
    normalize_agents "$default_agents"
  else
    # allow numbers referring to the detected list
    local out="" tok idx det_arr
    det_arr=($detected)
    sel="$(printf '%s' "$sel" | tr ',' ' ')"
    for tok in $sel; do
      if [[ "$tok" =~ ^[0-9]+$ ]]; then
        idx=$((tok-1))
        if [ "$idx" -ge 0 ] && [ "$idx" -lt "${#det_arr[@]}" ]; then
          tok="${det_arr[$idx]}"
        else
          echo "Agent number out of range: $tok" >&2; exit 2
        fi
      fi
      out="${out:+$out,}$tok"
    done
    normalize_agents "$out"
  fi
}

SEL_SKILLS=""
SEL_AGENTS=""
LIST_ONLY=0
NO_SYNC=0
DRY_RUN=0

while [ $# -gt 0 ]; do
  case "$1" in
    --skills) [ $# -ge 2 ] || { echo "--skills needs a value" >&2; exit 2; }; SEL_SKILLS="$SEL_SKILLS ${2:-}"; shift 2 ;;
    --skills=*) SEL_SKILLS="$SEL_SKILLS ${1#*=}"; shift ;;
    --agents) [ $# -ge 2 ] || { echo "--agents needs a value" >&2; exit 2; }; SEL_AGENTS="${2:-}"; shift 2 ;;
    --agents=*) SEL_AGENTS="${1#*=}"; shift ;;
    --all) SEL_SKILLS="$SEL_SKILLS all"; shift ;;
    --list) LIST_ONLY=1; shift ;;
    --no-sync) NO_SYNC=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

if [ "$LIST_ONLY" -eq 1 ]; then
  print_list
  exit 0
fi

if [ -z "$SEL_SKILLS" ]; then
  SEL_SKILLS="$(pick_skills_interactive)"
else
  SEL_SKILLS="$(resolve_skills "$SEL_SKILLS")"
fi
[ -n "$SEL_SKILLS" ] || { echo "No skills selected." >&2; exit 2; }

if [ -z "$SEL_AGENTS" ]; then
  if [ -t 0 ]; then
    default_agents="$(skill_agents_in_library "$(printf '%s' "$SEL_SKILLS" | cut -d, -f1)")"
    [ -n "$default_agents" ] || default_agents="pi"
    SEL_AGENTS="$(pick_agents_interactive "$default_agents")"
  else
    echo "No --agents given and stdin is not interactive; pass --agents a,b|all" >&2
    exit 2
  fi
else
  SEL_AGENTS="$(normalize_agents "$SEL_AGENTS")"
fi

echo ""
echo "Installing into Magpie Library -> agents: $SEL_AGENTS"
IFS=',' read -r -a skills_arr <<< "$SEL_SKILLS"
for name in "${skills_arr[@]}"; do
  src="$DIR/$name"
  stage="$HOME/.agents/skills/$name"
  if [ ! -f "$src/SKILL.md" ]; then
    echo "  ✗ $name: missing $src/SKILL.md" >&2
    exit 1
  fi
  echo "== $name =="
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "  would: remove library copy if present, stage $name, hand-over, agents=$SEL_AGENTS"
    continue
  fi
  mkdir -p "$HOME/.agents/skills"
  # If already in Library: remove first (Magpie keeps its backup), then reinstall fresh from repo.
  if library_state | awk -F'\t' -v n="$name" '$1==n { found=1 } END { exit !found }'; then
    "$MAGPIE" library skill rm "$name" >/dev/null 2>&1 || true
  fi
  # Clear any leftover staging path/symlink in ~/.agents/skills.
  if [ -L "$stage" ]; then rm -f "$stage";
  elif [ -e "$stage" ]; then rm -rf -- "$stage"; fi
  cp -R "$src" "$stage"
  "$MAGPIE" library skill hand-over "$name" >/dev/null
  "$MAGPIE" library skill agents "$name" "$SEL_AGENTS" >/dev/null
  echo "  ✓ $name -> $SEL_AGENTS"
done

if [ "$DRY_RUN" -eq 1 ]; then
  echo ""
  echo "Dry run only; nothing changed."
  exit 0
fi

if [ "$NO_SYNC" -eq 0 ]; then
  echo ""
  echo "== magpie library sync =="
  "$MAGPIE" library sync
else
  echo ""
  echo "Skipped sync (--no-sync); run: magpie library sync"
fi

echo ""
echo "Done. Library state:"
"$MAGPIE" library 2>/dev/null | sed -n '/^Skills/,$p' | grep -F -f <(printf '%s\n' "${skills_arr[@]}") || true
