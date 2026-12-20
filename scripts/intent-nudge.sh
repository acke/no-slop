#!/usr/bin/env bash
# UserPromptSubmit. When a short prompt asks Claude to draft something for other
# people, remind Claude to get the user's own intent first (our own thinking
# before a model's first draft, https://www.slopmanifesto.com/).
# Only runs at SLOP_LEVEL=strict. SLOP_GUARD=off disables.
[ "${SLOP_GUARD:-on}" = off ] && exit 0
[ "${SLOP_LEVEL:-normal}" = strict ] || exit 0
command -v jq >/dev/null || exit 0

prompt=$(jq -r '.prompt // empty')
[ -n "$prompt" ] || exit 0
words=$(printf '%s' "$prompt" | wc -w | tr -d ' ')
[ "$words" -le "${SLOP_INTENT_WORDS:-25}" ] || exit 0

printf '%s' "$prompt" | grep -Eiq '\b(write|draft|compose|prepare|create|make|put together)\b.*\b(doc|document|plan|prd|spec|rfc|proposal|ticket|issue|announcement|message|email|update|summary|post|report|reply)\b' || exit 0

msg='The user asked for something others will read, in a short prompt. Before drafting: if they gave no intent, ask for it in one or two lines (what is the point, who reads it, what should they do). Their thinking first, the model draft second. Then read the relevant code, docs or thread before writing. (slopmanifesto.com)'
jq -n --arg m "$msg" '{hookSpecificOutput:{hookEventName:"UserPromptSubmit",additionalContext:$m}}'
