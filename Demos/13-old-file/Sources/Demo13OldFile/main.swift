// An old file: charset detection and converters (Demos/build.py; decision 180).
import Core
import CharsetDetection
import Converters

let bytes: [UInt8] = Array("Grüße aus Köln, schöne Äpfel und Bären. Ça va? Où est la gare?".unicodeScalars.map { UInt8(truncatingIfNeeded: $0.value) })
let match = CharsetDetector().detect(bytes)!
print(match.name, match.language?.code ?? "", match.confidence)
let converter = Converter(named: match.name, names: ConverterNames.table, tables: ConverterTables.table)!
print(try! converter.decode(bytes))
