// Messages with plurals and lists (Demos/build.py; decision 180).
import MessageFormats
import Lists

let files = try! MessageFormat("{count, plural, one {# Datei} other {# Dateien}} in {folder}", locale: .de)
print(try! files.format(named: ["count": .int(1), "folder": .string("Bilder")]))
print(try! files.format(named: ["count": .int(12), "folder": .string("Dokumente")]))
print(ListPatternFormatter(locale: .de).format(["Anna", "Ben", "Clara"]))
print(ListPatternFormatter(.or, locale: .en).format(["tea", "coffee", "water"]))
