// Withdraws the app's open review submission so the version can be edited again.
import { api, all } from "./asc-lib.mjs";
const APP_ID = "6758664118";
if (process.env.CONFIRM !== "cancel") throw new Error('Set confirm to "cancel"');
const subs = await all(`/v1/reviewSubmissions?filter[app]=${APP_ID}&filter[platform]=IOS`);
for (const s of subs) console.log(`submission ${s.id}: ${s.attributes.state}`);
for (const s of subs.filter((s) => ["WAITING_FOR_REVIEW", "READY_FOR_REVIEW", "IN_REVIEW", "UNRESOLVED_ISSUES"].includes(s.attributes.state))) {
  await api("PATCH", `/v1/reviewSubmissions/${s.id}`, { data: { type: "reviewSubmissions", id: s.id, attributes: { canceled: true } } });
  console.log(`canceled ${s.id}`);
}
for (let i = 0; i < 12; i++) {
  const v = (await all(`/v1/apps/${APP_ID}/appStoreVersions?filter[versionString]=3.0&filter[platform]=IOS`))[0];
  console.log(`Version 3.0: ${v.attributes.appStoreState}`);
  if (!["WAITING_FOR_REVIEW", "IN_REVIEW"].includes(v.attributes.appStoreState)) break;
  await new Promise((r) => setTimeout(r, 10000));
}
