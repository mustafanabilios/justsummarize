// Read-only: does the App ID have Sign in with Apple, and how is it configured?
import { api, all } from "./asc-lib.mjs";
const ids = (await api("GET", "/v1/bundleIds?filter[identifier]=com.vibecode.gistaudio.ancrms&limit=5")).data;
for (const b of ids) {
  console.log("bundle", b.attributes.identifier, b.attributes.platform, b.id);
  for (const c of await all(`/v1/bundleIds/${b.id}/bundleIdCapabilities`)) console.log("  capability", c.attributes.capabilityType, JSON.stringify(c.attributes.settings ?? []).slice(0, 400));
  for (const p of await all(`/v1/bundleIds/${b.id}/profiles`)) console.log("  profile", p.attributes.name, p.attributes.profileType, p.attributes.profileState, p.attributes.expirationDate);
}
