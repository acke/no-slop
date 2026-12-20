# Manifesto map

What the [No AI Slop manifesto](https://www.slopmanifesto.com/) asks for, and which part of this plugin covers it. Paraphrased; read the original for the full text.

| Idea from the manifesto | Covered by | Notes |
|---|---|---|
| Slop is less effort to produce than the reader spends understanding | Outbound checklist, word count, Stop check | Length is a proxy. A short message can still be slop. |
| Slop is asymmetric: producing is cheap, reviewing costs the same | PR size check, review-ownership reminder | Thresholds are env vars. |
| Slop in code comes from working around problems, and tools lean toward adding | Workaround markers, additions-only check | Counts markers in added lines. Misses workarounds with no marker. |
| Slop compounds: agents read and copy what's in the knowledge base | Duplicate-page reminder | Only on creating pages. It can't see what already exists. |
| Do your own thinking and understand the problem before the work starts | Intent-first nudge (strict), `no-slop` skill | Only fires on short prompts that ask for drafts. |
| Own the intent, taste and consequences | Outbound checklist item 5, Slack drafts | You still have to read it. |
| Say when an agent wrote it, and check the parts that matter | Outbound checklist item 4 | A reminder to Claude, not an enforced label. |
| Tell senders kindly when they send slop | `/no-slop:reply-to-slop` | Drafts only. It never sends. |
| Agent reviews and linters are useful but not enough; review at least a subset | Review-ownership reminder on `gh pr create` | Depends on the stakes. |
| Outcomes matter more than lines, PRs, tokens or agents | Volume-metric flag | English phrases only. |
| A mistake that happens twice becomes a guardrail | `/no-slop:log` | Proposes a guard on the second hit and asks before adding it. |
| Anything a tool can catch, let it catch | This plugin | Hooks are heuristics; add real linters and CI checks too. |
| Unreviewed output isn't always bad | `SLOP_GUARD`, `SLOP_LEVEL` | Scale the care to the stakes. |
| Pressure causes slop; slop erodes the will to fight it | Not covered | A team and management conversation. |
| No one has this figured out | Not covered | Tune the thresholds and drop what annoys you. |
