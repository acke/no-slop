#!/usr/bin/env bash
# shellcheck disable=SC2016 # jq programs, backticks and ${...} are meant literally
# Tests for the outbound slop gate (scripts/slop-gate.sh), focused on the
# model-name attribution rule. Run from anywhere:
#   bash tests/test-slop-gate.sh
# Needs jq on PATH, like the plugin itself. Prints one line per check and
# exits non-zero if anything failed.
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
gate=$root/scripts/slop-gate.sh
pass=0 fail=0

# The rule's exact wording, from its one source: the bullet in AGENTS-snippet.md.
rule=$(grep -E '^- Agent-drafted text' "$root/AGENTS-snippet.md" | head -n 1 | sed 's/^- //')
if [ -z "$rule" ]; then
  echo "FAIL: the attribution rule bullet is not in AGENTS-snippet.md"
  exit 1
fi

gate_run() { # gate_run <SLOP_LEVEL> <tool json> -> sets $out
  out=$(printf '%s' "$2" | env CLAUDE_PLUGIN_ROOT="$root" SLOP_GUARD=on SLOP_LEVEL="$1" bash "$gate")
}

expect() { # expect <label> <substring that must be in $out>
  if printf '%s' "$out" | grep -Fq -- "$2"; then
    pass=$((pass + 1)); echo "ok   $1"
  else
    fail=$((fail + 1)); echo "FAIL $1"
    echo "  wanted: $2"; echo "  got:    ${out:-<no output>}"
  fi
}

refuse() { # refuse <label> <substring that must NOT be in $out>
  if printf '%s' "$out" | grep -Fq -- "$2"; then
    fail=$((fail + 1)); echo "FAIL $1"
    echo "  unwanted: $2"; echo "  got:      ${out:-<no output>}"
  else
    pass=$((pass + 1)); echo "ok   $1"
  fi
}

slack() { # slack <message text> -> MCP tool json
  printf '{"tool_name":"mcp__test__slack_send_message","tool_input":{"channel":"C123","text":"%s"}}' "$1"
}

# The advice shows where it should ------------------------------------------

gate_run normal "$(slack 'Meeting notes: we shipped the export. Check the numbers before forwarding.')"
expect "no attribution -> rule shows" "naming the model that generated the text"
expect "no attribution -> exact snippet wording, no drift" "$rule"

gate_run normal "$(slack 'Meeting notes: we shipped the export. (Drafted with auto.)')"
expect "auto is not a model name -> rule shows" "never the tool name or"

gate_run normal "$(slack 'Meeting notes: we shipped the export. (Drafted with Claude Code.)')"
expect "tool name is not a model name -> rule shows" "naming the model that generated the text"

gate_run normal '{"tool_name":"Bash","tool_input":{"command":"gh pr create --title Fix --body Crash on start is fixed."}}'
expect "PR text with no attribution -> rule shows" "naming the model that generated the text"

# ...and not where it should not --------------------------------------------

gate_run normal "$(slack 'Meeting notes: we shipped the export. (Drafted with claude-opus-4-5.)')"
refuse "text already names the model -> no rule" "naming the model that generated the text"
expect "text already names the model -> base checklist still shows" "Point in the first line"

gate_run normal "$(slack 'Meeting notes: we shipped the export. (Drafted with GPT-5.)')"
refuse "other model name -> no rule" "naming the model that generated the text"

gate_run normal "$(slack 'Meeting notes: we shipped the export. (Drafted with AI; exact model unavailable.)')"
refuse "unavailable-model fallback is compliant -> no rule" "naming the model that generated the text"

gate_run quiet "$(slack 'Meeting notes: we shipped the export.')"
refuse "quiet level keeps only the base checklist -> no rule" "naming the model that generated the text"
expect "quiet level -> base checklist still shows" "Point in the first line"

# What counts as naming the model ---------------------------------------------

