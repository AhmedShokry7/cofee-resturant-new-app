# AI Evaluation Results

**Status:** added deterministic unit tests for OpenAI-compatible tool-call parsing, explicit OpenRouter selection without fallback, model slug canonicalization, registry allowlisting, argument/window validation, iterative tool-result handoff, unknown-tool rejection, call bounds, and fixed RPC mapping. Nine new Deno tests pass. These use mocked model/RPC dependencies and do not establish live model/tool selection quality. No 200-case agent evaluation dataset exists yet.

Required next suite: at least 200 varied cases across Saudi/Egyptian Arabic, English and mixed language; follow-ups/typos; ambiguity; all major business domains; tool selection/parameters; permission and branch denial; confirmation replay/staleness; numerical accuracy; prompt injection; provider and tool failure. Separate model-only scoring from TEST database integration. Publish denominators, versions, provider/model, failures, and date; do not state 100% accuracy without evidence.
