/**
 * The part of a JSON text that is already complete, as a value: everything up to the last finished
 * item, with the open lists and objects closed. `undefined` until there is something to read.
 */
export function partialJSON(text: string): any {
  const open: string[] = [];
  let inString = false;
  let cut = 0;
  let closers = "";
  const mark = (at: number) => { cut = at; closers = [...open].reverse().join(""); };
  for (let i = 0; i < text.length; i++) {
    const c = text[i]!;
    if (inString) {
      if (c === "\\") i++;
      else if (c === '"') inString = false;
      continue;
    }
    if (c === '"') inString = true;
    else if (c === "{") open.push("}");
    else if (c === "[") open.push("]");
    else if (c === "}" || c === "]") { open.pop(); mark(i + 1); }
    // A comma ends the item before it, which is then safe to show.
    else if (c === ",") mark(i);
  }
  if (!cut) return undefined;
  try {
    return JSON.parse(text.slice(text.indexOf("{"), cut) + closers);
  } catch {
    return undefined;
  }
}