# mcp <tool_input json> -> Slack send with exactly that tool_input
mcp() { jq -cn --argjson i "$1" '{tool_name:"mcp__test__slack_send_message",tool_input:$i}'; }
# comment <body> <description> -> Bash gh pr comment
comment() {
  jq -cn --arg c "gh pr comment 1 --body '$1'" --arg d "$2" \
    '{tool_name:"Bash",tool_input:{command:$c,description:$d}}'
}
advised="The user's attribution rule:"
advises() { gate_run normal "$2"; expect "advice: $1" "$advised"; }
accepts() { gate_run normal "$2"; refuse "accepted: $1" "$advised"; }

advises "auto, digit in the Bash description" "$(comment 'Drafted with auto' 'Comment on PR 1')"
advises "Sonnet, digit in channel_id" "$(mcp '{"message":"Drafted with Sonnet","channel_id":"C0123ABC"}')"
advises "auto, digit in thread_ts" "$(mcp '{"message":"Drafted with auto","thread_ts":"1700000000.1234"}')"
advises "auto, then a count" "$(slack 'Drafted with auto, 3 passes')"
advises "tool name with a version" "$(slack 'Drafted with Claude Code 2.1')"
advises "not a label at all" "$(slack 'We drafted with the team of 4')"
advises "model and version in separate fields" "$(mcp '{"subject":"Drafted with Claude","message":"5 things"}')"

accepts "Claude Opus 5.6" "$(slack 'Shipped. (Drafted with Claude Opus 5.6.)')"
accepts "GPT-5" "$(slack 'Shipped. (Drafted with GPT-5.)')"
accepts "claude-opus-4-5" "$(slack 'Shipped. (Drafted with claude-opus-4-5.)')"
accepts "gemini-2.5 in a Gmail htmlBody" "$(mcp '{"htmlBody":"<p>(Drafted with gemini-2.5.)</p>"}')"
accepts "nested Docs insertText" "$(mcp '{"requests":[{"insertText":{"text":"(Drafted with GPT-5.)"}}]}')"
accepts "exact fallback" "$(slack 'Shipped. (Drafted with AI; exact model unavailable.)')"
accepts "label in a gh comment body" "$(comment 'Done. (Drafted with Claude Opus 5.6.)' 'Comment on the PR')"

# One source for the wording ---------------------------------------------------

gate_run normal "$(slack 'Shipped.')"
expect "rule has the label form" "(Drafted with <actual model name>.)"
expect "rule has the fallback form" "(Drafted with AI; exact model unavailable.)"
expect "rule is complete" "before any send."
gate_run quiet "$(slack 'Shipped.')"
expect "checklist points to the wording" "$root/AGENTS-snippet.md"

if grep -Fq '${CLAUDE_PLUGIN_ROOT}/AGENTS-snippet.md' "$root/skills/no-slop/SKILL.md"; then
  pass=$((pass + 1)); echo "ok   skill points to the snippet"
else
  fail=$((fail + 1)); echo "FAIL skill points to the snippet"
fi

tmp=$(mktemp -d)
printf '%s\n' '- Agent-drafted text going out under my name:' '  wrapped second line' 'lazy third line.' '- Next bullet.' >"$tmp/AGENTS-snippet.md"
out=$(printf '%s' "$(slack 'Shipped.')" | env CLAUDE_PLUGIN_ROOT="$tmp" SLOP_GUARD=on SLOP_LEVEL=normal bash "$gate")
expect "wrapped bullet is read whole" "under my name: wrapped second line lazy third line."
refuse "wrapped bullet stops at the next one" "Next bullet"
rm -r "$tmp"

# Model names people actually write ------------------------------------------

for name in '`claude-opus-4-5`' accounts/fireworks/models/glm-5p3 anthropic/claude-sonnet-4-5 \
  DeepSeek-V3 'DeepSeek R1' 'Kimi K2.5' 'Gemini Pro 3' 'Mistral Large 3' ChatGPT-5 gpt-oss \
  'Claude Mythos' codex-mini-latest GPT-5.1-Codex o3; do
  accepts "$name" "$(mcp "$(jq -cn --arg t "Shipped. (Drafted with $name.)" '{message:$t}')")"
