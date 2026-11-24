// Messages with plurals and lists: the app of ../Sources/Demo05Messages, against the shared library (Demos/build.py).
import Demo05MessagesKit

let files = try! MessageFormat("{count, plural, one {# Datei} other {# Dateien}} in {folder}", locale: .de)
print(try! files.format(named: ["count": .int(1), "folder": .string("Bilder")]))
print(try! files.format(named: ["count": .int(12), "folder": .string("Dokumente")]))
print(ListPatternFormatter(locale: .de).format(["Anna", "Ben", "Clara"]))
print(ListPatternFormatter(.or, locale: .en).format(["tea", "coffee", "water"]))
