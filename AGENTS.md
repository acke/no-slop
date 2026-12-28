## Before you push
When asked to push or open a PR, first review everything that would go out, against the target branch.
Check:
- Performance: repeated calls, growing loops, blocking work, missing limits or timeouts. Use the repo's performance tool if it has one.
- Security: input handling, permissions, secrets, new endpoints.
- Docs: is anything now wrong or missing?
- Observability: can someone tell in production whether it works (errors, logs, metrics, analytics)?
- Test spec: how to test it, in which environment, with what special setup (for example VDC).
- PR split: can a part ship or be reverted on its own?
- Feature flag: should this be behind one?
Follow this repo's own rules for PRs, testing and deployment.
Report only what matters or is missing, one line each, with the file. Do not list what passed.
Then ask whether to fix first or push as is. If you found nothing, say so in one line and push.
