#!/usr/bin/env bash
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
