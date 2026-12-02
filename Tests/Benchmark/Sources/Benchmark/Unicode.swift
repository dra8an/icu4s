// The Unicode components: bidi, properties (with the 13 stored as range lists, decision 173, and General_Category as the
// trie for reference), character names, IDNA, spoof, StringPrep, transliteration, converters, the converter selector and
// charset detection (Verification/benchmarks/benchmark-plan.md). Outputs as ICU4C/bench.cpp writes them: a property
// value as its number, the names of a selection sorted and joined by commas.

import Core
import Bidi
import UnicodeProperties
import UnicodeNames
import IDNA
import Spoof
import SpoofBidi
import StringPrep
import Transliteration
import AllConverters
import CharsetDetection

/// All the code points of all the corpora, in order, as many as there are (repeats too).
func allScalars(_ folder: String) -> [Unicode.Scalar] {
    corpusLocales.flatMap { corpus(folder, $0).flatMap { Array($0.unicodeScalars) } }
}

func bidiRows(_ folder: String) {
    let resolver = BidiResolver()
    for locale in ["ar", "he"] {
        // Right-to-left text with Latin and digits in it, as a line of a mixed text has them.
        let lines = corpus(folder, locale).map { "Item \($0) (code 2025) end" }
        measure("bidi.reorder.\(locale)", items: lines.count) {
            var hash = OutputHash()
            for line in lines { hash.add(resolver.resolve(line, direction: .leftToRight).reordered(line.startIndex..<line.endIndex)) }
            return hash.value
        }
    }
}

func propertyRows(_ folder: String) {
    let scalars = allScalars(folder)
    func row<Value: RawRepresentable>(_ name: String, _ map: PropertyMap<Value>) where Value.RawValue == Int32 {
        measure("property.\(name)", items: scalars.count) {
            var hash = OutputHash()
            for scalar in scalars { hash.add(Int(map.value(scalar).rawValue)) }
            return hash.value
        }
    }
    row("gc.trie", EnumeratedProperty.generalCategory)
    row("sc.ranges", EnumeratedProperty.script)
    row("blk.ranges", EnumeratedProperty.block)
    row("bc.ranges", EnumeratedProperty.bidiClass)
    row("ccc.ranges", EnumeratedProperty.canonicalCombiningClass)
    row("lccc.ranges", EnumeratedProperty.leadCanonicalCombiningClass)
    row("ea.ranges", EnumeratedProperty.eastAsianWidth)
    row("nt.ranges", EnumeratedProperty.numericType)
    row("vo.ranges", EnumeratedProperty.verticalOrientation)
    row("incb.ranges", EnumeratedProperty.indicConjunctBreak)
    row("nfcqc.ranges", EnumeratedProperty.nfcQuickCheck)
    row("nfdqc.ranges", EnumeratedProperty.nfdQuickCheck)
    row("nfkcqc.ranges", EnumeratedProperty.nfkcQuickCheck)
    row("nfkdqc.ranges", EnumeratedProperty.nfkdQuickCheck)
    let alphabetic = BinaryProperty.alphabetic
    measure("property.alpha.trie", items: scalars.count) {
        var hash = OutputHash()
        for scalar in scalars { hash.add(alphabetic.contains(scalar) ? "1" : "0") }
        return hash.value
    }
}

func nameRows(_ folder: String) {
    let names = CharacterNames()
    let scalars = Array(Set(allScalars(folder).map(\.value))).sorted().compactMap(Unicode.Scalar.init)
    let found = scalars.map { names.name(of: $0) ?? "" }
    measure("names.name", items: scalars.count) {
        var hash = OutputHash()
        for scalar in scalars { hash.add(names.name(of: scalar) ?? "") }
        return hash.value
    }
    measure("names.scalar", items: found.count) {
        var hash = OutputHash()
        for name in found { hash.add(names.scalar(named: name).map { Int($0.value) } ?? -1) }
        return hash.value
    }
}

/// A domain name of each line: the spaces as hyphens, then ".example".
func domains(_ folder: String, _ locale: String) -> [String] {
    corpus(folder, locale).map { $0.replacingOccurrences(of: " ", with: "-") + ".example" }
}

func idnaRows(_ folder: String) {
    let idna = DomainNameConverter()
    for locale in ["de", "ru", "ar", "ja"] {
        let names = domains(folder, locale)
        let ascii = names.map { idna.toASCII($0).text }
        measure("idna.toascii.\(locale)", items: names.count) {
            var hash = OutputHash()
            for name in names { hash.add(idna.toASCII(name).text) }
            return hash.value
        }
        measure("idna.tounicode.\(locale)", items: ascii.count) {
            var hash = OutputHash()
            for name in ascii { hash.add(idna.toUnicode(name).text) }
            return hash.value
        }
    }
}

