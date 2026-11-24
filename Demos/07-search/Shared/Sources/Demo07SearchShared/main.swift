// Search as you type: collation search and normalization: the app of ../Sources/Demo07Search, against the shared library (Demos/build.py).
import Demo07SearchKit

let text = ComposingNormalizer.nfc().normalize("Herr Mu\u{308}ller und Frau Müller-Lüdenscheidt")
let collator = Collator(locale: .de, options: Collator.Options(strength: .primary))
for query in ["muller", "MÜLLER", "ludensch"] {
    print(query, collator.ranges(of: query, in: text).map { String(text[$0]) })
}
