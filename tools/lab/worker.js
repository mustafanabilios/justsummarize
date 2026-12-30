// Temporary lab Worker: tries Workers AI models through the binding. Deleted after the test.
const FACTS = `[1] Yemen: The Houthis update the death toll from the Saudi Arabian airstrike on Mocha to 37 people killed. (Reuters)
[2] Haiti: The Ivory Coast deploys 750 military personnel to Haiti to join the United Nations Gang Suppression Force, its first military deployment outside Africa. (AP)`;
export default { async fetch(req, env) {
  const u = new URL(req.url);
  if (u.searchParams.get("k") !== env.LAB_KEY) return new Response("no", { status: 403 });
  if (u.pathname === "/models") { const m = await env.AI.models({ task: "Text Generation", per_page: 200 }); return Response.json(m.map((x) => x.name)); }
  const model = u.searchParams.get("m");
  try {
    const started = Date.now();
    const schema = { type: "object", properties: { title: { type: "string" }, script: { type: "string" } }, required: ["title", "script"], additionalProperties: false };
    const out = await env.AI.run(model, { messages: [
      { role: "system", content: "You write radio news bulletins in Modern Standard Arabic for an international network. Use only the facts given. Name the outlet for each claim. Numbers in words. No Latin letters. Around 90 words. Reply with JSON only: {\"title\": string, \"script\": string}." },
      { role: "user", content: FACTS }], max_tokens: 2500, temperature: 0.3, response_format: { type: "json_schema", json_schema: u.searchParams.get("wrap") ? { name: "bulletin", schema } : schema } });
    return Response.json({ ms: Date.now() - started, out });
  } catch (e) { return Response.json({ error: String(e.message ?? e) }); }
} };
