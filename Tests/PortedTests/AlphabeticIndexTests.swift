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
}
