# no-slop

A Claude Code plugin that helps you avoid sending colleagues AI slop. Based on the [No AI Slop manifesto](https://www.slopmanifesto.com/): slop is putting less effort into something than the reader must spend understanding it.

The hooks are advisory. They add a reminder to Claude's context; they don't block you. The one exception is the Stop check, which asks for one rewrite per turn.

## Install

```
/plugin marketplace add acke/no-slop
/plugin install no-slop@no-slop
```

Requires `jq`, `git` and `python3` on PATH.

## What it does

| Guard | Fires on | Does |
|---|---|---|
| Outbound checklist | Slack, mail, Linear, Jira, Confluence and Google Docs writes; `gh pr create\|comment\|review`, `gh issue create\|comment` | Reminds Claude: point first, claims verified or labelled, shorter than needed, say when an agent drafted it, you saw the exact text. Slack sends are steered to drafts. |
| PR size nudge | `git push`, `gh pr create` | Warns when the branch diff is over 400 lines or 15 files and suggests stacked PRs. Lockfiles and `go.sum` don't count. |
| Stop check | End of each turn | Once per turn, asks Claude to rewrite if it claims "done" without saying how it checked, or the reply is over 500 words of prose. |
| `no-slop` skill | Drafting or sending text for others | The checklist and habits above, loaded on demand. |

## Configure

Environment variables:

| Variable | Default | Effect |
|---|---|---|
| `SLOP_GUARD` | `on` | `off` disables all three hooks |
| `SLOP_PR_LINES` | `400` | Changed lines before the PR size warning |
| `SLOP_PR_FILES` | `15` | Changed files before the PR size warning |
| `SLOP_STOP_WORDS` | `500` | Prose words before the Stop check asks for a cut |

The MCP matcher in `hooks/hooks.json` lists tool-name suffixes such as `slack_send_message`. If your connector names differ, edit that list.

## Other tools

Hooks work in Claude Code only. For Codex or other agents, paste [AGENTS-snippet.md](AGENTS-snippet.md) into your `AGENTS.md`.

## Limits

- The checks are heuristics. A reply can be long and fine, or short and slop. The hooks only make you look.
- The `gh` match is on command text, so a commit message that contains "gh pr create" triggers the checklist. It's harmless.
- Reviewing your own output is still your job. Hooks nudge; they don't replace reading.

## License

MIT
