# Differential Security Review — Theme Studio Preview Boundary

## Executive summary

| Severity | Findings |
|---|---:|
| Critical | 0 |
| High | 0 |
| Medium | 1, remediated |
| Low | 1 defense-in-depth improvement, remediated |

**Recommendation:** Conditional approval for the local code change. Production preview transport remains unverified until the configured host and native WebView2 behavior are exercised.

The Admin preview accepted a remote HTTP origin from `PREVIEW_BASE_URL`. If a release or deployment configuration selected such a host, an on-path attacker could alter the preview page and spoof messages from the origin that the Admin had selected as trusted. Remote origins now require HTTPS, HTTP is limited to loopback development hosts, and URL credentials are rejected. The session binding now uses a 128-bit cryptographically secure nonce.

## Scope and changes

Reviewed the changed hunks in:

| File | Change | Risk | Callers / consumers |
|---|---|---|---|
| `app/admin_app/lib/features/visual_editor/domain/preview_protocol.dart:66` | Validate remote HTTPS, loopback-only HTTP, host presence, and absence of URL user-info before returning the preview origin. | High: transport trust boundary | Two platform callers: Admin Web iframe and Windows WebView2. |
| `app/admin_app/lib/features/visual_editor/presentation/manager/visual_editor_cubit.dart:119` | Replace timestamp plus `math.Random()` suffix with 16 bytes from `Random.secure()`, URL-safe Base64 encoded. | High: message session binding | One Cubit constructor creates the nonce; it is reused for preview messages and message IDs. |
| `app/admin_app/test/preview_protocol_test.dart:214` | Cover HTTPS remote, loopback HTTP, remote HTTP, unsupported scheme, and credential-bearing URL cases. | Low | Direct tests of the origin policy. |
| `app/admin_app/test/visual_editor_cubit_test.dart:235` | Assert the session ID has the 128-bit URL-safe token shape. | Low | Direct test of nonce encoding/length. |

The review used `HEAD` as the baseline. `git blame` showed the origin parser and weaker session generator predated this change; no security validation was removed. The Admin Editor's other pre-existing worktree changes were not treated as part of these two reviewed hunks.

## Findings

### Medium — Remote HTTP preview could spoof trusted editor messages — fixed

**Affected code:** `previewOriginOf`, consumed by the Web iframe and Windows WebView2.

**Attacker model:** An attacker able to observe or modify traffic to a remote HTTP preview host, where the application was built/configured with that remote URL.

**Attack path:** The Admin derives its expected message origin from the configured preview URL. Under remote HTTP, the attacker can replace the preview document and emit editor protocol messages with the expected origin. This can spoof preview readiness, selection, or property/tree events and alter the local editor preview state. This does not bypass database authorization, Modern owner approval, or server-side publishing safeguards.

**Exploitability:** Medium. Requires a remote HTTP preview configuration and a network position capable of modifying that traffic. The shipped fallback is HTTPS, but the build-time override made insecure configuration possible.

**Remediation:** Require HTTPS for remote hosts; allow HTTP only for `localhost`, `127.0.0.1`, and `::1`. Reject user-info and unsupported schemes. Regression tests cover these cases.

### Low — Preview session nonce had a small predictable suffix — fixed

**Affected code:** `VisualEditorCubit._generateSessionId`.

The previous identifier used a millisecond timestamp plus one of 10,000 `math.Random()` values. Origin and source validation remain the primary controls, so this was not independently sufficient to spoof a cross-origin message. It nevertheless provided weak session separation if the preview URL or execution context were exposed.

**Remediation:** Generate 128 bits using `Random.secure()` and encode them with URL-safe Base64. A regression verifies the `ve_` prefix and 22-character Base64URL token shape.

## Verification and coverage

- `flutter test test/visual_editor_cubit_test.dart test/preview_protocol_test.dart test/visual_editor_errors_test.dart`: **75/75 passed**.
- `flutter analyze` on both modified Dart production files and the two direct test files: **no issues found**.
- Preview origin call graph: two production consumers, Web and Windows; both use the shared validator before accepting protocol origin.
- Customer-side bridge independently validates the parent window source, exact parent origin, and session ID before accepting inbound commands.
- Database authorization and Modern publish approval remain server-side; no publish or database call was made by these tests.

## Limitations and remaining verification

- These tests exercise the shared policy and local protocol contracts, not the hosted preview deployment or native WebView2 navigation/message transport.
- Release build configuration for `PREVIEW_BASE_URL` was not changed or rebuilt. Remote migration, deployment, theme publication, and active-theme changes were not performed.
- No external endpoint or account was probed.

## Methodology

Focused review of the two security-sensitive changed functions and direct callers; baseline inspection with `git blame` and history search; blast-radius enumeration; adversarial configuration/network scenario; targeted protocol and editor regression tests. Confidence is high for the local URL-policy and nonce behavior, and limited for production transport because the hosted/native integration is not part of this evidence.
