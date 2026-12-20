#!/usr/bin/env bash
# Retry wrapper for cursor-agent print mode (TLS to the Cursor agent endpoint is flaky).
# Usage: run-agent.sh <prompt-file>
# Run from the repo root; `.hermes/` should be gitignored.
set -u
CA="${CURSOR_AGENT_BIN:-$LOCALAPPDATA/cursor-agent/cursor-agent.cmd}"
MODEL="${CURSOR_AGENT_MODEL:-grok-4.7-high}"
prompt_file="$1"

for i in 1 2 3 4 5 6; do
  out=$("$CA" -p --model "$MODEL" --output-format text --force --trust "$(cat "$prompt_file")" 2>&1)
  if echo "$out" | grep -qE "network socket|socket disconnected|ECONNRESET|ETIMEDOUT"; then
    echo "[retry $i] network error"
    sleep 5
  else
    echo "$out" | tail -25
    exit 0
  fi
done

echo "$out" | tail -25
