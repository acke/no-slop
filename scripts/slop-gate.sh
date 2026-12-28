#!/usr/bin/env bash
# PreToolUse on outbound writes (Slack/mail/Linear/Jira/Confluence/Docs MCP writes,
# gh pr|issue create|comment|review). Injects a short checklist so Claude checks
# the text before a colleague has to read it. Advisory: never blocks.
# Rationale: https://www.slopmanifesto.com/ (less effort to produce than to understand).
# SLOP_GUARD=off disables. SLOP_LEVEL=quiet keeps only the base checklist.
[ "${SLOP_GUARD:-on}" = off ] && exit 0
command -v jq >/dev/null || exit 0
level=${SLOP_LEVEL:-normal}

input=$(cat)
tool=$(printf '%s' "$input" | jq -r '.tool_name // empty')
cmd=""

# Bash: only gh pr|issue create|comment|review. The hook `if` filter is not
# reliable on compound commands, so filter here.
if [ "$tool" = Bash ]; then
  cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
  printf '%s' "$cmd" | grep -Eq '(^|[;&|(]|[[:space:]])gh[[:space:]]+(pr|issue)[[:space:]]+(create|comment|review)([[:space:]]|$)' || exit 0
fi

# One source for the attribution wording: the rule bullet in AGENTS-snippet.md.
snippet="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}/AGENTS-snippet.md"

msg="Slop check before this goes to a colleague. (1) Point in the first line? (2) Every number, link, quote and claim verified this session, or labelled unverified? (3) Shorter than the reader needs? Cut what they would skip. (4) Agent-drafted? Add a line naming the model, unless the user says otherwise; wording in $snippet. (5) Did the user see this exact text? If not, show it first. Fix gaps, do not just mention them."

case "$tool" in
  *__slack_send_message|*__slack_schedule_message)
    msg="$msg Prefer slack_send_message_draft so the user reads it in Slack before it sends." ;;
esac

if [ "$level" != quiet ]; then
  # Every string, so no connector's text field is missed. One per line, so the
  # model check cannot join a label to a digit in the next field. For Bash only
  # the command: its description is not sent.
  if [ "$tool" = Bash ]; then
    text=$cmd
  else
    text=$(printf '%s' "$input" | jq -r '.tool_input | .. | strings')
  fi

  # The whole bullet, including wrapped lines.
  rule=$(awk '/^- / { if (found) exit; found = /^- Agent-drafted text/ }
              found && (/^$/ || /^#/) { exit }
              found { sub(/^- /, ""); sub(/^[ \t]+/, ""); printf "%s%s", sep, $0; sep = " " }' "$snippet" 2>/dev/null)
  if [ -n "$rule" ]; then
    # A model family with its version, or a model named without one, after
    # optional quoting and a provider path. An unlisted model gets the reminder
    # again, which beats missing "auto".
    family='(claude|opus|sonnet|haiku|fable|mythos|chatgpt|gpt|gemini|llama|mistral|qwen|deepseek|kimi|glm|grok)'
    qualifier='(claude|opus|sonnet|haiku|fable|pro|flash|large|medium|small|mini)'
    versioned="((anthropic|openai|google) )?${family}([ -]?${qualifier})*[ -]?[a-z]?[0-9]"
    unversioned='o[0-9]|(claude[ -])?mythos|gpt-oss|codex-[a-z0-9]'
    if ! printf '%s' "$text" | grep -Eiq "drafted with [^a-z0-9]{0,3}([a-z0-9._-]+/)*(${versioned}|${unversioned})" \
      && ! printf '%s' "$text" | grep -Eiq 'drafted with AI; exact model unavailable'; then
      msg="$msg The user's attribution rule: $rule"
    fi
  fi

  words=$(printf '%s' "$text" | wc -w | tr -d ' ')
  max=${SLOP_MSG_WORDS:-250}
  [ "$words" -gt "$max" ] && msg="$msg This text is about $words words (limit $max). The reader pays for each one; cut to what they need."

  if printf '%s' "$text" | grep -Eiq 'lines of code|\bLOC\b|tokens? (used|spent|burned|consumed)|PRs? (merged|opened|shipped)|[0-9]+ (parallel )?(sub-?)?agents|agents? running'; then
    msg="$msg It cites volume (lines, tokens, PRs or agents). Say what shipped and who it helps instead."
  fi

  kb=""
  case "$tool" in
    *__createConfluenceContent|*__slack_create_canvas) kb=1 ;;
    *__save_document) [ -z "$(printf '%s' "$input" | jq -r '.tool_input.id // empty')" ] && kb=1 ;;
  esac
  [ -n "$kb" ] && msg="$msg New knowledge-base page: search for an existing one first and update it instead of duplicating. Agents copy what they read, so stale or duplicate pages spread."

  if printf '%s' "$cmd" | grep -Eq 'gh[[:space:]]+pr[[:space:]]+create'; then
    msg="$msg PR description: list what you read yourself in the diff, and what only an agent or a tool checked. Agent review alone is not enough."
  fi
fi

msg="$msg (slopmanifesto.com)"
jq -n --arg m "$msg" '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$m}}'
