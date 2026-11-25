// A language picker: display names (Demos/build.py; decision 180).
import Core
import DisplayNames
import LocaleNames

let languages = CodeNames(languages: DisplayNameOptions(), locale: .de)
for code in ["en", "fr", "ja", "sw"] { print(code, languages.name(for: code) ?? "?") }
let locales = LocaleNamesFormatter(locale: .de)
for identifier in ["zh-Hant-TW", "en-GB", "pt-BR"] { print(identifier, locales.localeDisplayName(identifier) ?? "?") }
