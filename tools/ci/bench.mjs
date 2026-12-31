// Times the free writing models on the same briefs and prints what they wrote, to weigh speed against quality.
// Uses a few of the day's free requests and touches nothing that is live.
import { gemini } from "../../backend/src/provider.ts";
import { write } from "../../backend/src/briefs.ts";
const env = (thinking) => ({ GEMINI_API_KEY: process.env.GEMINI_API_KEY, GEMINI_THINKING: thinking, GEMINI_LITE_THINKING: thinking });
const plans = {
  "ar-SA": { kind: "topic", english: "Acute gastroenteritis in children", core: "acute gastroenteritis", scope: "children", field: "health" },
  ar: { kind: "topic", english: "Volcanic ash", core: "volcanic ash", scope: "", field: "science" },
};
const runs = (process.env.RUNS || "gemini-3.5-flash-lite:,gemini-3.5-flash-lite:low,gemini-3.5-flash-lite:medium,gemini-3.8-flash:low")
  .split(",").map((r) => r.split(":"));
for (const [language, plan] of Object.entries(plans)) {
  await Promise.all(runs.map(async ([model, thinking]) => {
    const name = `${language} ${model} ${thinking || "own choice"}`;
    const began = Date.now();
    const at = () => ((Date.now() - began) / 1000).toFixed(1);
    let sources, first;
    try {
      const brief = await write(gemini(env(thinking), model), plan, language, { reading: () => { sources ??= at(); }, draft: () => { first ??= at(); } });
      const points = brief.sections.flatMap((s) => s.points);
      console.log(`\n=== ${name}: sources ${sources}s, first lines ${first}s, finished ${at()}s; quick ${brief.quick.length}, sections ${brief.sections.length}, points ${points.length}, traps ${brief.traps.length}, questions ${brief.questions.length}, sources ${brief.sources.length}\n`
        + `* ${brief.takeaway}\n${brief.quick.map((l) => `- ${l.text} ${l.sources}`).join("\n")}\n`
        + brief.sections.map((s) => `# ${s.title}\n${s.points.map((l) => `  - ${l.text} ${l.sources}`).join("\n")}`).join("\n")
        + `\nTRAPS\n${brief.traps.map((l) => `- ${l.text}`).join("\n")}\nQUESTIONS\n${brief.questions.map((q) => `- ${q.question} => ${q.answer}`).join("\n")}`);
    } catch (error) { console.log(`\n=== ${name}: failed after ${at()}s (sources ${sources}s): ${error.code ?? error.message}`); }
  }));
}

// The bulletin, written by one model at a time.
const { makeEdition } = await import("../../backend/src/news.ts");
for (const [model, thinking] of (process.env.NEWS || "gemini-4-hydrogen:low,gemini-3.8-flash:low,gemini-3.8-flash:").split(",").map((r) => r.split(":"))) {
  const began = Date.now();
  try {
    const e = await makeEdition({ ...env(thinking), PUBLIC_PROVIDER: "gemini", GEMINI_BEST_MODELS: model, HEDGE_MS: "85000" }, "world", "ar", "", "PS");
    console.log(`\n=== news ar ${model} ${thinking || "own choice"}: ${((Date.now() - began) / 1000).toFixed(1)}s, ${e.engine}, ${e.stories.length} stories, opening ${e.opening}\n${e.title}\n${e.intro}\n${e.stories.map((s) => `- ${s.title}: ${s.text}`).join("\n")}\n${e.close}`);
  } catch (error) { console.log(`\n=== news ar ${model} ${thinking || "own choice"}: failed after ${((Date.now() - began) / 1000).toFixed(1)}s: ${error.code ?? error.message}`); }
}
