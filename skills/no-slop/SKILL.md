---
name: no-slop
description: Before sending anything AI-drafted to a colleague (message, PR description, ticket, doc, review), check it so the reader does not pay for your shortcuts. Use when drafting or sending text, code or plans that other people will read or review.
---

# No slop

Slop is putting less effort into something than you ask the reader to spend understanding it. Using AI is fine. Passing its output along without owning it is not. Background: https://www.slopmanifesto.com/

## Before you draft

1. Ask the user for their intent in one or two lines if they gave none. Their thinking comes first, the model's draft second.
2. Read the existing code, docs or thread first. Don't draft from the prompt alone.

## Before it leaves

1. **Point first.** The reader gets the conclusion or the ask in line one.
2. **Smallest thing.** Cut what the reader would skip. Prefer deleting to adding.
3. **Verified or labelled.** Every number, link, quote, API behavior and "it works" was checked in this session, or is marked unverified. Say what you ran and what you didn't.
4. **Owned.** The user read the exact text. If an agent drafted it and it goes out under the user's name, add the attribution line, unless the user says otherwise. It names the model: follow the "Agent-drafted text" rule in `${CLAUDE_PLUGIN_ROOT}/AGENTS-snippet.md`.
5. **Right size.** A diff over a few hundred lines or 15 files: propose stacked PRs, one logical change each.
6. **Outcomes, not volume.** Say what shipped and who it helps, not lines, PRs, tokens or agents.

## When something gets flagged

Keep a short log of slop feedback you receive (date, where, what, theme); `/no-slop:log` does it. A theme that appears twice gets a guard (hook, lint, template line), not a promise to be careful. Anything a tool can catch, let it catch.

## When you receive slop

Say so, kindly, and ask the sender to review it first. Most people have needed that note. `/no-slop:reply-to-slop` drafts it.
