---
description: Log slop feedback you received; on the second hit of a theme, propose a guard
argument-hint: <where> | <what was flagged> | <theme>
---

Log slop feedback in `${NO_SLOP_LOG:-$HOME/.claude/no-slop-log.md}`: $ARGUMENTS

1. If the file doesn't exist, create it with the header `# Slop feedback log` and the line `Format: YYYY-MM-DD | where | what was flagged | theme`.
2. Append one line in that format with today's date. If `$ARGUMENTS` has no theme, pick a short one yourself (for example: too long, unverified claim, agent text not marked, PR too big, stale fact, duplicate page) and say which.
3. Count earlier lines with the same theme.
4. If this theme is now on its second line or more, propose one guard that catches it without relying on care: a hook, a linter or CI check, a PR or message template line, or a rule in `AGENTS.md`. Name the exact change. Ask before making it.
5. Otherwise confirm the log line in one sentence.

Anything a tool can catch, let it catch. Source: https://www.slopmanifesto.com/
