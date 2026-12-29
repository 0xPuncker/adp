#!/usr/bin/env bash
# ADP PreToolUse Hook — Guardrail Layer (L3)
# Blocks destructive shell commands during ADP pipeline runs.
# Install: Claude Code → Settings → Hooks → PreToolUse
#
# Receives tool input on stdin as JSON: { "tool_name": "...", "tool_input": {...} }
#
# Exit codes: 0 allows the call, 2 blocks it and shows stderr to Claude.
# Any other code is a non-blocking error: the command would still run.

set -uo pipefail

input=$(cat)

# Print one field of the hook input. Needs a real JSON parser, because commands
# often contain escaped quotes. Falls back to the raw input, which can only
# over-block, never under-block.
field() {
  if command -v node >/dev/null 2>&1; then
    printf '%s' "$input" | node -e '
      const j = JSON.parse(require("fs").readFileSync(0, "utf8"));
      const v = process.argv[1].split(".").reduce((o, k) => o?.[k], j);
      process.stdout.write(String(v ?? ""));' "$1" 2>/dev/null && return
  fi
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "$input" | jq -r ".$1 // \"\"" 2>/dev/null && return
  fi
  printf '%s' "$input"
}

tool=$(field tool_name)
case "$tool" in
  *Bash*) ;;
  *) exit 0 ;;
esac
command_val=$(field tool_input.command)

matches() { printf '%s\n' "$command_val" | grep -qE -- "$1"; }
block() { echo "ADP PreToolUse: blocked $1" >&2; exit 2; }

# rm with both recursive and force, except inside .adp/worktrees
if matches '(^|[^[:alnum:]_-])rm[[:space:]]+(-[a-zA-Z]*r[a-zA-Z]*f|-[a-zA-Z]*f[a-zA-Z]*r|(-r|-R|--recursive)[[:space:]]+(-f|--force)|(-f|--force)[[:space:]]+(-r|-R|--recursive))'; then
  matches '\.adp/worktrees' || block "rm -rf outside .adp/worktrees"
fi

matches 'git[[:space:]]+reset[[:space:]]+([^;&|]*[[:space:]])?--hard' &&
  block "git reset --hard (use git stash instead)"

matches 'git[[:space:]]+checkout[[:space:]]+([^;&|]*[[:space:]])?--([[:space:]]|$)' &&
  block "git checkout -- (discards uncommitted edits)"

matches 'git[[:space:]]+clean[[:space:]]+([^;&|]*[[:space:]])?(-[a-zA-Z]*f|--force)' &&
  block "git clean -f (deletes untracked files)"

# Any push that names main/master, forced or not
matches 'git[[:space:]]+push[[:space:]]([^;&|]*[[:space:]:+])?(main|master)([[:space:];&|]|$)' &&
  block "direct push to main — use a feature branch"

exit 0
