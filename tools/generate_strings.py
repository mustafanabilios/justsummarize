#!/usr/bin/env python3
"""Builds the String Catalogs from tools/translations.txt. Run after editing translations."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
LANGS = ["ar", "es", "fr", "de", "pt-BR"]


def unit(value):
    return {"stringUnit": {"state": "translated", "value": value}}


def write(path, strings):
    path.parent.mkdir(parents=True, exist_ok=True)
    catalog = {"sourceLanguage": "en", "strings": strings, "version": "1.0"}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def localizable():
    strings = {}
    for number, line in enumerate((ROOT / "tools/translations.txt").read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip():
            continue
        parts = line.split("|")
        if len(parts) != 6:
            raise SystemExit(f"translations.txt line {number}: expected 6 columns, got {len(parts)}")
        key, *values = parts
        localizations = {lang: unit(value) for lang, value in zip(LANGS, values)}
        strings[key] = {"localizations": localizations}
    write(ROOT / "Shared/Resources/Localizable.xcstrings", strings)


PERMISSIONS = {
    "NSCameraUsageDescription": [
        "Scan printed pages so you can summarize them.",
        "لمسح الصفحات المطبوعة ثم تلخيصها.",
        "Para escanear páginas impresas y resumirlas.",
        "Pour numériser des pages imprimées et les résumer.",
        "Zum Scannen gedruckter Seiten, damit du sie zusammenfassen kannst.",
        "Para digitalizar páginas impressas e resumi-las.",
    ],
    "NSMicrophoneUsageDescription": [
        "Record lectures and voice notes so you can summarize them.",
        "لتسجيل المحاضرات والملاحظات الصوتية ثم تلخيصها.",
        "Para grabar clases y notas de voz y resumirlas.",
        "Pour enregistrer des cours et des notes vocales et les résumer.",
        "Zum Aufnehmen von Vorlesungen und Sprachnotizen zum Zusammenfassen.",
        "Para gravar aulas e notas de voz e resumi-las.",
    ],
    "NSSpeechRecognitionUsageDescription": [
        "Turn your recordings into text. Some languages, including Arabic, may be processed by Apple’s speech service.",
        "لتحويل تسجيلاتك إلى نص. قد تُعالَج بعض اللغات، ومنها العربية، عبر خدمة Apple للتعرّف على الكلام.",
        "Para convertir tus grabaciones en texto. Algunos idiomas pueden procesarse en el servicio de voz de Apple.",
        "Pour transcrire vos enregistrements. Certaines langues peuvent être traitées par le service vocal d’Apple.",
        "Wandelt Aufnahmen in Text um. Manche Sprachen verarbeitet Apples Spracherkennungsdienst.",
        "Para transformar gravações em texto. Alguns idiomas podem ser processados pelo serviço de fala da Apple.",
    ],
    "NSPhotoLibraryUsageDescription": [
        "Choose photos of pages to summarize.",
        "لاختيار صور الصفحات التي تريد تلخيصها.",
        "Para elegir fotos de páginas que resumir.",
        "Pour choisir des photos de pages à résumer.",
        "Zum Auswählen von Seitenfotos zum Zusammenfassen.",
        "Para escolher fotos de páginas para resumir.",
    ],
}


def info_plist():
    strings = {
        key: {"localizations": {lang: unit(value) for lang, value in zip(["en"] + LANGS, values)}}
        for key, values in PERMISSIONS.items()
    }
    write(ROOT / "App/Resources/InfoPlist.xcstrings", strings)


SHORTCUTS = {
    "Summarize with ${applicationName}": (
        ["لخّص باستخدام ${applicationName}", "لخّص مع ${applicationName}"], "Resumir con ${applicationName}",
        "Résumer avec ${applicationName}", "Mit ${applicationName} zusammenfassen", "Resumir com ${applicationName}"),
    "Summarize text with ${applicationName}": (
        ["لخّص نصًا باستخدام ${applicationName}"], "Resumir texto con ${applicationName}",
        "Résumer un texte avec ${applicationName}", "Text mit ${applicationName} zusammenfassen",
        "Resumir texto com ${applicationName}"),
    "Summarize a link with ${applicationName}": (
        ["لخّص رابطًا باستخدام ${applicationName}"], "Resumir un enlace con ${applicationName}",
        "Résumer un lien avec ${applicationName}", "Link mit ${applicationName} zusammenfassen",
        "Resumir um link com ${applicationName}"),
    "Open my last summary in ${applicationName}": (
        ["افتح آخر ملخص في ${applicationName}"], "Abre mi último resumen en ${applicationName}",
        "Ouvre mon dernier résumé dans ${applicationName}", "Öffne meine letzte Zusammenfassung in ${applicationName}",
        "Abra meu último resumo no ${applicationName}"),
}


def shortcuts():
    strings = {}
    for key, values in SHORTCUTS.items():
        arabic, *rest = values
        sets = {"en": [key], "ar": arabic, **{lang: [value] for lang, value in zip(LANGS[1:], rest)}}
        strings[key] = {"localizations": {
            lang: {"stringSet": {"state": "translated", "values": phrases}} for lang, phrases in sets.items()}}
    write(ROOT / "App/Resources/AppShortcuts.xcstrings", strings)


if __name__ == "__main__":
    localizable()
    info_plist()
    shortcuts()
    print("String Catalogs written.")
