# Automation engine design and current state

## Persisted foundation
`marketing.workflows` stores JSON definition/status/version. `save_workflow_draft` validates one trigger, node types, unique IDs, edge references, and acyclic graphs. `marketing.workflow_runs` and `marketing.jobs` include state, idempotency keys, schedule times, lock lease fields, attempts, and dead-letter status. Templates remain drafts.

## Not yet implemented
There is no always-on worker/cron consumer in this change. The Admin app does not execute workflows, and save/preview does not activate or deliver. Node execution, branch evaluation, wait scheduling, lock renewal, retry backoff, dead-letter recovery, consent/frequency gates, and execution history UI remain open tasks.

## Required worker contract
Claim eligible jobs with `FOR UPDATE SKIP LOCKED`; lease and heartbeat claims; use a unique idempotency key per transition/delivery; cap retries with exponential backoff; move exhausted work to dead letter; recheck audience eligibility, consent, purchase state, frequency limits and provider state immediately before delivery; persist provider response IDs and sanitized error codes; emit audit records. A campaign/workflow must require approval before entering active state.

## Time handling
Store timestamps in UTC. Interpret business-authored schedules in `Asia/Riyadh`, preserving the chosen zone and local schedule for audit. No worker is deployed by the current workspace change.
