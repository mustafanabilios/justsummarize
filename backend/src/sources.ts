// Free sources that allow commercial use: Wikipedia (CC BY-SA), Europe PMC, US and UK government
// news, and Hacker News headlines. Everything a brief says must point back to one of these items.

export interface Item {
  title: string;
  text: string;
  url: string;
  /** Who published it, as the reader sees it. */
  publisher: string;
  date?: string;
}

const UA = { "user-agent": "JustSummarize/3.2 (https://mnapp.pages.dev/justsummarize/support)" };

async function fetchText(url: string, limit = 9_000): Promise<string> {
  const response = await fetch(url, { headers: UA, signal: AbortSignal.timeout(limit) });
  if (!response.ok) throw new Error(`source ${response.status}`);
  return response.text();
}
const fetchJSON = async (url: string): Promise<any> => JSON.parse(await fetchText(url));

/** One failing source never sinks a brief. */
export async function settle(jobs: Promise<Item[]>[]): Promise<Item[]> {
  return (await Promise.allSettled(jobs)).flatMap((r) => (r.status === "fulfilled" ? r.value : []));
}

export function decode(html: string): string {
  return html
    .replace(/<!\[CDATA\[|\]\]>/g, "")
    .replace(/&lt;/g, "<").replace(/&gt;/g, ">")
    .replace(/<[^>]+>/g, " ")
    .replace(/&#x([0-9a-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16)))
    .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(Number(n)))
    .replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&nbsp;/g, " ").replace(/&amp;/g, "&")
    .replace(/\s+/g, " ")
    .trim();
}

// MARK: Wikipedia

const wiki = (params: Record<string, string>) =>
  `https://en.wikipedia.org/w/api.php?${new URLSearchParams({ format: "json", formatversion: "2", ...params })}`;

/** The article that best matches, whole, and the introduction of the next ones. */
export async function wikipedia(query: string, wholeCharacters: number): Promise<Item[]> {
  const found = await fetchJSON(wiki({ action: "query", list: "search", srsearch: query, srlimit: "3", srprop: "" }));
  const titles: string[] = (found?.query?.search ?? []).map((s: any) => String(s.title));
  const read = async (title: string, intro: boolean): Promise<Item | null> => {
    const data = await fetchJSON(wiki({
      action: "query", prop: "extracts|info", inprop: "url", explaintext: "1", exsectionformat: "wiki", redirects: "1", titles: title,
      ...(intro ? { exintro: "1" } : {}),
    }));
    const page = data?.query?.pages?.[0];
    const text = cleanArticle(String(page?.extract ?? "")).slice(0, intro ? 1800 : wholeCharacters);
    return text ? { title: page.title, text, url: page.fullurl, publisher: "Wikipedia" } : null;
  };
  const pages = await Promise.all(titles.map((title, i) => read(title, i > 0).catch(() => null)));
  return pages.filter((p): p is Item => p !== null);
}

/** Drops the reference sections and keeps the headings. */
export function cleanArticle(text: string): string {
  const cut = text.search(/\n==\s*(See also|References|Notes|Citations|Further reading|External links|Bibliography|Sources)\s*==/i);
  return (cut > 0 ? text.slice(0, cut) : text).replace(/\n{2,}/g, "\n").trim();
}

export interface EventItem extends Item {
  category: string;
  /** The story the item belongs to, such as "Russo-Ukrainian war". */
  story: string;
}

const plain = (wikitext: string) =>
  wikitext
    .replace(/<!--[\s\S]*?-->/g, "")
    .replace(/<ref[\s\S]*?(<\/ref>|\/>)/g, "")
    .replace(/\{\{[^{}]*\}\}/g, "")
    .replace(/\[\[(?:[^\]|]*\|)?([^\]]*)\]\]/g, "$1")
    .replace(/'{2,}/g, "")
    .replace(/\s+/g, " ")
    .trim();

/** Wikipedia's current events page: one or two written sentences per event, each with its outlet. */
export function parseEvents(wikitext: string, date: string): EventItem[] {
  const items: EventItem[] = [];
  let category = "";
  let trail: string[] = [];
  for (const line of wikitext.split("\n")) {
    const heading = line.match(/^'''(.+?)'''/) ?? line.match(/^;\s*(.+)/);
    if (heading) {
      category = plain(heading[1]!);
      trail = [];
      continue;
    }
    const bullet = line.match(/^(\*+)\s*(.*)$/);
    if (!bullet) continue;
    const depth = bullet[1]!.length;
    const links = [...bullet[2]!.matchAll(/\[(https?:\/\/[^\s\]]+)\s*([^\]]*)\]/g)];
    const text = plain(bullet[2]!.replace(/\[(https?:\/\/[^\s\]]+)\s*([^\]]*)\]/g, ""));
    if (!text) continue;
    if (!links.length) {
      trail = [...trail.slice(0, depth - 1), text];
      continue;
    }
    const outlets = links.map((l) => plain(l[2]!).replace(/^\(|\)$/g, "")).filter(Boolean);
    const story = trail.slice(0, depth - 1).join(", ");
    items.push({ category, story, title: story || text.slice(0, 90), text, url: links[0]![1]!, publisher: outlets.join(", ") || new URL(links[0]![1]!).host, date });
  }
  return items;
}

