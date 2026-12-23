/**
 * Generate a deterministic, local-only candidate seed from registered Admin
 * capabilities. The output is never approved or published by this command.
 *
 * Run from the repository root:
 *   deno run --allow-read --allow-write supabase/scripts/generate_admin_ai_learning_candidates.ts
 */
import {
  buildCapabilityLearningScenarios,
  generateCapabilityLearningPage,
  LEARNING_GENERATOR_VERSION,
} from "../functions/ai-assistant/learning-dataset.ts";

const output = Deno.args.find((arg) => !arg.startsWith("--")) ??
  "supabase/seed/admin_ai_learning_candidates_v1.jsonl";
const force = Deno.args.includes("--force");
try {
  await Deno.stat(output);
  if (!force) throw new Error(`output_exists_use_force:${output}`);
} catch (error) {
  if (!(error instanceof Deno.errors.NotFound)) throw error;
}

await Deno.mkdir(new URL("../seed/", import.meta.url), { recursive: true });
const file = await Deno.open(output, {
  create: true,
  truncate: force,
  write: true,
  createNew: !force,
});
const encoder = new TextEncoder();
let cursor: string | null = null;
let generated = 0;
const utteranceKeys = new Set<string>();
const scenarioKeys = new Set<string>();
const dialectCounts = new Map<string, number>();
const toolCounts = new Map<string, number>();
try {
  for (;;) {
    const page = generateCapabilityLearningPage({
      afterCursor: cursor,
      limit: 250,
    });
    const text = page.candidates.map((candidate) => {
      const normalized = candidate.utterance.normalize("NFKC")
        .toLocaleLowerCase()
        .replace(/[\u064B-\u065F\u0670\u0640]/g, "")
        .replace(/[!?؟،,.;:()[\]{}"'`]/g, " ")
        .replace(/\s+/g, " ").trim();
      if (utteranceKeys.has(normalized)) {
        throw new Error(
          `duplicate_generated_utterance:${candidate.candidate_key}`,
        );
      }
      utteranceKeys.add(normalized);
      scenarioKeys.add(candidate.canonical_scenario_key);
      dialectCounts.set(
        candidate.dialect,
        (dialectCounts.get(candidate.dialect) ?? 0) + 1,
      );
      toolCounts.set(
        candidate.source_tool,
        (toolCounts.get(candidate.source_tool) ?? 0) + 1,
      );
      return JSON.stringify(candidate);
    }).join("\n");
    if (text) {
      const bytes = encoder.encode(`${text}\n`);
      let offset = 0;
      while (offset < bytes.length) {
        const written = await file.write(bytes.subarray(offset));
        if (written === 0) throw new Error("learning_seed_write_stalled");
        offset += written;
      }
    }
    generated += page.candidates.length;
    if (!page.has_more) break;
    cursor = page.next_cursor;
  }
} finally {
  file.close();
}

console.log(JSON.stringify(
  {
    output,
    generator_version: LEARNING_GENERATOR_VERSION,
    canonical_scenarios: buildCapabilityLearningScenarios().length,
    generated_utterances: generated,
    unique_utterances: utteranceKeys.size,
    unique_scenarios: scenarioKeys.size,
    unique_tools: toolCounts.size,
    dialect_counts: Object.fromEntries(dialectCounts),
    review_state: "candidate",
    approved: 0,
    published: 0,
    evaluation_corpus_imported: false,
  },
  null,
  2,
));
