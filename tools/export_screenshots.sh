#!/bin/sh
# Runs the screenshot tests and writes the PNGs to ./screenshots.
# Usage: tools/export_screenshots.sh ["iPhone 17 Pro Max"]
set -eu
cd "$(dirname "$0")/.."
device="${1:-iPhone 17 Pro Max}"
result="build/screenshots.xcresult"
rm -rf "$result" screenshots
mkdir -p build screenshots
xcodebuild test -project JustSummarize.xcodeproj -scheme JustSummarize \
  -destination "platform=iOS Simulator,name=$device" \
  -only-testing:JustSummarizeUITests/ScreenshotTests \
  -resultBundlePath "$result"
xcrun xcresulttool export attachments --path "$result" --output-path screenshots
python3 - <<'PY'
import json, pathlib
folder = pathlib.Path("screenshots")
for test in json.loads((folder / "manifest.json").read_text()):
    for item in test.get("attachments", []):
        source = folder / item["exportedFileName"]
        name = item.get("suggestedHumanReadableName", source.name).split("_0_")[0]
        if source.exists():
            source.rename(folder / (name.removesuffix(".png") + ".png"))
PY
echo "Screenshots are in ./screenshots"
