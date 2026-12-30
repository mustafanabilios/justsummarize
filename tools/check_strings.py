#!/usr/bin/env python3
"""Fails if a user-facing literal in the Swift sources has no entry in the String Catalog."""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
catalog = json.loads((ROOT / "Shared/Resources/Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]

# Contexts in which a literal is looked up in the catalog.
CALL = re.compile(
    r"(?:\b(?:Text|Label|Button|Toggle|Picker|Section|LabeledContent|Link|ShareLink|TextField|Tab|Stepper|"
    r"ContentUnavailableView|navigationTitle|accessibilityLabel|accessibilityHint|confirmationDialog|localized|"
    r"LocalizedStringKey|IntentDescription|SourceTile|PasteButton|Dial|TimeBar)\(\s*(?:title:\s*)?|"
    r"String\(localized:\s*|\bshortTitle:\s*|static let title: LocalizedStringResource = |"
    r"\bcaption:\s*|legend\([.\w]+,\s*|ExampleRow\(symbol: \"[^\"]*\", title:\s*|benefit\(\"[^\"]*\",\s*|row\(\"[^\"]*\",\s*|\baction\(|\bsection\(|face\([\w.]+, label:\s*|description: Text\()"
    r"\"((?:[^\"\\]|\\\([^()]*(?:\([^()]*(?:\([^()]*\))?[^()]*\))?[^()]*\)|\\.)*)\"")
TERNARY = re.compile(r"(?:Text|Button|action|accessibilityLabel|accessibilityHint)\([^\"]*\?\s*\"([^\"\\]+)\"\s*:\s*\"([^\"\\]+)\"")
KEYED = re.compile(r"(?:case [\w.(), ]+:|case \.\w+\([^)]*\):)\s*\"([A-Z][^\"\\]*)\"")
INT_HINTS = ("count", "Count", "known", "remaining", "limit", "stepNumber", "stepTotal", "balance", "credits", "left", "weeks",
             "owned", "questionsPerCredit", "minutes(")


def key_for(literal):
    def specifier(match):
        return "%lld" if any(hint in match.group(0) for hint in INT_HINTS) else "%@"
    return re.sub(r"\\\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\)", specifier, literal)


used = {}
files = [*ROOT.glob("App/**/*.swift"), *ROOT.glob("ShareExtension/*.swift"), *ROOT.glob("Packages/Core/Sources/**/*.swift")]
for path in files:
    if path.name in {"SampleContent.swift", "BriefSamples.swift", "DemoData.swift", "MockEngine.swift", "Prompts.swift"}:
        continue
    source = path.read_text(encoding="utf-8")
    found = [m.group(1) for m in CALL.finditer(source)]
    for m in TERNARY.finditer(source):
        found += m.groups()
    if path.name in {"L10n.swift", "AppError.swift", "Export.swift", "OnboardingView.swift",
                     "MorphDock.swift", "Briefs.swift", "BriefScreen.swift", "HistoryView.swift", "WelcomeGift.swift", "CondenseScene.swift"}:
        found += [m.group(1) for m in KEYED.finditer(source)]
    for literal in found:
        key = key_for(literal)
        # Pure interpolations, identifiers and symbol-like literals are not translatable.
        if not re.search(r"[A-Za-z]{2}", re.sub(r"%lld|%@", "", key)) or re.fullmatch(r"[a-z0-9_.]+", key):
            continue
        used.setdefault(key, path.name)

missing = {k: f for k, f in used.items() if k not in catalog}
for key, name in sorted(missing.items()):
    print(f"MISSING  {name}: {key}")
print(f"{len(used)} literals checked, {len(missing)} missing, {len(catalog)} catalog entries")
sys.exit(1 if missing else 0)
