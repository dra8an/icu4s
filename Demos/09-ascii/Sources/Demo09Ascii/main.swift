// Transliteration to ASCII (Demos/build.py; decision 180).
import Transliteration

let toASCII = try! Transliterator([.anyLatin, .latinASCII])
for text in ["Ελληνικά", "Москва", "日本語", "Ærøskøbing"] { print(text, "→", toASCII.transliterate(text)) }