func spoofRows(_ folder: String) {
    let spoof = SpoofChecker()
    for locale in ["en", "ru", "el"] {
        let lines = corpus(folder, locale)
        measure("spoof.skeleton.\(locale)", items: lines.count) {
            var hash = OutputHash()
            for line in lines { hash.add(spoof.skeleton(line)) }
            return hash.value
        }
    }
    // The bidi skeleton (SpoofBidi; uspoof_getBidiSkeletonUTF8) in a left-to-right paragraph.
    for locale in ["ar", "he"] {
        let lines = corpus(folder, locale)
        measure("spoof.bidiskeleton.\(locale)", items: lines.count) {
            var hash = OutputHash()
            for line in lines { hash.add(spoof.bidiSkeleton(line, direction: .leftToRight)) }
            return hash.value
        }
    }
}

func stringPrepRows(_ folder: String) {
    let nameprep = StringPrepProfile.nameprep
    for locale in ["de", "ru", "ja"] {
        let lines = corpus(folder, locale)
        measure("stringprep.nameprep.\(locale)", items: lines.count) {
            var hash = OutputHash()
            for line in lines { hash.add((try? nameprep.prepare(line)) ?? "error") }
            return hash.value
        }
    }
}

func transliterationRows(_ folder: String) {
    let toASCII = try! Transliterator([.anyLatin, .latinASCII])
    for locale in ["ru", "el", "hi", "ar"] {
        let lines = corpus(folder, locale)
        measure("translit.any-latin-ascii.\(locale)", items: lines.count) {
            var hash = OutputHash()
            for line in lines { hash.add(toASCII.transliterate(line)) }
            return hash.value
        }
    }
    measure("translit.create.any-latin-ascii", items: 1) {
        var hash = OutputHash()
        hash.add(try! Transliterator([.anyLatin, .latinASCII]).transliterate("Москва"))
        return hash.value
    }
}

/// The converters and the corpus each one is measured on.
let converterCases: [(name: String, locale: String)] = [("windows-1252", "de"), ("Shift_JIS", "ja"), ("EUC-KR", "ko"),
    ("GB18030", "zh"), ("Big5", "zh"), ("ISO-2022-JP", "ja"), ("UTF-16LE", "ru"), ("ISO-8859-1", "en")]

func converterRows(_ folder: String) {
    for (name, locale) in converterCases {
        let converter = Converter(named: name, names: ConverterNames.table, tables: ConverterTables.table)!
        let lines = corpus(folder, locale)
        let bytes = lines.map { (try? converter.encode($0)) ?? [] }
        measure("converter.encode.\(name)", items: lines.count) {
            var hash = OutputHash()
            for line in lines { hash.add((try? converter.encode(line)) ?? []) }
            return hash.value
        }
        measure("converter.decode.\(name)", items: bytes.count) {
            var hash = OutputHash()
            for line in bytes { hash.add((try? converter.decode(line)) ?? "error") }
            return hash.value
        }
    }
}

/// The converters among which the selector chooses.
let selectorNames = ["UTF-8", "ISO-8859-1", "windows-1252", "windows-1251", "KOI8-R", "Shift_JIS", "EUC-KR", "GB18030", "Big5",
                     "ISO-2022-JP", "ISO-8859-7", "windows-1256", "ISO-8859-8", "TIS-620"]

func selectorRows(_ folder: String) {
    let lines = corpusLocales.flatMap { corpus(folder, $0) }
    let selector = ConverterSelector(names: selectorNames, converterNames: ConverterNames.table, tables: ConverterTables.table)!
    measure("selector.select", items: lines.count) {
        var hash = OutputHash()
        for line in lines { hash.add(selector.select(line).sorted().joined(separator: ",")) }
        return hash.value
    }
    measure("selector.create", items: 1) {
        var hash = OutputHash()
        hash.add(ConverterSelector(names: selectorNames, converterNames: ConverterNames.table, tables: ConverterTables.table)!.select("abc").sorted().joined(separator: ","))
        return hash.value
    }
}

/// The charsets that the detection gets, and the corpus each one is made from.
let detectionCases: [(name: String, locale: String)] = [("windows-1252", "de"), ("windows-1251", "ru"), ("Shift_JIS", "ja"),
    ("EUC-KR", "ko"), ("GB18030", "zh"), ("windows-1256", "ar"), ("ISO-8859-8", "he"), ("ISO-8859-7", "el")]

func detectionRows(_ folder: String) {
    let detector = CharsetDetector()
    var samples: [[UInt8]] = []
    for (name, locale) in detectionCases {
        let converter = Converter(named: name, names: ConverterNames.table, tables: ConverterTables.table)!
        let lines = corpus(folder, locale)
        // Samples of 20 lines, as a short text file has them.
        for start in stride(from: 0, to: lines.count, by: 20) {
            samples.append((try? converter.encode(lines[start..<min(start + 20, lines.count)].joined(separator: "\n"))) ?? [])
        }
    }
    measure("detection.detect", items: samples.count) {
        var hash = OutputHash()
        for sample in samples { hash.add(detector.detect(sample)?.name ?? "none") }
        return hash.value
    }
}
