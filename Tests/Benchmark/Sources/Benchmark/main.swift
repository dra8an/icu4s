// The Swift side of the benchmarks (Tests/Benchmark/method.md): icu4s as an app gets it (release, data linked).
//     Benchmark <corpora folder> [row prefix ...]
// Each line: the row, the nanoseconds of one operation, the hash of the outputs.

import Foundation
import Collation

let arguments = CommandLine.arguments
// A check of one output by hand: Benchmark --sortkey <locale> <text>.
if arguments.count == 4, arguments[1] == "--sortkey" {
    print(Collator(locale: arguments[2]).sortKey(arguments[3]).map { String($0, radix: 16) }.joined(separator: " "))
    exit(0)
}
let folder = arguments.count > 1 ? arguments[1] : "Corpora"
filters = Array(arguments.dropFirst(2))
collationRows(folder)
branchCollationRows()
normalizationRows(folder)
segmentationRows(folder)
caseRows(folder)
numberRows()
spelloutRows()
dateRows()
zoneNameRows()
bidiRows(folder)
propertyRows(folder)
nameRows(folder)
idnaRows(folder)
spoofRows(folder)
stringPrepRows(folder)
transliterationRows(folder)
converterRows(folder)
selectorRows(folder)
detectionRows(folder)
unitRows()
listRows(folder)
displayNameRows()
alphabeticIndexRows(folder)
genderRows()
messageRows()
moreDateRows()
hebrewRows()
gregorianRows()
numberRangeRows()
unicodeSetRows(folder)
codeNameRows()
collationSearchRows(folder)
relativeDateStyleRows()
ruleNumberRows()
unitIdentifierRows()
