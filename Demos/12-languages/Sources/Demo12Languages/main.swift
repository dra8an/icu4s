// A language picker: display names (Demos/build.py; decision 180).
import Core
import DisplayNames
import LocaleNames

let languages = LanguageNames.table.names(in: .de)
for code in ["en", "fr", "ja", "sw"] { print(code, languages.name(for: code) ?? "?") }
let locales = LocaleDisplayNames.tables.names(in: .de)
for identifier in ["zh-Hant-TW", "en-GB", "pt-BR"] { print(identifier, locales.localeDisplayName(identifier) ?? "?") }
