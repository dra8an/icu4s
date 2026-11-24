// Search as you type: collation search and normalization (Demos/build.py; decision 180).
import Collation
import CollationSearch
import Normalization

let text = ComposingNormalizer.nfc().normalize("Herr Mu\u{308}ller und Frau Müller-Lüdenscheidt")
let collator = Collator(locale: .de, options: Collator.Options(strength: .primary))
for query in ["muller", "MÜLLER", "ludensch"] {
    print(query, collator.ranges(of: query, in: text).map { String(text[$0]) })
}
