// How long the free writers take on a real brief, by thinking level.
const doc = await (await fetch("https://en.wikipedia.org/w/api.php?action=query&prop=extracts&explaintext=1&format=json&formatversion=2&titles=Febrile%20seizure", { headers: { "user-agent": "JustSummarize lab" } })).json();
const text = doc.query.pages[0].extract.slice(0, 26000);
const schema = { type: "object", properties: { title: { type: "string" }, sections: { type: "array", items: { type: "object", properties: { title: { type: "string" }, points: { type: "array", items: { type: "string" } } } } } } };
const run = async (model, level) => {
  const s = Date.now();
  try {
    const r = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, { method: "POST", headers: { "content-type": "application/json", "x-goog-api-key": process.env.GEMINI_API_KEY }, signal: AbortSignal.timeout(150000),
      body: JSON.stringify({ systemInstruction: { parts: [{ text: "Write an exam-ready brief in Arabic: 9 sections, 4 to 7 points each, at most 28 words a point, only facts in the source." }] }, contents: [{ role: "user", parts: [{ text }] }], generationConfig: { responseMimeType: "application/json", responseJsonSchema: schema, maxOutputTokens: 18000, ...(level ? { thinkingConfig: { thinkingLevel: level } } : {}) } }) });
    const d = await r.json();
    console.log(`## ${model} ${level || "default"} ${r.status} ${((Date.now() - s) / 1000).toFixed(1)}s ${JSON.stringify(d.usageMetadata ?? d.error ?? {}).replace(/\s+/g, " ").slice(0, 420)}`);
  } catch (e) { console.log(`## ${model} ${level || "default"} ${((Date.now() - s) / 1000).toFixed(1)}s ${e}`); }
};
for (const [m, l] of [["gemini-4-hydrogen", "low"], ["gemini-4-hydrogen", ""], ["gemini-3.8-flash", "low"], ["gemini-3.8-flash", ""], ["gemini-3.5-flash-lite", "minimal"], ["gemini-3.5-flash-lite", "low"]]) await run(m, l);
