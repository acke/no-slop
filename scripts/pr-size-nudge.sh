#!/usr/bin/env bash
# PreToolUse on `git push` and `gh pr create`. Reviewing costs the same however
# fast the code was written, so warn when the branch diff is bigger than a
# reviewer can hold. Advisory: never blocks. Thresholds: SLOP_PR_LINES (400),
# SLOP_PR_FILES (15). Lockfiles and go.sum are not counted.
[ "${SLOP_GUARD:-on}" = off ] && exit 0
command -v jq >/dev/null || exit 0

input=$(cat)
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
printf '%s' "$cmd" | grep -Eq '(^|[;&|(]|[[:space:]])(git[[:space:]]+push|gh[[:space:]]+pr[[:space:]]+create)([[:space:]]|$)' || exit 0
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty')
[ -n "$cwd" ] && cd "$cwd" 2>/dev/null
git rev-parse --git-dir >/dev/null 2>&1 || exit 0

base=$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null)
[ -n "$base" ] || base=origin/main
git rev-parse --verify --quiet "$base" >/dev/null || exit 0
[ "$(git rev-parse HEAD)" = "$(git rev-parse "$base")" ] && exit 0

stat=$(git diff --numstat "$base"...HEAD -- . ':!*.lock' ':!package-lock.json' ':!pnpm-lock.yaml' ':!go.sum' 2>/dev/null) || exit 0
[ -n "$stat" ] || exit 0
files=$(printf '%s\n' "$stat" | wc -l | tr -d ' ')
lines=$(printf '%s\n' "$stat" | awk '$1 ~ /^[0-9]+$/ {n += $1 + $2} END {print n + 0}')

max_lines=${SLOP_PR_LINES:-400}
max_files=${SLOP_PR_FILES:-15}
[ "$lines" -le "$max_lines" ] && [ "$files" -le "$max_files" ] && exit 0

msg="Reviewer cost: this branch changes $lines lines in $files files vs $base (limit $max_lines lines / $max_files files). Slop is cheap to write and costly to review. Before pushing, propose splitting into stacked PRs (one logical change each), or tell the user why it must be one. Mention it; do not block."
jq -n --arg m "$msg" '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$m}}'
