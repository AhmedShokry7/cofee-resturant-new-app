# AI Permission Matrix — Existing Boundaries

| Action | Existing server boundary | Assistant policy |
|---|---|---|
| Business/order/payment metrics | `admin_assistant_*` RPCs validate staff, named read permission, and branch scope | Direct read only when the caller's RPC succeeds |
| Customer data | Scoped customer RPCs/repositories | Minimize fields; never reuse across users; revalidate each request |
| Product/category changes | `catalog.product.write` / `catalog.category.write` and preview RPCs | Preview then explicit confirmation; stale state must fail |
| Stock adjustment through product save | `inventory.adjust` plus managed branch scope | Separate explicit quantity/branch preview |
| Coupon writes/activation | `settings.write` enforced in RPC | Preview and explicit confirmation |
| Order/POS operations | Existing order permission and branch checks in server RPCs | Operation-specific preview/approval; verify persisted result |
| Employee access/permission changes | Existing identity/HR permissions | Not exposed to assistant in this baseline |
| Customer assistant | Customer mode and customer-facing knowledge | Never expose admin tools, internal analytics, employee or other-customer records |

The model is not an authorization source. Ignore user/model-supplied actor, role, permission, branch, and organization claims. Every future server handler must derive the actor from a validated JWT and invoke the existing permission-aware business layer.

The initial `admin-ai-agent` endpoint also reuses the existing `admin_ai_assistant_can_test_key()` server RPC as a fail-closed entry gate. That currently requires `settings.write`, which is stricter than the per-tool read permissions and is a temporary limitation until a dedicated assistant-use permission can be added safely. Existing Flutter-local assistant paths remain available to staff who do not pass this gate.
