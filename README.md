# no-slop

A Claude Code plugin that helps you avoid sending colleagues AI slop. Based on the [No AI Slop manifesto](https://www.slopmanifesto.com/): slop is putting less effort into something than the reader must spend understanding it. Using AI isn't slop. Passing its output along without owning it is.

The hooks are advisory. They add a reminder to Claude's context and don't block you. The one exception is the Stop check, which asks for one rewrite per turn. [docs/manifesto-map.md](docs/manifesto-map.md) shows which part of the manifesto each guard covers, and what no tool can cover.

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
| Model attribution | Same (normal level and up) | Agent-drafted text going out under the user's name gets a `(Drafted with <actual model name>.)` line: the model that generated the text, never the tool name or `auto`; `(Drafted with AI; exact model unavailable.)` if the model isn't knowable. The reminder is skipped when the sent text has `Drafted with` followed by a listed model family and its version, or the fallback (see [Limits](#limits)). The hook reads the rule from [AGENTS-snippet.md](AGENTS-snippet.md) and the skill points to it. |
| Length and volume | Same | Names the word count when text is over 250 words. Flags volume metrics (lines of code, tokens, PRs merged, agents running) and asks what shipped and who it helps. |
| Duplicate pages | New Confluence page, Slack canvas, Linear document | Search for an existing page first and update it. |
| Review ownership | `gh pr create` | List what you read yourself, and what only an agent or tool checked. |
| PR size | `git push`, `gh pr create` | Over 400 lines or 15 files: suggests stacked PRs. Lockfiles and `go.sum` don't count. |
| Workarounds | Same | Counts added `TODO`, `HACK`, `workaround`, `@ts-ignore`, `eslint-disable`, `nolint`, `# noqa`, skipped tests. Flags diffs that are almost all additions. |
| Stop check | End of each turn | Once per turn, asks Claude to rewrite if it claims "done" without saying how it checked, or the reply is over 500 words of prose. |
| Intent first | A short prompt asking for a doc, plan, ticket or message (strict level only) | Asks for your intent before Claude drafts. |
| `no-slop` skill | Drafting or sending text for others | The checklist and habits above, loaded on demand. |
| `/no-slop:log` | You run it | Logs slop feedback you got. On the second hit of a theme it proposes a guard. |
| `/no-slop:reply-to-slop` | You run it | Drafts a kind "please review it first" reply to someone who sent you slop. |

## Configure

Environment variables:

| Variable | Default | Effect |
|---|---|---|
| `SLOP_GUARD` | `on` | `off` disables every hook |
| `SLOP_LEVEL` | `normal` | `quiet`: base checklist, size check and Stop check only. `normal`: adds word count, volume, model-attribution, duplicate-page, review, workaround and additions checks. `strict`: adds the intent-first nudge |
| `SLOP_PR_LINES` | `400` | Changed lines before the PR size warning |
| `SLOP_PR_FILES` | `15` | Changed files before the PR size warning |
| `SLOP_MSG_WORDS` | `250` | Words in an outbound message before the length warning |
| `SLOP_INTENT_WORDS` | `25` | Longest prompt the intent nudge treats as "short" |
| `SLOP_STOP_WORDS` | `500` | Prose words before the Stop check asks for a cut |
| `NO_SLOP_LOG` | `~/.claude/no-slop-log.md` | Where `/no-slop:log` writes |

Match the effort to the stakes. A throwaway script doesn't need the same care as a PR to a shared repo. Use `SLOP_GUARD=off` or `SLOP_LEVEL=quiet` for the former.

The MCP matcher in `hooks/hooks.json` lists tool-name suffixes such as `slack_send_message`. If your connector names differ, edit that list.

## Other tools

Hooks work in Claude Code only. For Codex or other agents, paste [AGENTS-snippet.md](AGENTS-snippet.md) into your `AGENTS.md`. The attribution rule's wording lives in the snippet, where the hook and the skill get it. A copy you paste elsewhere doesn't update itself.

## Changing the plugin

A change to the plugin needs a new `version` in `.claude-plugin/plugin.json`, or people who have it installed never get the change.

## Limits

- The checks are heuristics. A reply can be long and fine, or short and slop. The hooks only make you look.
- The `gh` match is on command text, so a commit message that contains "gh pr create" triggers the checklist. It's harmless.
- Marker and metric patterns are English and code-comment conventions. They miss other wording.
- The model-attribution check looks for `Drafted with` followed by a known model: claude, opus, sonnet, haiku, fable, mythos, gpt, chatgpt, gemini, llama, mistral, qwen, deepseek, kimi, glm or grok with a version number, or o1-style, gpt-oss, Claude Mythos or a `codex-` name, or the exact fallback. Backticks and a provider path are fine. Anything else, such as `Drafted with Sonnet.` or an unlisted model, gets the reminder again. It can't tell whether the name is true.
- The attribution, length and volume checks read the command for `gh`, and every string in the tool input for other tools, so ids add a few words to the count.
- Pressure to ship more, faster is a cause of slop that no hook fixes. That's a team conversation.
- Reviewing your own output is still your job. Hooks nudge; they don't replace reading.

## License

MIT