const dayPage = (date: Date) =>
  `Portal:Current_events/${date.getUTCFullYear()}_${date.toLocaleString("en-US", { month: "long", timeZone: "UTC" })}_${date.getUTCDate()}`;

/** Today and the days before it, newest first. */
export async function events(days: number, now = new Date()): Promise<EventItem[]> {
  const dates = Array.from({ length: days }, (_, i) => new Date(now.getTime() - i * 86_400_000));
  const pages = await Promise.all(dates.map(async (date) => {
    try {
      const data = await fetchJSON(wiki({ action: "parse", prop: "wikitext", page: dayPage(date) }));
      return parseEvents(String(data?.parse?.wikitext ?? ""), date.toISOString().slice(0, 10));
    } catch {
      return [];
    }
  }));
  return pages.flat();
}

// MARK: Research and health

const PEOPLE: [RegExp, string][] = [
  [/child|pediatr|paediatr|infan|kid/i, "(child* OR infant* OR pediatric* OR paediatric*)"],
  [/neonat|newborn/i, "(neonat* OR newborn*)"],
  [/pregnan|obstet/i, "(pregnan* OR obstet* OR maternal)"],
  [/elder|older|geriatr/i, "(elderly OR older OR geriatric*)"],
  [/adult/i, "adult*"],
];

const PAPER_MS = 3_500;

type Paper = Item & { open?: string };

/** Guidelines and reviews on a subject ("acute gastroenteritis") for some people ("children"). One open paper is read whole. */
export async function research(core: string, scope: string, isPatient = false): Promise<Item[]> {
  const words = core.split(/[^\p{L}\p{N}-]+/u).filter((w) => w.length > 2 && !/^(the|and|for|with|from|into)$/i.test(w)).slice(0, 5);
  if (!words.length) return [];
  const year = new Date().getUTCFullYear();
  const people = PEOPLE.find(([test]) => test.test(scope))?.[1];
  const about = [...words.map((w) => `TITLE:${w}`), ...(people ? [`TITLE:${people}`] : [])].join(" AND ");
  const search = async (kinds: string, from: number, size: number, extra = ""): Promise<Paper[]> => {
    const data = await fetchJSON(`https://www.ebi.ac.uk/europepmc/webservices/rest/search?${new URLSearchParams({
      query: `${about} AND (${kinds}) AND HAS_ABSTRACT:y AND LANG:eng AND PUB_YEAR:[${from} TO ${year}]${extra} sort_cited:y`,
      format: "json", resultType: "core", pageSize: String(size),
    })}`);
    return (data?.resultList?.result ?? []).map((r: any): Paper => ({
      ...(r.isOpenAccess === "Y" && r.pmcid ? { open: String(r.pmcid) } : {}),
      title: decode(String(r.title ?? "")),
      text: decode(String(r.abstractText ?? "")).slice(0, 2400),
      url: r.doi ? `https://doi.org/${r.doi}` : `https://europepmc.org/article/${r.source}/${r.id}`,
      publisher: [r.journalInfo?.journal?.isoabbreviation ?? r.journalInfo?.journal?.title ?? "Europe PMC", r.pubYear].filter(Boolean).join(" "),
      date: r.firstPublicationDate,
    }));
  };
  const GUIDE = 'PUB_TYPE:"Practice Guideline" OR PUB_TYPE:"Guideline" OR TITLE:guideline* OR TITLE:recommendations';
  const REVIEW = 'PUB_TYPE:"Review" OR PUB_TYPE:"Systematic Review"';
  const [guidelines, open, reviews] = await Promise.all([
    search(GUIDE, year - 14, 3).catch(() => []),
    search(`${GUIDE} OR ((${REVIEW}) AND TITLE:(management OR treatment OR update OR overview))`, year - 14, 3, " AND OPEN_ACCESS:y").catch(() => []),
    search(REVIEW, year - 8, 2).catch(() => []),
  ]);
  const found = [...guidelines, ...open, ...reviews].filter((x) => x.text.length > 200);
  const unique = found.filter((x, i) => found.findIndex((y) => y.url === x.url) === i).slice(0, 7);
  // The figures an exam asks for (doses, thresholds) are in the body, not the abstract.
  // Most whole papers come in half a second and some never do, so the first two to arrive are used.
  const bodies: { paper: Paper; body: string }[] = [];
  await new Promise<void>((resolve) => {
    const open = unique.filter((x) => x.open).slice(0, 4);
    let waiting = open.length;
    if (!waiting) resolve();
    for (const paper of open) {
      fetchText(`https://www.ebi.ac.uk/europepmc/webservices/rest/${paper.open}/fullTextXML`, isPatient ? 20_000 : PAPER_MS).then((x) => {
        const body = paperText(x);
        if (body.length > 2000) bodies.push({ paper, body });
      }).catch(() => undefined).finally(() => { if (--waiting === 0 || bodies.length >= 2) resolve(); });
    }
  });
  for (const { paper, body } of bodies.slice(0, 2)) paper.text = body;
  return unique.map(({ open: _, ...item }) => item);
}

