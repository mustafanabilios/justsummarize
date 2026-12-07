// Read-only: does the App ID have Sign in with Apple, and how is it configured?
import { api } from "./asc-lib.mjs";
const ids = (await api("GET", "/v1/bundleIds?filter[identifier]=com.vibecode.gistaudio.ancrms&limit=10")).data;
for (const b of ids) {
  console.log("bundle", b.attributes.identifier, b.attributes.platform, b.id);
  try { for (const c of (await api("GET", `/v1/bundleIds/${b.id}/bundleIdCapabilities`)).data) console.log("  capability", c.attributes.capabilityType, JSON.stringify(c.attributes.settings ?? []).slice(0, 300)); }
  catch (e) { console.log("  capabilities:", e.message); }
  try { for (const p of (await api("GET", `/v1/bundleIds/${b.id}/profiles`)).data) console.log("  profile", p.attributes.name, p.attributes.profileType, p.attributes.profileState, p.attributes.expirationDate); }
  catch (e) { console.log("  profiles:", e.message); }
}
