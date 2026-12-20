#!/usr/bin/env bash
# PreToolUse on `git push` and `gh pr create`. Reviewing costs the same however
# fast the code was written (https://www.slopmanifesto.com/), so warn when the
# branch diff is bigger than a reviewer can hold, adds workaround markers, or only
# adds. Advisory: never blocks.
# Env: SLOP_GUARD=off disables. SLOP_LEVEL=quiet keeps only the size check.
# SLOP_PR_LINES (400), SLOP_PR_FILES (15). Lockfiles and go.sum are not counted.
[ "${SLOP_GUARD:-on}" = off ] && exit 0
command -v jq >/dev/null || exit 0
level=${SLOP_LEVEL:-normal}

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

excl=(-- . ':!*.lock' ':!package-lock.json' ':!pnpm-lock.yaml' ':!go.sum')
stat=$(git diff --numstat "$base"...HEAD "${excl[@]}" 2>/dev/null) || exit 0
[ -n "$stat" ] || exit 0
files=$(printf '%s\n' "$stat" | wc -l | tr -d ' ')
adds=$(printf '%s\n' "$stat" | awk '$1 ~ /^[0-9]+$/ {n += $1} END {print n + 0}')
dels=$(printf '%s\n' "$stat" | awk '$2 ~ /^[0-9]+$/ {n += $2} END {print n + 0}')
lines=$((adds + dels))

max_lines=${SLOP_PR_LINES:-400}
max_files=${SLOP_PR_FILES:-15}
notes=""

if [ "$lines" -gt "$max_lines" ] || [ "$files" -gt "$max_files" ]; then
  notes="This branch changes $lines lines in $files files vs $base (limit $max_lines lines / $max_files files). Slop is cheap to write and costly to review. Propose stacked PRs (one logical change each), or tell the user why it must be one."
fi

if [ "$level" != quiet ]; then
  markers=$(git diff -U0 "$base"...HEAD "${excl[@]}" 2>/dev/null | grep -E '^\+[^+]' |
    grep -Ec '\b(TODO|FIXME|HACK|XXX)\b|[Ww]ork-?[Aa]round|@ts-ignore|@ts-expect-error|eslint-disable|nolint|# noqa|type: ignore|pragma: no cover|\.skip\(|\bxit\(|@Ignore|t\.Skip\(|#\[ignore\]')
  if [ "${markers:-0}" -gt 0 ]; then
    notes="$notes The diff adds $markers workaround or suppression markers (TODO, HACK, ts-ignore, eslint-disable, skipped tests...). Slop grows when problems are worked around instead of solved. Fix the cause, or tell the user why not."
  fi
  if [ "$adds" -ge 200 ] && [ $((dels * 10)) -lt "$adds" ]; then
    notes="$notes The diff is almost all additions (+$adds/-$dels). Ask what can be deleted or reused instead of added."
  fi
fi

[ -n "$notes" ] || exit 0
msg="Reviewer cost: $notes Mention it to the user; do not block. (slopmanifesto.com)"
jq -n --arg m "$msg" '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$m}}'