/** The parts of a paper that hold recommendations and figures, tables included, within a budget. */
export function paperText(xml: string, budget = 16_000): string {
  const body = xml.match(/<body[\s>][\s\S]*<\/body>/)?.[0] ?? "";
  const sections = body.split(/(?=<sec[\s>])/).map((part) => {
    const title = decode(part.match(/<title[^>]*>([\s\S]*?)<\/title>/)?.[1] ?? "");
    const text = decode(part.replace(/<title[^>]*>[\s\S]*?<\/title>/, " ").replace(/<xref[\s\S]*?<\/xref>/g, "").replace(/<\/(td|th)>/g, "; "));
    return { title, text };
  }).filter((x) => x.text.length > 80);
  const wanted = /treat|manag|therap|recommend|assess|sever|diagnos|criteria|dose|dosing|definition|prevent|complicat|table|clinical/i;
  const skip = /method|search strategy|funding|conflict|acknowledg|author|limitations|supplement/i;
  const ordered = [...sections.filter((x) => wanted.test(x.title) && !skip.test(x.title)), ...sections.filter((x) => !wanted.test(x.title) && !skip.test(x.title))];
  let out = "";
  for (const x of ordered) {
    if (out.length >= budget) break;
    out += `${x.title}: ${x.text.slice(0, 3500)}\n`;
  }
  return out.slice(0, budget);
}

// MARK: Feeds

export function parseFeed(xml: string, publisher: string, since: number): Item[] {
  const blocks = xml.match(/<(item|entry)[\s>][\s\S]*?<\/\1>/g) ?? [];
  const field = (block: string, tag: string) => decode(block.match(new RegExp(`<${tag}(?:\\s[^>]*)?>([\\s\\S]*?)</${tag}>`))?.[1] ?? "");
  return blocks.map((block) => {
    const time = Date.parse(field(block, "pubDate") || field(block, "published") || field(block, "updated"));
    return {
      title: field(block, "title"),
      text: (field(block, "description") || field(block, "summary")).slice(0, 700),
      url: field(block, "link") || decode(block.match(/<link[^>]*href="([^"]+)"/)?.[1] ?? ""),
      publisher,
      date: Number.isFinite(time) ? new Date(time).toISOString().slice(0, 10) : undefined,
      time,
    };
  }).filter((i) => i.title && i.url.startsWith("http") && i.time >= since).map(({ time: _, ...item }) => item);
}

const feed = async (publisher: string, url: string, hours: number) =>
  parseFeed(await fetchText(url), publisher, Date.now() - hours * 3_600_000);

/** Public-domain and open-licence health and science news. */
export const healthAndScience = (hours: number) => settle([
  feed("NIH", "https://www.nih.gov/news-releases/feed.xml", hours),
  feed("NASA", "https://www.nasa.gov/feed/", hours),
  feed("CDC", "https://tools.cdc.gov/api/v2/resources/media/316422.rss", hours),
  feed("UK Health Security Agency", "https://www.gov.uk/government/organisations/uk-health-security-agency.atom", hours),
  feed("MHRA", "https://www.gov.uk/government/organisations/medicines-and-healthcare-products-regulatory-agency.atom", hours),
]);

/** What people in technology read in the last day: headlines and the outlet, nothing more. */
export async function techHeadlines(hours: number): Promise<Item[]> {
  const since = Math.floor(Date.now() / 1000) - hours * 3600;
  const data = await fetchJSON(`https://hn.algolia.com/api/v1/search?${new URLSearchParams({
    tags: "story", numericFilters: `created_at_i>${since},points>80`, hitsPerPage: "40",
  })}`);
  return (data?.hits ?? [])
    .filter((h: any) => h.url && !/^(show|ask|tell) hn/i.test(h.title))
    .map((h: any): Item => ({
      title: String(h.title), text: String(h.title), url: String(h.url),
      publisher: new URL(h.url).host.replace(/^www\./, ""), date: String(h.created_at).slice(0, 10),
    }));
}

/** Strong earthquakes from the US Geological Survey (public domain). */
export async function earthquakes(): Promise<Item[]> {
  const data = await fetchJSON("https://earthquake.usgs.gov/earthquakes/feed/v1.0/summary/4.5_day.geojson");
  return (data?.features ?? [])
    .filter((f: any) => f?.properties?.mag >= 5.5)
    .sort((a: any, b: any) => b.properties.mag - a.properties.mag)
    .slice(0, 4)
    .map((f: any): Item => ({
      title: String(f.properties.title),
      text: `An earthquake of magnitude ${f.properties.mag} struck ${f.properties.place}.${f.properties.tsunami ? " A tsunami bulletin was issued." : ""}`,
      url: String(f.properties.url), publisher: "USGS", date: new Date(f.properties.time).toISOString().slice(0, 10),
    }));
}
