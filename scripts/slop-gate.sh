#!/usr/bin/env bash
# PreToolUse on outbound writes (Slack/mail/Linear/Jira/Confluence/Docs MCP writes,
# gh pr|issue create|comment|review). Injects a short checklist so Claude checks
# the text before a colleague has to read it. Advisory: never blocks.
# Rationale: slopmanifesto.com ("less effort to produce than to understand").
[ "${SLOP_GUARD:-on}" = off ] && exit 0
command -v jq >/dev/null || exit 0

input=$(cat)
tool=$(printf '%s' "$input" | jq -r '.tool_name // empty')

# Bash: only gh pr|issue create|comment|review. The settings `if` filter is not
# reliable on compound commands, so filter here.
if [ "$tool" = Bash ]; then
  cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
  printf '%s' "$cmd" | grep -Eq '(^|[;&|(]|[[:space:]])gh[[:space:]]+(pr|issue)[[:space:]]+(create|comment|review)([[:space:]]|$)' || exit 0
fi

msg='Slop check before this goes to a colleague. (1) Point in the first line? (2) Every number, link, quote and claim verified this session, or labelled unverified? (3) Shorter than the reader needs? Cut what they would skip. (4) Agent-drafted? Say so in one line unless the user says otherwise. (5) Did the user see this exact text? If not, show it first. Fix gaps, do not just mention them.'

case "$tool" in
  *__slack_send_message|*__slack_schedule_message)
    msg="$msg Prefer slack_send_message_draft so the user reads it in Slack before it sends." ;;
esac

jq -n --arg m "$msg" '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$m}}'
