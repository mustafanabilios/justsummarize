// Renders event.html into the two films of the App Store event, and a sheet of frames to look at.
// NODE_PATH=$(npm root -g) node tools/store-shots/event.js <out folder> [stills]
const { chromium } = require("playwright");
const { spawn } = require("child_process");
const fs = require("fs"), path = require("path");
const FPS = 30, SECONDS = 10;
(async () => {
  const [out, mode] = process.argv.slice(2);
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch();
  for (const [name, W, H] of [["card", 1920, 1080], ["details", 1080, 1920]]) {
    const page = await browser.newPage({ viewport: { width: W, height: H } });
    await page.goto(`file://${__dirname}/event.html`);
    const frame = async (t) => Buffer.from((await page.evaluate(([t, W, H]) => { window.draw(t, W, H); return document.querySelector("canvas").toDataURL("image/jpeg", 0.95); }, [t, W, H])).split(",")[1], "base64");
    if (mode === "stills") {
      for (const t of [0, 1.2, 1.8, 3.0, 4.6, 6.0, 8.2, 9.6]) fs.writeFileSync(path.join(out, `${name}-${t}.jpg`), await frame(t));
      continue;
    }
    // Silent sound is included: the store expects a sound track in some checks.
    const ff = spawn("ffmpeg", ["-y", "-loglevel", "error", "-f", "image2pipe", "-framerate", String(FPS), "-c:v", "mjpeg", "-i", "-",
      "-f", "lavfi", "-i", "anullsrc=channel_layout=stereo:sample_rate=44100", "-shortest",
      "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p", "-crf", "16", "-r", String(FPS), "-c:a", "aac", "-b:a", "128k",
      "-movflags", "+faststart", path.join(out, `${name}.mp4`)], { stdio: ["pipe", "inherit", "inherit"] });
    for (let i = 0; i < FPS * SECONDS; i++) if (!ff.stdin.write(await frame(i / FPS))) await new Promise((r) => ff.stdin.once("drain", r));
    ff.stdin.end();
    await new Promise((r) => ff.on("close", r));
    fs.writeFileSync(path.join(out, `${name}.jpg`), await frame(3.0));
    console.log(name);
  }
  await browser.close();
})();
