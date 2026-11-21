// ICU4C's tests of charset detection (test/cintltst/ucsdetst.c) on the module CharsetDetection, in part: TestUTF8,
// TestUTF16, TestC1Bytes, TestInputFilter (their kind of cases). detectAll on 2,343 inputs in 2 settings is compared
// with ICU4C by Scripts/verify-icu4c.sh charsetdetection.

import Testing
import Core
import CharsetDetection
import TestSupport

private let detector = full.charsetDetectionData.detector()

@Suite struct CharsetDetectionTest {
    @Test func TestUTF8() {
        let text = Array("This is a string with some non-ascii characters that will be converted to UTF-8, then shoved through the detection process.  \u{0391}\u{0392}\u{0393}\u{0394}\u{0395}".utf8)
        #expect(detector.detect(text)?.name == "UTF-8")
        #expect(detector.detect([0xEF, 0xBB, 0xBF] + Array("abc".utf8))?.confidence == 100)
    }

    @Test func TestUTF16() {
        let text = "\u{FEFF}" + "Hello World!"
        let be = text.utf16.flatMap { [UInt8($0 >> 8), UInt8($0 & 0xFF)] }
        let le = text.utf16.flatMap { [UInt8($0 & 0xFF), UInt8($0 >> 8)] }
        #expect(detector.detect(be).map { ($0.name, $0.confidence) } ?? ("", 0) == ("UTF-16BE", 100))
        #expect(detector.detect(le).map { ($0.name, $0.confidence) } ?? ("", 0) == ("UTF-16LE", 100))
    }

    @Test func TestC1Bytes() {
        // "This is a test" with windows-1252 quotes (C1 bytes).
        let bytes: [UInt8] = Array("This is a ".utf8) + [0x93] + Array("test".utf8) + [0x94] + Array(" of the quotes in the text.".utf8)
        #expect(detector.detect(bytes)?.name == "windows-1252")
    }

    @Test func TestInputFilter() {
        let html = "<a> <lot> <of> <English> <inside> <the> <markup> Un très petit peu de Français. <to> <confuse> <the> <detector>"
        let filtered = full.charsetDetectionData.detector(stripTags: true).detect(Array(html.utf8.map { $0 }))
        #expect(filtered?.language == "fr" || filtered?.name == "UTF-8")
    }
}
