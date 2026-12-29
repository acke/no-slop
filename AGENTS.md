## Before you push
When asked to push or open a PR (drafts too), first review what would go out, against the target branch:
- Performance: find which performance tool applies and run it. With none, look for growing loops, repeated calls, missing limits.
- Security: review input handling, permissions, secrets, new endpoints.
- Docs: what is now wrong or missing? Offer to update it.
- Observability: which logs, metrics or errors are needed to see in production that it works?
- Tests: what to run, in which environments, with what config (VDC for example). Offer to write the test spec.
- PR split: can it be smaller PRs, by environment or change type?
- Feature flag: should it be behind one?
Read past the diff: what the change relies on (permissions, wiring, config, docs) and what it does to what already exists.
Report only what is relevant or missing, one line each: the file, what goes wrong, what to do. No passed or N/A lines.
Ask whether to address it before you push. If nothing is missing, push. Add no checklist to the PR.
Follow this repo's own rules for PRs, testing and deployment.
