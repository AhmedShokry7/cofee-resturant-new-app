# AI Agent Implementation Checklist

- [x] Inspect existing admin assistant, Edge Function, scoped RPCs, and assistant migrations.
- [x] Confirm local project reference matches the documented shared TEST reference.
- [x] Record the database migration/backup blocker from the existing audit.
- [x] Inventory currently exposed admin assistant capability families.
- [ ] Reconcile all local and remote migration history and obtain/test a restorable backup.
- [x] Implement bounded authenticated server-side model tool loop and reviewed read-only registry.
- [ ] Verify configured OpenRouter model supports native tool calling and run an authorized connection check.
- [ ] Add model-driven tool selection, provider failure, invalid response and handler authorization tests.
- [ ] Add durable user-isolated admin conversations/tasks and task recovery.
- [ ] Expand verified read-only tools and then connect model-selected write previews to explicit caller-bound confirmation.
- [ ] Bind trusted page/selected-record context to assistant turns.
- [ ] Rebuild assistant workspace, structured result/action components, and AI control center.
- [ ] Separate and verify customer agent capabilities and retrieval visibility.
- [ ] Build 200+ evaluation cases and run permission, injection, numerical and failure tests.
- [ ] Run controlled database scenarios A–J, actual visual QA and release validation.

No production-readiness claim is made. Completed checkboxes indicate repository/audit work, not rollout.
