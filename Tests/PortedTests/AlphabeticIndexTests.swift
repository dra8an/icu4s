// Tests of the module AlphabeticIndexes (decision 136), after ICU4C's alphaindextst.cpp (TestBasics, TestFirstScriptCharacters,
// TestPinyinFirst in part). The labels of every locale and the buckets of names in many scripts are compared with ICU4C's
// AlphabeticIndex by Scripts/verify-icu4c.sh alphaindex.

import Foundation
import Testing
import Core
import AlphabeticIndexes
import UnicodeProperties
import DataKit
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

// The names of HackPinyinTest and the label lists of TestIndexCharactersList, from ICU4C's alphaindextst.cpp.
private let pinyinNames = ["\u{101}", "\u{5416}", "\u{58BA}", "b", "\u{516B}", "\u{62D4}", "\u{8500}", "c", "\u{5693}", "\u{7938}", "\u{9E7E}", "d", "\u{5491}", "\u{8FCF}", "\u{964A}", "\u{113}", "\u{59B8}", "\u{92E8}", "\u{834B}", "f", "\u{53D1}", "\u{9197}", "\u{99A5}", "g", "\u{7324}", "\u{91D3}", "\u{8142}", "h", "\u{598E}", "\u{927F}", "\u{593B}", "j", "\u{4E0C}", "\u{6785}", "\u{9D58}", "k", "\u{5494}", "\u{958B}", "\u{7A52}", "l", "\u{5783}", "\u{62C9}", "\u{9BA5}", "m", "\u{5638}", "\u{9EBB}", "\u{65C0}", "n", "\u{62FF}", "\u{80AD}", "\u{685B}", "\u{14D}", "\u{5662}", "\u{6BEE}", "\u{8BB4}", "p", "\u{5991}", "\u{8019}", "\u{8C31}", "q", "\u{4E03}", "\u{6053}", "\u{7F56}", "r", "\u{5465}", "\u{72AA}", "\u{6E03}", "s", "\u{4EE8}", "\u{9491}", "\u{93C1}", "t", "\u{4ED6}", "\u{9248}", "\u{67DD}", "w", "\u{5C72}", "\u{5558}", "\u{5A7A}", "x", "\u{5915}", "\u{5438}", "\u{6BBE}", "y", "\u{4E2B}", "\u{82BD}", "\u{8574}", "z", "\u{5E00}", "\u{707D}", "\u{5C0A}"]
private let indexCharactersLists: [(String, String)] = [
    ("ar", "\u{627}:\u{628}:\u{62A}:\u{62B}:\u{62C}:\u{62D}:\u{62E}:\u{62F}:\u{630}:\u{631}:\u{632}:\u{633}:\u{634}:\u{635}:\u{636}:\u{637}:\u{638}:\u{639}:\u{63A}:\u{641}:\u{642}:\u{643}:\u{644}:\u{645}:\u{646}:\u{647}:\u{648}:\u{64A}"),
    ("bg", "\u{410}:\u{411}:\u{412}:\u{413}:\u{414}:\u{415}:\u{416}:\u{417}:\u{418}:\u{419}:\u{41A}:\u{41B}:\u{41C}:\u{41D}:\u{41E}:\u{41F}:\u{420}:\u{421}:\u{422}:\u{423}:\u{424}:\u{425}:\u{426}:\u{427}:\u{428}:\u{429}:\u{42E}:\u{42F}"),
    ("ca", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:O:P:Q:R:S:T:U:V:W:X:Y:Z"),
    ("cs", "A:B:C:\u{10C}:D:E:F:G:H:CH:I:J:K:L:M:N:O:P:Q:R:\u{158}:S:\u{160}:T:U:V:W:X:Y:Z:\u{17D}"),
    ("da", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:O:P:Q:R:S:T:U:V:W:X:Y:Z:\u{C6}:\u{D8}:\u{C5}"),
    ("de", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:O:P:Q:R:S:T:U:V:W:X:Y:Z"),
    ("el", "\u{391}:\u{392}:\u{393}:\u{394}:\u{395}:\u{396}:\u{397}:\u{398}:\u{399}:\u{39A}:\u{39B}:\u{39C}:\u{39D}:\u{39E}:\u{39F}:\u{3A0}:\u{3A1}:\u{3A3}:\u{3A4}:\u{3A5}:\u{3A6}:\u{3A7}:\u{3A8}:\u{3A9}"),
    ("en", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:O:P:Q:R:S:T:U:V:W:X:Y:Z"),
    ("es", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:\u{D1}:O:P:Q:R:S:T:U:V:W:X:Y:Z"),
    ("et", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:O:P:Q:R:S:\u{160}:Z:\u{17D}:T:U:V:W:\u{D5}:\u{C4}:\u{D6}:\u{DC}:X:Y"),
    ("eu", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:O:P:Q:R:S:T:U:V:W:X:Y:Z"),
    ("fi", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:O:P:Q:R:S:T:U:V:W:X:Y:Z:\u{C5}:\u{C4}:\u{D6}"),
    ("fil", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:\u{D1}:Ng:O:P:Q:R:S:T:U:V:W:X:Y:Z"),
    ("fr", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:O:P:Q:R:S:T:U:V:W:X:Y:Z"),
    ("he", "\u{5D0}:\u{5D1}:\u{5D2}:\u{5D3}:\u{5D4}:\u{5D5}:\u{5D6}:\u{5D7}:\u{5D8}:\u{5D9}:\u{5DB}:\u{5DC}:\u{5DE}:\u{5E0}:\u{5E1}:\u{5E2}:\u{5E4}:\u{5E6}:\u{5E7}:\u{5E8}:\u{5E9}:\u{5EA}"),
    ("is", "A:\u{C1}:B:C:D:\u{D0}:E:\u{C9}:F:G:H:I:\u{CD}:J:K:L:M:N:O:\u{D3}:P:Q:R:S:T:U:\u{DA}:V:W:X:Y:\u{DD}:Z:\u{DE}:\u{C6}:\u{D6}"),
    ("it", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:O:P:Q:R:S:T:U:V:W:X:Y:Z"),
    ("ja", "\u{3042}:\u{304B}:\u{3055}:\u{305F}:\u{306A}:\u{306F}:\u{307E}:\u{3084}:\u{3089}:\u{308F}"),
    ("ko", "\u{3131}:\u{3134}:\u{3137}:\u{3139}:\u{3141}:\u{3142}:\u{3145}:\u{3147}:\u{3148}:\u{314A}:\u{314B}:\u{314C}:\u{314D}:\u{314E}"),
    ("lt", "A:B:C:\u{10C}:D:E:F:G:H:I:J:K:L:M:N:O:P:R:S:\u{160}:T:U:V:Z:\u{17D}"),
    ("lv", "A:\u{100}:B:C:\u{10C}:D:E:\u{112}:F:G:\u{122}:H:I:Y:\u{12A}:J:K:\u{136}:L:\u{13B}:M:N:\u{145}:O:P:Q:R:S:\u{160}:T:U:\u{16A}:V:W:X:Z:\u{17D}"),
    ("nb", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:O:P:Q:R:S:T:U:V:W:X:Y:Z:\u{C6}:\u{D8}:\u{C5}"),
    ("nl", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:O:P:Q:R:S:T:U:V:W:X:Y:Z"),
    ("pl", "A:B:C:\u{106}:D:E:F:G:H:I:J:K:L:\u{141}:M:N:O:\u{D3}:P:Q:R:S:\u{15A}:T:U:V:W:X:Y:Z:\u{179}:\u{17B}"),
    ("pt", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:O:P:Q:R:S:T:U:V:W:X:Y:Z"),
    ("ro", "A:\u{102}:\u{C2}:B:C:D:E:F:G:H:I:\u{CE}:J:K:L:M:N:O:P:Q:R:S:\u{218}:T:\u{21A}:U:V:W:X:Y:Z"),
    ("ru", "\u{410}:\u{411}:\u{412}:\u{413}:\u{414}:\u{415}:\u{416}:\u{417}:\u{418}:\u{419}:\u{41A}:\u{41B}:\u{41C}:\u{41D}:\u{41E}:\u{41F}:\u{420}:\u{421}:\u{422}:\u{423}:\u{424}:\u{425}:\u{426}:\u{427}:\u{428}:\u{429}:\u{42B}:\u{42D}:\u{42E}:\u{42F}"),
    ("sk", "A:\u{C4}:B:C:\u{10C}:D:E:F:G:H:CH:I:J:K:L:M:N:O:\u{D4}:P:Q:R:S:\u{160}:T:U:V:W:X:Y:Z:\u{17D}"),
    ("sl", "A:B:C:\u{10C}:\u{106}:D:\u{110}:E:F:G:H:I:J:K:L:M:N:O:P:Q:R:S:\u{160}:T:U:V:W:X:Y:Z:\u{17D}"),
    ("sr", "\u{410}:\u{411}:\u{412}:\u{413}:\u{414}:\u{402}:\u{415}:\u{416}:\u{417}:\u{418}:\u{408}:\u{41A}:\u{41B}:\u{409}:\u{41C}:\u{41D}:\u{40A}:\u{41E}:\u{41F}:\u{420}:\u{421}:\u{422}:\u{40B}:\u{423}:\u{424}:\u{425}:\u{426}:\u{427}:\u{40F}:\u{428}"),
    ("sv", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:O:P:Q:R:S:T:U:V:W:X:Y:Z:\u{C5}:\u{C4}:\u{D6}"),
    ("tr", "A:B:C:\u{C7}:D:E:F:G:H:I:\u{130}:J:K:L:M:N:O:\u{D6}:P:Q:R:S:\u{15E}:T:U:\u{DC}:V:W:X:Y:Z"),
    ("uk", "\u{410}:\u{411}:\u{412}:\u{413}:\u{490}:\u{414}:\u{415}:\u{404}:\u{416}:\u{417}:\u{418}:\u{406}:\u{407}:\u{419}:\u{41A}:\u{41B}:\u{41C}:\u{41D}:\u{41E}:\u{41F}:\u{420}:\u{421}:\u{422}:\u{423}:\u{424}:\u{425}:\u{426}:\u{427}:\u{428}:\u{429}:\u{42E}:\u{42F}"),
    ("vi", "A:\u{102}:\u{C2}:B:C:D:\u{110}:E:\u{CA}:F:G:H:I:J:K:L:M:N:O:\u{D4}:\u{1A0}:P:Q:R:S:T:U:\u{1AF}:V:W:X:Y:Z"),
    ("zh", "A:B:C:D:E:F:G:H:I:J:K:L:M:N:O:P:Q:R:S:T:U:V:W:X:Y:Z"),
    ("zh_Hant", "1\u{5283}:2\u{5283}:3\u{5283}:4\u{5283}:5\u{5283}:6\u{5283}:7\u{5283}:8\u{5283}:9\u{5283}:10\u{5283}:11\u{5283}:12\u{5283}:13\u{5283}:14\u{5283}:15\u{5283}:16\u{5283}:17\u{5283}:18\u{5283}:19\u{5283}:20\u{5283}:21\u{5283}:22\u{5283}:23\u{5283}:24\u{5283}:25\u{5283}:26\u{5283}:27\u{5283}:28\u{5283}:29\u{5283}:30\u{5283}:31\u{5283}:32\u{5283}:33\u{5283}:35\u{5283}:36\u{5283}:39\u{5283}:48\u{5283}")]

/// More tests of ICU4C's alphaindextst.cpp (the fallback of the run, 2026-11-25), with ICU4C's names and expected values.
/// ICU4C's mutable AlphabeticIndex (labels added from a set, records, the labels set by hand) is object API: icu4s has
/// the immutable index, its English labels and sections.
@Suite struct AlphabeticIndexTestMore {
    private let indexes = full.alphabeticIndexData

    @Test func APITest() {
        let english = indexes.index(inLocaleIdentifier: "en")
        #expect(english.labels.count == 28)
        #expect(english.labels.first == "\u{2026}" && english.labels.last == "\u{2026}")
        #expect(english.bucketIndex(of: "Adam") == 1 && english.bucketIndex(of: "Baker") == 2)
        #expect(english.bucketIndex(of: "\u{410}\u{443}\u{435}") == 27 && english.bucketIndex(of: "Zed") == 26)
        for (i, label) in english.labels.enumerated() where english.labelTypes[i] == .normal {
            #expect(english.bucketIndex(of: label) == i, "\(label)")
        }
        // The records: Adam, Baker, Charlie, Chad in A, B, C.
        let sections = english.sections(of: ["Adam", "Baker", "Charlie", "Chad"]) { $0 }
        #expect(sections.filter { !$0.items.isEmpty }.map(\.label) == ["A", "B", "C"])
        #expect(sections.first { $0.label == "C" }?.items == ["Chad", "Charlie"])
        // Russian: 32 buckets; its collator puts Cyrillic first, so Latin names go to the overflow bucket.
        let russian = indexes.index(inLocaleIdentifier: "ru")
        #expect(russian.labels.count == 32)
        for name in ["Adam", "Baker", "Zed"] { #expect(russian.bucketIndex(of: name) == 31, "\(name)") }
        #expect(russian.bucketIndex(of: "\u{410}\u{443}\u{435}") == 1)
    }

    /// 91 Latin and Han names in the zh index: none in an underflow or overflow bucket; more than 15 of the more than
    /// 25 buckets filled.
    @Test func HackPinyinTest() {
        let index = indexes.index(inLocaleIdentifier: "zh")
        let sections = index.sections(of: pinyinNames) { $0 }
        #expect(sections.count > 25)
        #expect(sections.filter { !$0.items.isEmpty }.count > 15)
        #expect(sections.map(\.items.count).reduce(0, +) == pinyinNames.count)
        for name in pinyinNames {
            #expect(index.labelTypes[index.bucketIndex(of: name)] == .normal, "\(name.unicodeScalars.map { String($0.value, radix: 16) })")
        }
    }

    /// The root index builds, and has buckets.
    @Test func TestBug9009() {
        #expect(!indexes.index(inLocaleIdentifier: "und").labels.isEmpty)
    }

    @Test func TestIndexCharactersList() {
        for (locale, characters) in indexCharactersLists {
            let index = indexes.index(inLocaleIdentifier: locale.replacingOccurrences(of: "_", with: "-"))
            let joined = index.labels.joined(separator: ":")
            #expect(joined.unicodeScalars.elementsEqual("\u{2026}:\(characters):\u{2026}".unicodeScalars), "\(locale): \(joined)")
        }
    }

    @Test func TestJapaneseKanji() {
        let index = indexes.index(inLocaleIdentifier: "ja")
        for kanji in ["\u{4E9C}", "\u{95C7}", "\u{4E00}", "\u{58F1}"] {
            #expect(index.bucketIndex(of: kanji) == index.labels.count - 1, "\(kanji)")
        }
    }

    /// am, haw, hy and vai: at least 3 buckets, and bucket 1 a normal label in the locale's script (UScriptCode values).
    @Test func testHasBuckets() {
        let row = Registry.propertyKinds.first { $0.kind == "properties/sc" }!
        let (table, locales) = full.table(row.kind)
        let script = CodePointMap(table, locales, kind: row.code, name: row.kind, property: row.property)
        for (locale, code) in [("am", 11), ("haw", 25), ("hy", 3), ("vai", 99)] {
            let index = indexes.index(inLocaleIdentifier: locale)
            #expect(index.labels.count >= 3, "\(locale)")
            #expect(index.labelTypes[1] == .normal, "\(locale)")
            #expect(script.value(index.labels[1].unicodeScalars.first!.value) == code, "\(locale)")
        }
    }
}
