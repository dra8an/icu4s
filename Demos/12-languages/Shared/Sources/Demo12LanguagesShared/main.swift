// A language picker: display names: the app of ../Sources/Demo12Languages, against the shared library (Demos/build.py).
import Demo12LanguagesKit

let languages = CodeNames(languages: DisplayNameOptions(), locale: .de)
for code in ["en", "fr", "ja", "sw"] { print(code, languages.name(for: code) ?? "?") }
let locales = LocaleNamesFormatter(locale: .de)
for identifier in ["zh-Hant-TW", "en-GB", "pt-BR"] { print(identifier, locales.localeDisplayName(identifier) ?? "?") }
