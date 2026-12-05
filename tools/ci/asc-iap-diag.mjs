// Read-only: everything about the credit packs that App Review looks at, then one submission try each.
import { api, all } from "./asc-lib.mjs";
const APP_ID = "6758664118";
for (const p of await all(`/v1/apps/${APP_ID}/inAppPurchasesV2`)) {
  if (!p.attributes.productId.includes(".credits")) continue;
  console.log(`== ${p.attributes.productId} ${p.attributes.state}`, JSON.stringify(p.attributes));
  for (const rel of ["inAppPurchaseLocalizations", "appStoreReviewScreenshot", "inAppPurchaseAvailability", "iapPriceSchedule", "content", "promotedPurchase", "images"]) {
    try { const r = await api("GET", `/v2/inAppPurchases/${p.id}/${rel}`); console.log(`  ${rel}:`, JSON.stringify(r.data)?.slice(0, 300)); }
    catch (e) { console.log(`  ${rel}: ${e.message.slice(0, 200)}`); }
  }
  try {
    await api("POST", "/v1/inAppPurchaseSubmissions", { data: { type: "inAppPurchaseSubmissions", relationships: { inAppPurchaseV2: { data: { type: "inAppPurchases", id: p.id } } } } });
    console.log("  SUBMITTED");
  } catch (e) { console.log(`  submit: ${e.message}`); }
}