done
for name in Codex 'Codex CLI 0.5' claude-code 'a team of 4'; do
  advises "$name" "$(slack "Drafted with $name")"
done

# Every MCP tool in hooks.json, in its own payload shape ----------------------

long="lines of code $(printf 'word %.0s' $(seq 1 300))"

payload() { # payload <tool name> -> tool_input with $long where the text goes
  local shape
  case $1 in
    slack_send_message) shape='{channel_id:"C0123ABC",message:$t,thread_ts:"1700000000.1234"}' ;;
    slack_schedule_message) shape='{channel_id:"C0123ABC",message:$t,post_at:1800000000}' ;;
    slack_create_canvas) shape='{title:"Notes",content:$t}' ;;
    slack_update_canvas) shape='{canvas_id:"F0123ABC",sections:[{edit_type:"append",section_id:"s1",content:$t}]}' ;;
    save_comment) shape='{issueId:"ABC-1",body:$t}' ;;
    save_document) shape='{title:"Notes",content:$t}' ;;
    save_status_update) shape='{type:"project",project:"P",body:$t}' ;;
    addOrEditJiraIssueComment) shape='{cloudId:"c1",issueIdOrKey:"ABC-1",commentBody:$t}' ;;
    createConfluenceContent) shape='{cloudId:"c1",parent:{spaceId:"1"},contentType:"page",title:"Notes",body:{format:"html",value:$t}}' ;;
    updateConfluenceContent) shape='{cloudId:"c1",contentId:"1",edits:[{name:"replaceNode",localId:"a1",value:$t}]}' ;;
    update_doc) shape='{documentId:"d1",requests:[{insertText:{location:{index:1},text:$t}}]}' ;;
    send_message | create_draft) shape='{to:["a@example.com"],subject:"Notes",body:$t}' ;;
    reply) shape='{messageId:"m1",htmlBody:$t}' ;;
    forward) shape='{messageId:"m1",to:["a@example.com"],forwardText:$t}' ;;
    submit_diff_review) shape='{comments:[{path:"a.sh",line:1,body:$t}]}' ;;
    *) return 1 ;;
  esac
  jq -cn --arg name "mcp__test__$1" --arg t "$long" "{tool_name:\$name,tool_input:$shape}"
}

tools=$(jq -r '.hooks.PreToolUse[].matcher | select(startswith("mcp__")) | capture("__\\((?<t>[^)]+)\\)").t' "$root/hooks/hooks.json" | tr '|' ' ')
[ -n "$tools" ] || { echo "FAIL: no tools read from hooks.json"; exit 1; }
for tool in $tools; do
  if ! json=$(payload "$tool"); then
    fail=$((fail + 1)); echo "FAIL tool: $tool has no payload in this test"; continue
  fi
  words=$(printf '%s' "$json" | jq -r '[.tool_input | .. | strings] | join(" ")' | wc -w | tr -d ' ')
  gate_run normal "$json"
  expect "tool: $tool word count" "about $words words"
  expect "tool: $tool volume" "It cites volume"
done

# Existing behaviour unchanged -----------------------------------------------

out=$(printf '%s' "$(slack 'Hi.')" | env CLAUDE_PLUGIN_ROOT="$root" SLOP_GUARD=off bash "$gate")
refuse "SLOP_GUARD=off -> no output" "Slop check"

out=$(printf '%s' '{"tool_name":"Bash","tool_input":{"command":"ls -la"}}' | env CLAUDE_PLUGIN_ROOT="$root" SLOP_GUARD=on bash "$gate")
refuse "unrelated Bash command -> no output" "Slop check"

# Advisory even when the snippet is missing ----------------------------------

tmp=$(mktemp -d)
out=$(printf '%s' "$(slack 'Meeting notes: we shipped the export.')" \
  | env CLAUDE_PLUGIN_ROOT="$tmp" SLOP_GUARD=on SLOP_LEVEL=normal bash "$gate")
refuse "snippet missing -> no rule text" "naming the model that generated the text"
expect "snippet missing -> base checklist still shows" "Point in the first line"
rmdir "$tmp"

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
