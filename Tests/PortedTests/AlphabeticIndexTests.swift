// Tests of the module AlphabeticIndexes (decision 136), after ICU4C's alphaindextst.cpp (TestBasics, TestFirstScriptCharacters,
// TestPinyinFirst in part). The labels of every locale and the buckets of names in many scripts are compared with ICU4C's
// AlphabeticIndex by Scripts/verify-icu4c.sh alphaindex.

import Testing
import Core
import AlphabeticIndexes
import TestSupport

@Suite struct AlphabeticIndexTest {
    @Test func TestBasics() {
        let index = full.alphabeticIndexData.index(inLocaleIdentifier: "en")
        #expect(index.labels == ["…"] + (0x41...0x5A).map { String(Unicode.Scalar($0)!) } + ["…"])
        #expect(index.labelTypes.first == .underflow && index.labelTypes.last == .overflow)
        #expect(index.label(of: "Adam") == "A" && index.label(of: "zoe") == "Z" && index.label(of: "Ábel") == "A")
        #expect(index.labelTypes[index.bucketIndex(of: "Иван")] == .overflow)
        #expect(index.labelTypes[index.bucketIndex(of: "1234")] == .underflow)
    }

    @Test func swedish() {
        let index = full.alphabeticIndexData.index(inLocaleIdentifier: "sv")
        #expect(index.labels.suffix(4) == ["Å", "Ä", "Ö", "…"])
        #expect(index.label(of: "Ångström") == "Å" && index.label(of: "Ödön") == "Ö")
    }

    @Test func TestPinyinFirst() {
        let index = full.alphabeticIndexData.index(inLocaleIdentifier: "zh")
        #expect(index.labels.contains("A") && index.labels.contains("Z"))
        #expect(index.label(of: "张伟") == "Z" && index.label(of: "王芳") == "W")
    }

    @Test func strokeCounts() {
        let index = full.alphabeticIndexData.index(inLocaleIdentifier: "zh-Hant")
        #expect(index.labels.contains("1劃") && index.label(of: "一") == "1劃")
    }

    /// The labels of English added (decision 155; ICU4C's addLabels(Locale::getEnglish())): in Russian, Latin names go to
    /// the overflow bucket "…" alone, and to A to Z with English labels. The values are ICU4C's (Scripts/verify-icu4c.sh
    /// alphaindex compares every locale).
    @Test func englishLabels() {
        let russian = full.alphabeticIndexData.index(inLocaleIdentifier: "ru")
        let both = full.alphabeticIndexEnglishData.index(inLocaleIdentifier: "ru")
        #expect(russian.labels.count == 32 && both.labels.count == 58)
        #expect(russian.bucketIndex(of: "Adam") == 31 && russian.labelTypes[31] == .overflow)
        #expect(both.bucketIndex(of: "Adam") == 31 && both.label(of: "Adam") == "A" && both.label(of: "Zoe") == "Z")
        #expect(both.label(of: "Борис") == "Б")
        // Japanese: the Latin labels first, then an inflow bucket, then the kana.
        let japanese = full.alphabeticIndexEnglishData.index(inLocaleIdentifier: "ja")
        #expect(japanese.labels.prefix(3) == ["…", "A", "B"] && japanese.labelTypes[27] == .inflow && japanese.labels[28] == "あ")
        #expect(japanese.label(of: "Adam") == "A" && japanese.label(of: "さくら") == "さ")
    }

    /// The sections of a list (decision 155): ICU4C's buckets with their records, sorted by the collator of the locale.
    @Test func sections() {
        let names = ["Adam", "adam", "Ábel", "Ærø", "Østergaard", "Ångström", "Ödön", "Zoe"]
        let german = full.alphabeticIndexData.index(inLocaleIdentifier: "de")
        let sections = german.sections(of: names.enumerated(), name: \.element)
        #expect(sections.map(\.label) == german.labels)   // every label, also the empty sections
        // As ICU4C's de buckets of these names (Verification: "de section 1 A 3,2,1,4,6").
        #expect(sections[1].label == "A" && sections[1].items.map(\.offset) == [2, 1, 0, 3, 5])
        #expect(sections[2].label == "B" && sections[2].items.isEmpty)
        #expect(sections[26].label == "Z" && sections[26].items.map(\.element) == ["Zoe"])
        // Items with equal names keep their order.
        let twice = german.sections(of: [("Adam", 1), ("Adam", 2), ("Adam", 3)], name: \.0)
        #expect(twice[1].items.map(\.1) == [1, 2, 3])
    }
}
