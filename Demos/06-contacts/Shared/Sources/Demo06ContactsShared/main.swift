// A contact list: collation and the alphabetic index: the app of ../Sources/Demo06Contacts, against the shared library (Demos/build.py).
import Demo06ContactsKit

let names = ["Zoe", "Ärger", "Bach", "Öztürk", "Abel", "Müller", "Mueller", "Ćosić"]
let collator = Collator(locale: .de)
print(names.sorted(by: collator.areInIncreasingOrder).joined(separator: ", "))
for section in AlphabeticIndex(locale: .de).sections(of: names, name: { $0 }) where !section.items.isEmpty {
    print(section.label, section.items.sorted(by: collator.areInIncreasingOrder))
}
