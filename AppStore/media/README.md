# Store media

Uploaded by the **store-listing** workflow (`tools/ci/asc-listing.mjs`). Each locale uses its own
language folder or file when there is one, otherwise English.

| Path | What | Size |
|---|---|---|
| `screenshots/<lang>/1.png` … `6.png` | 6.9-inch iPhone screenshots, in order | 1320 × 2868 |
| `preview/<lang>.mp4` | App preview, 29.5 s, 30 fps, H.264, stereo AAC | 886 × 1920 |
| `header/<lang>.png` | Product page header (iOS 27 App Store) | 3840 × 1646, no alpha |
| `search/<lang>.png` | Search results image (iOS 27 App Store) | 3840 × 2560, no alpha |

`<lang>` is `en`, `ar`, `es`, `fr`, `de` or `pt-BR`. App screens come from the simulator
(`screenshots` workflow) with invented demo data. No prices, URLs or other platforms' logos
appear in the header or search images (Apple's rules for those placements).
