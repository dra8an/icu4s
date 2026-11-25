// The text components: collation, normalization, segmentation, case mapping (the rows of
// Verification/benchmarks/benchmark-plan.md). Each row's outputs are defined so that ICU4C/bench.cpp can give the same
// bytes: a comparison as "-1", "0", "1"; a boundary as its offset in UTF-8 bytes.

import Core
import Collation
import Normalization
import Segmentation
import CaseMapping

func collationRows(_ folder: String) {
    for locale in ["en", "de", "ja", "zh"] {
        let lines = corpus(folder, locale)
        let collator = Collator(locale: locale)
        measure("collation.compare.\(locale)", items: lines.count - 1) {
            var hash = OutputHash()
            for i in 0..<(lines.count - 1) {
                switch collator.compare(lines[i], lines[i + 1]) {
                case .ascending: hash.add("-1")
                case .same: hash.add("0")
                case .descending: hash.add("1")
                }
            }
            return hash.value
        }
        measure("collation.sortkey.\(locale)", items: lines.count) {
            var hash = OutputHash()
            for line in lines { hash.add(collator.sortKey(line)) }
            return hash.value
        }
        measure("collation.create.\(locale)", items: 1) {
            var hash = OutputHash()
            hash.add(Collator(locale: locale).compare("a", "b") == .ascending ? "-1" : "x")
            return hash.value
        }
    }
}

func normalizationRows(_ folder: String) {
    let nfc = ComposingNormalizer.nfc(), nfkc = ComposingNormalizer.nfkc()
    let nfd = DecomposingNormalizer.nfd(), nfkd = DecomposingNormalizer.nfkd()
    for locale in ["en", "vi", "hi", "ko"] {
        let composed = corpus(folder, locale)
        let decomposed = composed.map { nfd.normalize($0) }
        for (form, normalizer) in [("nfc", nfc), ("nfkc", nfkc)] {
            measure("normalization.\(form).composed.\(locale)", items: composed.count) {
                var hash = OutputHash()
                for line in composed { hash.add(normalizer.normalize(line)) }
                return hash.value
            }
            measure("normalization.\(form).decomposed.\(locale)", items: decomposed.count) {
                var hash = OutputHash()
                for line in decomposed { hash.add(normalizer.normalize(line)) }
                return hash.value
            }
        }
        for (form, normalizer) in [("nfd", nfd), ("nfkd", nfkd)] {
            measure("normalization.\(form).composed.\(locale)", items: composed.count) {
                var hash = OutputHash()
                for line in composed { hash.add(normalizer.normalize(line)) }
                return hash.value
            }
        }
        measure("normalization.isnfc.composed.\(locale)", items: composed.count) {
            var hash = OutputHash()
            for line in composed { hash.add(nfc.isNormalized(line) ? "1" : "0") }
            return hash.value
        }
    }
}

/// The boundaries of a text as offsets in UTF-8 bytes, joined by spaces.
func offsets(_ text: String, _ boundaries: [String.Index]) -> String {
    boundaries.map { String(text.utf8.distance(from: text.startIndex, to: $0)) }.joined(separator: " ")
}

func segmentationRows(_ folder: String) {
    for locale in ["en", "ar", "hi", "th", "ja", "zh"] {
        let lines = corpus(folder, locale)
        let graphemes = GraphemeClusterSegmenter(), words = WordSegmenter(locale: locale)
        let sentences = SentenceSegmenter(locale: locale), breaks = LineSegmenter(locale: locale)
        measure("segmentation.grapheme.\(locale)", items: lines.count) {
            var hash = OutputHash()
            for line in lines { hash.add(offsets(line, graphemes.segment(line))) }
            return hash.value
        }
        measure("segmentation.word.\(locale)", items: lines.count) {
            var hash = OutputHash()
            for line in lines { hash.add(offsets(line, words.segment(line))) }
            return hash.value
        }
        measure("segmentation.line.\(locale)", items: lines.count) {
            var hash = OutputHash()
            for line in lines { hash.add(offsets(line, breaks.segment(line))) }
            return hash.value
        }
        measure("segmentation.sentence.\(locale)", items: lines.count) {
            var hash = OutputHash()
            for line in lines { hash.add(offsets(line, sentences.segment(line))) }
            return hash.value
        }
    }
}

func caseRows(_ folder: String) {
    let mapper = CaseMapper()
    for (locale, file) in [("en", "en"), ("de", "de"), ("el", "el"), ("ru", "ru"), ("tr", "en")] {
        let lines = corpus(folder, file)
        measure("case.upper.\(locale)", items: lines.count) {
            var hash = OutputHash()
            for line in lines { hash.add(mapper.uppercase(line, locale: locale)) }
            return hash.value
        }
        measure("case.lower.\(locale)", items: lines.count) {
            var hash = OutputHash()
            for line in lines { hash.add(mapper.lowercase(line, locale: locale)) }
            return hash.value
        }
    }
}
