// Transliteration to ASCII: the app of ../Sources/Demo09Ascii, against the shared library (Demos/build.py).
import Demo09AsciiKit

let toASCII = try! Transliterator([.anyLatin, .latinASCII])
for text in ["Ελληνικά", "Москва", "日本語", "Ærøskøbing"] { print(text, "→", toASCII.transliterate(text)) }
