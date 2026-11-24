// A contact list: collation and the alphabetic index (Demos/build.py; decision 180).
import Collation
import AlphabeticIndexes

let names = ["Zoe", "Ärger", "Bach", "Öztürk", "Abel", "Müller", "Mueller", "Ćosić"]
let collator = Collator(locale: .de)
print(names.sorted(by: collator.areInIncreasingOrder).joined(separator: ", "))
for section in AlphabeticIndex(locale: .de).sections(of: names, name: { $0 }) where !section.items.isEmpty {
    print(section.label, section.items.sorted(by: collator.areInIncreasingOrder))
}
