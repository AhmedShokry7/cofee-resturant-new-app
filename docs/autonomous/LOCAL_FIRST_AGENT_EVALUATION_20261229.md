# Local-first Agent component review · 2026-12-29

This is an extension of the existing Customer/Admin Agent Runtime. The review
checked current repository/package documentation, license declarations,
platform matrices, and published benchmark scope. Upstream benchmark numbers are
not treated as Zurich-app results.

| Candidate | License / current status | Platform and model evidence | Fit decision |
| --- | --- | --- | --- |
| [flutter_edge_ai](https://github.com/DenisovAV/flutter_edge_ai) | MIT; pub.dev lists 2.9.6, published two days before this review. Its API and package split have changed repeatedly. | Android/iOS/web/desktop; separate LiteRT, ONNX, llama.cpp and OS-model packages. Arabic quality belongs to the selected model and has not been shown for this app. | Keep as the leading optional inference/embedding adapter candidate. Do not add its engine binaries or model downloads until a pinned multilingual embedding profile passes our held-out Arabic/dialect and device checks. |
| [llamadart](https://github.com/leehack/llamadart) | MIT; actively maintained with pinned native runtime artifacts. | llama.cpp and LiteRT-LM on native platforms, WebGPU on web. An LLM is materially larger and slower than the deterministic flows this project can already answer locally. Arabic quality depends on model weights and quantization. | Do not put an LLM in the standard app or routine route. Re-evaluate only as an explicit optional download after device, model-license, RAM, latency, and battery tests. |
| [memlocal_core / memlocal](https://github.com/memlocal/memlocal_core) | Apache-2.0 core. Flutter package is currently 0.1.0 and marked early release; pub.dev identifies its uploader as unverified. | Rust/CozoDB FFI for Android/iOS; native toolchain required. The Flutter surface currently exposes store and vector search, while deduplication and multi-channel retrieval remain in the core but are not surfaced by the binding. Embeddings and extraction providers are caller-supplied. No Arabic result is published. | Do not adopt yet. The binding is too early and leaves the project to build the privacy, ownership, embedding, and lifecycle integration around it. |
| [on_device_rag](https://github.com/guru-prasath-j/on_device_rag) | MIT; small pure-Dart package. | Cross-platform Dart and JSON persistence. The built-in `HashingEmbeddingModel` is lexical hashing; Unicode tokenization is not evidence of Arabic semantic quality. | Not suitable as the semantic embedding engine. Its simple interfaces are useful design references only. |
| [mobile_rag_engine](https://github.com/dev07060/mobile_rag_engine) | MIT; pub.dev currently lists 0.24.0 and recent releases. | Rust, SQLite, ONNX, hybrid vector/BM25 search. Supports Android/iOS/macOS/Windows x64, not web or Windows ARM; Android API 24 and iOS 16 minimum. Its default MiniLM pack is English-only. Published retrieval results cover English/Korean, not Arabic or Egyptian/Saudi dialect. | Do not adopt across both apps: Admin is Flutter Web and Arabic quality is unproven. Could be reconsidered for a mobile-only corpus if these constraints change. |
| [instinct](https://github.com/koscak-labs/instinct) | Apache-2.0; active Rust CLI/MCP project. | Designed for desktop coding-agent hooks. Its default bank is shared by all agents under one OS user, not isolated by app account. | Do not use in either customer-facing app; the default ownership model violates account isolation. |

## Runtime alternatives

### Edge0 Admin option · 2026-12-29

- Evaluated Edge0 against the Admin-only optional local inference request and
  the current development device (16 GB RAM, Intel UHD 730, no NVIDIA GPU).
- Edge0's current docs list 8B and 35B as preview tiers. The same docs state
  that tool use, multi-step planning, and long-horizon agent tasks are not yet
  well optimized; its latest 120B/145B Windows releases require NVIDIA CUDA.
- Do not integrate Edge0 into the Admin Agent Runtime on this device. It would
  add a second orchestration provider without verified Arabic quality, tool
  correctness, latency, or memory evidence. Keep the server-side zero-cost
  provider route and deterministic offline responder. Re-evaluate only after a
  supported Windows model/runtime and a real Admin tool-call benchmark exist.
- No Edge0 binary, model, dependency, local endpoint, or configuration was
  installed or added. This is a fit decision from published capability and
  device evidence, not a local inference benchmark.

- ONNX Runtime is a mature cross-platform runtime with Android CPU/NNAPI and
  iOS support, but its official mobile guide does not provide a Dart/Flutter
  API. The current Flutter Edge AI ONNX adapter supplies that application
  layer; it is a fast-moving dependency that needs a pinned-version build and
  device check.
- Google now develops LiteRT. TensorFlow Lite packages are in maintenance
  mode, so new work should evaluate LiteRT rather than add a legacy TFLite
  plugin. Runtime license does not grant rights to model weights.
- Candidate multilingual models must be separately checked. [intfloat/multilingual-e5-small](https://huggingface.co/intfloat/multilingual-e5-small) is MIT, 384-dimensional, and lists 94 supported
  languages; the model card warns low-resource languages can degrade. Its
  roughly 118M parameters and max 512-token input make it a download, not an
  acceptable default bundle. `paraphrase-multilingual-MiniLM-L12-v2` is
  Apache-2.0 and covers 50 languages, but likewise needs actual Arabic dialect
  and device evaluation. EmbeddingGemma has mobile-facing tooling but uses
  Google's Gemma terms, so it is not the first commercial-use choice.

## Implementation direction

1. Reuse Customer's existing Arabic normalization, intent examples, approved
   app-help/coffee knowledge, user-scoped learned intents, and memory-consent
   flow. Reuse Admin's existing offline responder and Learning Center; do not
   create a second shared-learning corpus.
2. Add a shared, deterministic local routing/retrieval boundary to both apps.
   Local results may resolve app help, explicit preferences, known follow-ups,
   and approved static knowledge. Live price, stock, orders, payments, and
   permission decisions always fall through to the server Agent Runtime.
3. Keep local memory account-scoped and consent-governed. Never cache changing
   business facts or synchronize a personal memory into shared learning.
4. Define a replaceable embedding interface. First measure current deterministic
   routing and a multilingual ONNX candidate on a held-out Arabic/English set;
   only then enable model download. Gate optional LLM download separately.
5. Measure AI calls per 100 tasks, local resolution and correctness, dialect
   understanding, retrieval accuracy, p50/p95, token use, model/storage size,
   device RAM/battery, and account-isolation regressions. The 70% call-reduction
   target remains a target until the held-out run proves it.

No third-party package or model has been added based on repository claims alone.
Customer answers explicitly returned by a reviewed local coffee/help article
now stay on-device. Admin checks stable local facts and approved article
retrieval before invoking its model runtime. A repository-level mocked session
verifies that approved article retrieval bypasses `admin-ai-agent`, while
operational facts remain on the permission-scoped path. Product/customer state
and actions stay on their existing server flows. The Customer representative routing fixture
contains 76 tasks: its recorded previous policy would request the model for 59,
and the current policy requests it for 5 (91.5% fewer in this fixture), while
69 queries receive an explicitly grounded local article answer. This is a
deterministic regression fixture, not an independent held-out quality study or
a production-call measurement. A cross-app shared memory/search engine,
model-backed embeddings, and held-out/device measurements remain unfinished.
