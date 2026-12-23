import {
  assert,
  assertEquals,
} from "https://deno.land/std@0.224.0/assert/mod.ts";
import {
  ADMIN_CAPABILITY_REGISTRY,
  parseToolArguments,
} from "./admin-agent.ts";
import { selectOperationalLearningExamples } from "./operational-learning.ts";
import {
  buildCapabilityLearningScenarios,
  generateCapabilityLearningPage,
  LEARNING_GENERATOR_VERSION,
} from "./learning-dataset.ts";

Deno.test("learning generator has one canonical scenario per registered tool", () => {
  const scenarios = buildCapabilityLearningScenarios();
  assertEquals(scenarios.length, ADMIN_CAPABILITY_REGISTRY.all().length);
  assertEquals(
    new Set(scenarios.map((scenario) => scenario.source_tool)).size,
    scenarios.length,
  );
  assertEquals(new Set(scenarios.map((scenario) => scenario.domain)).size, 15);
  for (const scenario of scenarios) {
    assert(scenario.scenario_key.startsWith(`cap_${scenario.source_tool}_`));
    assert(scenario.question_ar.length > 12);
    assert(scenario.question_en.length > 12);
    assert(
      scenario.expected_steps.some((step) =>
        step.tool === scenario.source_tool
      ),
    );
    assert(scenario.expected_steps.length <= 6);
  }
});

Deno.test("generated cases validate tool schemas and context dependencies", () => {
  const scenarios = buildCapabilityLearningScenarios();
  const available = new Set(
    ADMIN_CAPABILITY_REGISTRY.all().map((tool) => tool.name),
  );
  for (const scenario of scenarios) {
    const rows = [{
      knowledge_key: scenario.scenario_key,
      payload: {
        learning_schema_version: 1,
        intent: scenario.intent,
        dialect: "mixed",
        label: "positive",
        question_ar: scenario.question_ar,
        question_en: scenario.question_en,
        expected_steps: scenario.expected_steps.map((step) => ({
          tool: step.tool,
          arguments: step.arguments,
          depends_on: step.depends_on,
        })),
        required_permissions: scenario.required_permissions,
        preconditions: [],
        common_misunderstandings: [],
      },
    }];
    const selected = selectOperationalLearningExamples(
      rows,
      available,
      (tool, args) => {
        try {
          parseToolArguments(JSON.stringify(args), tool);
          return true;
        } catch {
          return false;
        }
      },
      1,
      (name) => {
        const tool = ADMIN_CAPABILITY_REGISTRY.find(name);
        return tool
          ? {
            requiresContexts: [
              ...(tool.requiresContext ? [tool.requiresContext] : []),
              ...(tool.requiresContexts ?? []),
            ],
            contextKey: tool.contextKey,
          }
          : undefined;
      },
    );
    assertEquals(selected.length, 1, scenario.source_tool);
  }
});

Deno.test("candidate pages resume by stable keyset cursor without duplicate utterances", () => {
  const onePage = generateCapabilityLearningPage({ limit: 1000 });
  assertEquals(onePage.candidates.length, 1000);
  assert(onePage.has_more);
  assert(onePage.next_cursor);

  const secondPage = generateCapabilityLearningPage({
    afterCursor: onePage.next_cursor,
    limit: 1000,
  });
  assert(!secondPage.has_more);
  assertEquals(secondPage.next_cursor, null);
  assertEquals(secondPage.candidates.length, 272);

  const all = [...onePage.candidates, ...secondPage.candidates];
  assertEquals(all.length, 1272);
  assertEquals(new Set(all.map((item) => item.candidate_key)).size, all.length);
  assertEquals(
    new Set(
      all.map((item) => item.utterance.normalize("NFKC").toLocaleLowerCase()),
    ).size,
    all.length,
  );
  assert(all.every((item) => item.review_status === "candidate"));
  assert(all.every((item) => item.synthetic_fixture));
  assert(
    all.every((item) => item.generator_version === LEARNING_GENERATOR_VERSION),
  );
  assertEquals(new Set(all.map((item) => item.dialect)).size, 6);
});

Deno.test("candidate paging is deterministic across smaller resumable batches", () => {
  const all: string[] = [];
  let cursor: string | null = null;
  for (;;) {
    const page = generateCapabilityLearningPage({
      afterCursor: cursor,
      limit: 37,
    });
    all.push(...page.candidates.map((candidate) => candidate.candidate_key));
    if (!page.has_more) break;
    cursor = page.next_cursor;
  }
  const first = generateCapabilityLearningPage({ limit: 1000 });
  const second = generateCapabilityLearningPage({
    afterCursor: first.next_cursor,
    limit: 1000,
  });
  assertEquals(
    all,
    [...first.candidates, ...second.candidates].map((candidate) =>
      candidate.candidate_key
    ),
  );
});
