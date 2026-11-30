// Charset detection, ported from ICU4C 80's csdetect.cpp, inputext.cpp, csrsbcs.cpp, csrmbcs.cpp, csrucode.cpp,
// csrutf8.cpp and csr2022.cpp (decision 137): which charsets bytes may be in, with a confidence from 0 to 100 and a
// language, as ICU4C's CharsetDetector::detectAll. The tables of ICU4C's code are the kind charsetdetection. The public
// API is a draft for the user's review (Docs: "New components 2026-11-21").

import Core
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

extension CharsetDetectionData: @unchecked @retroactive Sendable {}

// Decision 172.
/// A charset that the detector reports (the names of ICU4C's 28 recognizers, with the windows-125x names that the
/// ISO-8859 recognizers report by themselves). `name` is ICU4C's name of it, which the module Converters opens
/// (`Converter(named:)`): all but the 4 IBM420 and IBM424 names, which ICU4C does not open either
/// (Verification/charset-converters.txt). The raw values, 0 to 32, are the order of these names, not ICU4C's indices of
/// its recognizers.
public enum DetectedCharset: UInt8, Sendable, Hashable {
    /// UTF-8
    case utf8
    /// UTF-16BE
    case utf16BigEndian
    /// UTF-16LE
    case utf16LittleEndian
    /// UTF-32BE
    case utf32BigEndian
    /// UTF-32LE
    case utf32LittleEndian
    /// ISO-8859-1
    case iso8859_1
    /// windows-1252
    case windows1252
    /// ISO-8859-2
    case iso8859_2
    /// windows-1250
    case windows1250
    /// ISO-8859-5
    case iso8859_5
    /// ISO-8859-6
    case iso8859_6
    /// ISO-8859-7
    case iso8859_7
    /// windows-1253
    case windows1253
    /// ISO-8859-8-I
    case iso8859_8I
    /// ISO-8859-8
    case iso8859_8
    /// windows-1255
    case windows1255
    /// windows-1251
    case windows1251
    /// windows-1256
    case windows1256
    /// KOI8-R
    case koi8R
    /// ISO-8859-9
    case iso8859_9
    /// windows-1254
    case windows1254
    /// Shift_JIS
    case shiftJIS
    /// GB18030
    case gb18030
    /// EUC-JP
    case eucJP
    /// EUC-KR
    case eucKR
    /// Big5
    case big5
    /// ISO-2022-JP
    case iso2022JP
    /// ISO-2022-KR
    case iso2022KR
    /// ISO-2022-CN
    case iso2022CN
    /// IBM424_rtl
    case ibm424RightToLeft
    /// IBM424_ltr
    case ibm424LeftToRight
    /// IBM420_rtl
    case ibm420RightToLeft
    /// IBM420_ltr
    case ibm420LeftToRight

    /// ICU4C's name: "UTF-8", "windows-1252", "Shift_JIS".
    public var name: String {
        switch self {
        case .utf8: "UTF-8"
        case .utf16BigEndian: "UTF-16BE"
        case .utf16LittleEndian: "UTF-16LE"
        case .utf32BigEndian: "UTF-32BE"
        case .utf32LittleEndian: "UTF-32LE"
        case .iso8859_1: "ISO-8859-1"
        case .windows1252: "windows-1252"
        case .iso8859_2: "ISO-8859-2"
        case .windows1250: "windows-1250"
        case .iso8859_5: "ISO-8859-5"
        case .iso8859_6: "ISO-8859-6"
        case .iso8859_7: "ISO-8859-7"
        case .windows1253: "windows-1253"
        case .iso8859_8I: "ISO-8859-8-I"
        case .iso8859_8: "ISO-8859-8"
        case .windows1255: "windows-1255"
        case .windows1251: "windows-1251"
        case .windows1256: "windows-1256"
        case .koi8R: "KOI8-R"
        case .iso8859_9: "ISO-8859-9"
        case .windows1254: "windows-1254"
        case .shiftJIS: "Shift_JIS"
        case .gb18030: "GB18030"
        case .eucJP: "EUC-JP"
        case .eucKR: "EUC-KR"
        case .big5: "Big5"
        case .iso2022JP: "ISO-2022-JP"
        case .iso2022KR: "ISO-2022-KR"
        case .iso2022CN: "ISO-2022-CN"
        case .ibm424RightToLeft: "IBM424_rtl"
        case .ibm424LeftToRight: "IBM424_ltr"
        case .ibm420RightToLeft: "IBM420_rtl"
        case .ibm420LeftToRight: "IBM420_ltr"
        }
    }
}

// Decision 172.
/// A language that the detector's recognizers know. `code` is its language code.
public enum DetectedLanguage: UInt8, Sendable, Hashable {
    /// Arabic.
    case ar
    /// Czech.
    case cs
    /// Danish.
    case da
    /// German.
    case de
    /// Greek.
    case el
    /// English.
    case en
    /// Spanish.
    case es
    /// French.
    case fr
    /// Hebrew.
    case he
    /// Hungarian.
    case hu
    /// Italian.
    case it
    /// Japanese.
    case ja
    /// Korean.
    case ko
    /// Dutch.
    case nl
    /// Norwegian.
    case no
    /// Polish.
    case pl
    /// Portuguese.
    case pt
    /// Romanian.
    case ro
    /// Russian.
    case ru
    /// Swedish.
    case sv
    /// Turkish.
    case tr
    /// Chinese.
    case zh

    /// The language code: "en", "ja".
    public var code: String {
        switch self {
        case .ar: "ar"
        case .cs: "cs"
        case .da: "da"
        case .de: "de"
        case .el: "el"
        case .en: "en"
        case .es: "es"
        case .fr: "fr"
        case .he: "he"
        case .hu: "hu"
        case .it: "it"
        case .ja: "ja"
        case .ko: "ko"
        case .nl: "nl"
        case .no: "no"
        case .pl: "pl"
        case .pt: "pt"
        case .ro: "ro"
        case .ru: "ru"
        case .sv: "sv"
        case .tr: "tr"
        case .zh: "zh"
        }
    }

    /// The language of a code of the detector's tables ("fr" in "ngrams_8859_1:fr").
    init(code: String) {
        switch code {
        case "ar": self = .ar
        case "cs": self = .cs
        case "da": self = .da
        case "de": self = .de
        case "el": self = .el
        case "en": self = .en
        case "es": self = .es
        case "fr": self = .fr
        case "he": self = .he
        case "hu": self = .hu
        case "it": self = .it
        case "ja": self = .ja
        case "ko": self = .ko
        case "nl": self = .nl
        case "no": self = .no
        case "pl": self = .pl
        case "pt": self = .pt
        case "ro": self = .ro
        case "ru": self = .ru
        case "sv": self = .sv
        case "tr": self = .tr
        case "zh": self = .zh
        default: preconditionFailure("the charset detection data has an unknown language \(code)")
        }
    }
}

// Decision 172.
/// One result of detection (ICU4C's CharsetMatch): the charset, the language when the recognizer knows it, and the
/// confidence (0 to 100). Plain values.
public struct CharsetMatch: Sendable, Hashable {
    /// The charset.
    public let charset: DetectedCharset
    /// The language of the text, when the charset's recognizer tells it (the single-byte and the East Asian charsets);
    /// nil for the others (UTF-8, UTF-16, UTF-32, ISO-2022).
    public let language: DetectedLanguage?
    /// How sure the detector is, 0 to 100.
    public let confidence: Int

    /// ICU4C's name of the charset (`charset.name`).
    public var name: String { charset.name }

    init(charset: DetectedCharset, language: DetectedLanguage?, confidence: Int) {
        (self.charset, self.language, self.confidence) = (charset, language, confidence)
    }
}

/// The tables of the kind charsetdetection, by name.
@usableFromInline
final class DetectionTables: @unchecked Sendable {
    let tables: [String: (base: UnsafeRawPointer, size: Int, count: Int)]
    let ngramsWithLanguage: [String: [(language: String, table: UnsafeRawPointer)]]

    init(_ bytes: UnsafeRawBufferPointer) {
        let base = bytes.baseAddress!
        var at = 0
        func u8() -> Int { defer { at += 1 }; return Int(base.load(fromByteOffset: at, as: UInt8.self)) }
        func u32() -> Int { defer { at += 4 }; return Int(UInt32(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt32.self))) }
        let count = u32()
        var heads: [(String, Int, Int)] = []
        for _ in 0..<count {
            let length = u8()
            let name = String(decoding: UnsafeRawBufferPointer(start: base + at, count: length), as: UTF8.self)
            at += length
            let size = u8()
            heads.append((name, size, u32()))
        }
        var tables: [String: (UnsafeRawPointer, Int, Int)] = [:]
        var withLanguage: [String: [(String, UnsafeRawPointer)]] = [:]
        for (name, size, n) in heads {
            at = (at + 3) & ~3
            tables[name] = (base + at, size, n)
            if let colon = name.firstIndex(of: ":") {
                withLanguage[String(name[..<colon]), default: []].append((String(name[name.index(after: colon)...]), base + at))
            }
            at += size * n
        }
        self.tables = tables
        self.ngramsWithLanguage = withLanguage
    }

    func bytes(_ name: String) -> UnsafeRawPointer { tables[name]!.base }
    func ints(_ name: String) -> UnsafeRawPointer { tables[name]!.base }
    func shorts(_ name: String) -> (UnsafeRawPointer, Int) { (tables[name]!.base, tables[name]!.count) }
}

/// The input as ICU4C's InputText: the raw bytes, the bytes without markup (when asked for, up to 8,192), whether there
/// are C1 bytes.
struct InputText {
    let raw: [UInt8]
    var input: [UInt8] = []
    var c1Bytes = false

    init(_ raw: [UInt8], stripTags: Bool) {
        self.raw = raw
        var openTags = 0, badTags = 0, inMarkup = false
        if stripTags {
            for b in raw where input.count < 8192 {
                if b == 0x3C {
                    if inMarkup { badTags += 1 }
                    inMarkup = true
                    openTags += 1
                }
                if !inMarkup { input.append(b) }
                if b == 0x3E { inMarkup = false }
            }
        }
        if openTags < 5 || openTags / 5 < badTags || (input.count < 100 && raw.count > 600) {
            input = Array(raw.prefix(8192))
        }
        c1Bytes = input.contains { (0x80...0x9F).contains($0) }
    }
}

/// ICU4C's CharsetDetector (ucsdet_open): the recognizers of ICU4C, in its order. ICU4C's detectAll runs all of them,
/// also IBM420 and IBM424, which it marks as off by default: the mark only changes the list of detectable charsets.
// A final class of read-only state: an app copies a reference, with no copy code of the type (the rule on types in
// CLAUDE.md; decision 172).
public final class CharsetDetector: Sendable {
    let tables: DetectionTables
    /// Remove what looks like HTML or XML markup before the detection (ucsdet_enableInputFilter).
    public let stripTags: Bool

    @usableFromInline
    init(tables: DetectionTables, stripTags: Bool) { (self.tables, self.stripTags) = (tables, stripTags) }

    /// The charsets that the bytes may be in, the most likely first (ICU4C's detectAll); empty when none.
    public func detectAll(_ bytes: [UInt8]) -> [CharsetMatch] {
        let text = InputText(bytes, stripTags: stripTags)
        var matches: [CharsetMatch] = []
        func add(_ match: CharsetMatch?) { if let match, match.confidence > 0 { matches.append(match) } }
        add(utf8(text))
        add(utf16(text, bigEndian: true))
        add(utf16(text, bigEndian: false))
        add(utf32(text, bigEndian: true))
        add(utf32(text, bigEndian: false))
        add(sbcsWithLanguages(text, "ngrams_8859_1", "charMap_8859_1", text.c1Bytes ? .windows1252 : .iso8859_1))
        add(sbcsWithLanguages(text, "ngrams_8859_2", "charMap_8859_2", text.c1Bytes ? .windows1250 : .iso8859_2))
        add(sbcs(text, "ngrams_8859_5_ru", "charMap_8859_5", .iso8859_5, .ru))
        add(sbcs(text, "ngrams_8859_6_ar", "charMap_8859_6", .iso8859_6, .ar))
        add(sbcs(text, "ngrams_8859_7_el", "charMap_8859_7", text.c1Bytes ? .windows1253 : .iso8859_7, .el))
        add(sbcs(text, "ngrams_8859_8_I_he", "charMap_8859_8", text.c1Bytes ? .windows1255 : .iso8859_8I, .he))
        add(sbcs(text, "ngrams_8859_8_he", "charMap_8859_8", text.c1Bytes ? .windows1255 : .iso8859_8, .he))
        add(sbcs(text, "ngrams_windows_1251", "charMap_windows_1251", .windows1251, .ru))
        add(sbcs(text, "ngrams_windows_1256", "charMap_windows_1256", .windows1256, .ar))
        add(sbcs(text, "ngrams_KOI8_R", "charMap_KOI8_R", .koi8R, .ru))
        add(sbcs(text, "ngrams_8859_9_tr", "charMap_8859_9", text.c1Bytes ? .windows1254 : .iso8859_9, .tr))
        add(mbcs(text, "commonChars_sjis", .shiftJIS, .ja, sjisNext))
        add(mbcs(text, "commonChars_gb_18030", .gb18030, .zh, gb18030Next))
        add(mbcs(text, "commonChars_euc_jp", .eucJP, .ja, eucNext))
        add(mbcs(text, "commonChars_euc_kr", .eucKR, .ko, eucNext))
        add(mbcs(text, "commonChars_big5", .big5, .zh, big5Next))
        add(iso2022(text, CharsetDetector.escapes2022JP, .iso2022JP))
        add(iso2022(text, CharsetDetector.escapes2022KR, .iso2022KR))
        add(iso2022(text, CharsetDetector.escapes2022CN, .iso2022CN))
        add(sbcs(text, "ngrams_IBM424_he_rtl", "charMap_IBM424_he", .ibm424RightToLeft, .he))
        add(sbcs(text, "ngrams_IBM424_he_ltr", "charMap_IBM424_he", .ibm424LeftToRight, .he))
        add(sbcs(text, "ngrams_IBM420_ar_rtl", "charMap_IBM420_ar", .ibm420RightToLeft, .ar, ibm420: true))
        add(sbcs(text, "ngrams_IBM420_ar_ltr", "charMap_IBM420_ar", .ibm420LeftToRight, .ar, ibm420: true))
        // A stable sort by confidence, the highest first (uprv_sortArray with sortStable).
        return matches.enumerated().sorted { $0.element.confidence != $1.element.confidence ? $0.element.confidence > $1.element.confidence : $0.offset < $1.offset }.map(\.element)
    }

    /// The most likely charset (ICU4C's detect).
    public func detect(_ bytes: [UInt8]) -> CharsetMatch? { detectAll(bytes).first }

    // ------------------------------------------------------------------------------------------------ single byte

    /// NGramParser and NGramParser_IBM420.
    func ngramConfidence(_ text: InputText, _ ngrams: UnsafeRawPointer, _ charMap: UnsafeRawPointer, ibm420: Bool) -> Int {
        func entry(_ i: Int) -> Int32 { Int32(bitPattern: UInt32(littleEndian: ngrams.loadUnaligned(fromByteOffset: 4 * i, as: UInt32.self))) }
        func search(_ value: Int32) -> Bool {
            var index = 0
            if entry(index + 32) <= value { index += 32 }
            if entry(index + 16) <= value { index += 16 }
            if entry(index + 8) <= value { index += 8 }
            if entry(index + 4) <= value { index += 4 }
            if entry(index + 2) <= value { index += 2 }
            if entry(index + 1) <= value { index += 1 }
            if entry(index) > value { index -= 1 }
            return index >= 0 && entry(index) == value
        }
        var ngram: Int32 = 0, ngramCount = 0, hitCount = 0
        func addByte(_ b: Int32) {
            ngram = ((ngram << 8) &+ b) & 0xFFFFFF
            ngramCount += 1
            if search(ngram) { hitCount += 1 }
        }
        func map(_ b: Int) -> UInt8 { charMap.load(fromByteOffset: b, as: UInt8.self) }
        var ignoreSpace = false
        func take(_ b: Int) {
            let mb = map(b)
            if mb != 0 {
                if !(mb == 0x20 && ignoreSpace) { addByte(Int32(mb)) }
                ignoreSpace = mb == 0x20
            }
        }
        if ibm420 {
            let unshape = tables.bytes("unshapeMap_IBM420")
            for b in text.input {
                if b == 0 { break }
                let alef: Int
                switch b {
                case 0xB2, 0xB3: alef = 0x47
                case 0xB4, 0xB5: alef = 0x49
                case 0xB8, 0xB9: alef = 0x56
                default: alef = 0
                }
                take(alef != 0 ? 0xB1 : Int(unshape.load(fromByteOffset: Int(b), as: UInt8.self)))
                if alef != 0 { take(alef) }
            }
        } else {
            for b in text.input { take(Int(b)) }
        }
        addByte(0x20)
        let rawPercent = Double(hitCount) / Double(ngramCount)
        if rawPercent > 0.33 { return 98 }
        return Int(rawPercent * 300.0)
    }

    func sbcs(_ text: InputText, _ ngrams: String, _ charMap: String, _ charset: DetectedCharset, _ language: DetectedLanguage, ibm420: Bool = false) -> CharsetMatch {
        CharsetMatch(charset: charset, language: language, confidence: ngramConfidence(text, tables.ints(ngrams), tables.bytes(charMap), ibm420: ibm420))
    }

    /// CharsetRecog_8859_1 and _2: the best of the languages.
    func sbcsWithLanguages(_ text: InputText, _ ngrams: String, _ charMap: String, _ charset: DetectedCharset) -> CharsetMatch? {
        var best: CharsetMatch? = nil
        for (language, table) in tables.ngramsWithLanguage[ngrams] ?? [] {
            let confidence = ngramConfidence(text, table, tables.bytes(charMap), ibm420: false)
            if confidence > (best?.confidence ?? -1) { best = CharsetMatch(charset: charset, language: DetectedLanguage(code: language), confidence: confidence) }
        }
        return best
    }

    // ------------------------------------------------------------------------------------------------ multi byte

    /// The next character of IteratedChar: (value, error), nil at the end.
    typealias NextChar = (_ bytes: [UInt8], _ at: inout Int) -> (value: Int, error: Bool)?

    func sjisNext(_ bytes: [UInt8], _ at: inout Int) -> (value: Int, error: Bool)? {
        guard at < bytes.count else { return nil }
        let first = Int(bytes[at]); at += 1
        if first <= 0x7F || (first > 0xA0 && first <= 0xDF) { return (first, false) }
        let second = at < bytes.count ? Int(bytes[at]) : -1
        if second >= 0 { at += 1 }
        let value = second >= 0 ? first << 8 | second : first
        return (value, !((second >= 0x40 && second <= 0x7F) || (second >= 0x80 && second <= 0xFE)))
    }

    func eucNext(_ bytes: [UInt8], _ at: inout Int) -> (value: Int, error: Bool)? {
        guard at < bytes.count else { return nil }
        let first = Int(bytes[at]); at += 1
        var value = first
        if first <= 0x8D { return (value, false) }
        let second = at < bytes.count ? Int(bytes[at]) : -1
        if second >= 0 { at += 1; value = value << 8 | second }
        if (first >= 0xA1 && first <= 0xFE) || first == 0x8E { return (value, second < 0xA1) }
        var error = false
        if first == 0x8F {
            let third = at < bytes.count ? Int(bytes[at]) : -1
            if third >= 0 { at += 1 }
            value = value << 8 | (third & 0xFF) | (third < 0 ? -1 : 0)
            if third < 0xA1 { error = true }
        }
        return (value, error)
    }

    func big5Next(_ bytes: [UInt8], _ at: inout Int) -> (value: Int, error: Bool)? {
        guard at < bytes.count else { return nil }
        let first = Int(bytes[at]); at += 1
        if first <= 0x7F || first == 0xFF { return (first, false) }
        let second = at < bytes.count ? Int(bytes[at]) : -1
        var value = first
        if second >= 0 { at += 1; value = value << 8 | second }
        return (value, second < 0x40 || second == 0x7F || second == 0xFF)
    }

    func gb18030Next(_ bytes: [UInt8], _ at: inout Int) -> (value: Int, error: Bool)? {
        guard at < bytes.count else { return nil }
        let first = Int(bytes[at]); at += 1
        var value = first
        if first <= 0x80 { return (value, false) }
        let second = at < bytes.count ? Int(bytes[at]) : -1
        if second >= 0 { at += 1; value = value << 8 | second }
        if first >= 0x81 && first <= 0xFE {
            // ICU4C's test is "secondByte >= 80" (decimal), kept as it is.
            if (second >= 0x40 && second <= 0x7E) || (second >= 80 && second <= 0xFE) { return (value, false) }
            if second >= 0x30 && second <= 0x39 {
                let third = at < bytes.count ? Int(bytes[at]) : -1
                if third >= 0 { at += 1 }
                if third >= 0x81 && third <= 0xFE {
                    let fourth = at < bytes.count ? Int(bytes[at]) : -1
                    if fourth >= 0 { at += 1 }
                    if fourth >= 0x30 && fourth <= 0x39 { return (value << 16 | third << 8 | fourth, false) }
                }
            }
            return (value, true)
        }
        return (value, false)
    }

    /// CharsetRecog_mbcs::match_mbcs, on the raw bytes.
    func mbcs(_ text: InputText, _ common: String, _ charset: DetectedCharset, _ language: DetectedLanguage, _ next: NextChar) -> CharsetMatch {
        let (commonChars, commonCount) = tables.shorts(common)
        func isCommon(_ value: Int) -> Bool {
            let v = UInt16(truncatingIfNeeded: value)
            var start = 0, end = commonCount - 1
            while start <= end {
                let middle = (start + end) / 2
                let m = UInt16(littleEndian: commonChars.loadUnaligned(fromByteOffset: 2 * middle, as: UInt16.self))
                if m == v { return true }
                if m < v { start = middle + 1 } else { end = middle - 1 }
            }
            return false
        }
        var doubleByte = 0, common = 0, bad = 0, total = 0
        var at = 0
        func result(_ confidence: Int) -> CharsetMatch { CharsetMatch(charset: charset, language: language, confidence: confidence) }
        while let (value, error) = next(text.raw, &at) {
            total += 1
            if error {
                bad += 1
            } else if value > 0xFF {
                doubleByte += 1
                if isCommon(value) { common += 1 }
            }
            if bad >= 2 && bad * 5 >= doubleByte { return result(0) }
        }
        if doubleByte <= 10 && bad == 0 { return result(doubleByte == 0 && total < 10 ? 0 : 10) }
        if doubleByte < 20 * bad { return result(0) }
        let maxValue = log(Double(doubleByte) / 4)
        let scaleFactor = 90.0 / maxValue
        var confidence = min(Int(log(Double(common) + 1) * scaleFactor + 10.0), 100)
        if confidence < 0 { confidence = 0 }
        return result(confidence)
    }

    // ------------------------------------------------------------------------------------------------ Unicode

    func utf8(_ text: InputText) -> CharsetMatch {
        let bytes = text.raw
        let hasBOM = bytes.count >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF
        var valid = 0, invalid = 0, i = 0
        while i < bytes.count {
            let b = bytes[i]
            if b & 0x80 != 0 {
                var trail: Int
                if b & 0xE0 == 0xC0 { trail = 1 } else if b & 0xF0 == 0xE0 { trail = 2 } else if b & 0xF8 == 0xF0 { trail = 3 } else {
                    invalid += 1
                    i += 1
                    continue
                }
                while true {
                    i += 1
                    if i >= bytes.count { break }
                    if bytes[i] & 0xC0 != 0x80 { invalid += 1; break }
                    trail -= 1
                    if trail == 0 { valid += 1; break }
                }
            }
            i += 1
        }
        var confidence = 0
        if hasBOM && invalid == 0 { confidence = 100 } else if hasBOM && valid > invalid * 10 { confidence = 80 }
        else if valid > 3 && invalid == 0 { confidence = 100 } else if valid > 0 && invalid == 0 { confidence = 80 }
        else if valid == 0 && invalid == 0 { confidence = 15 } else if valid > invalid * 10 { confidence = 25 }
        return CharsetMatch(charset: .utf8, language: nil, confidence: confidence)
    }

    func utf16(_ text: InputText, bigEndian: Bool) -> CharsetMatch {
        let input = text.raw
        var confidence = 10
        let toCheck = min(input.count, 30)
        var i = 0
        while i < toCheck - 1 {
            let unit = bigEndian ? UInt16(input[i]) << 8 | UInt16(input[i + 1]) : UInt16(input[i]) | UInt16(input[i + 1]) << 8
            if i == 0 && unit == 0xFEFF {
                confidence = 100
                if !bigEndian && input.count >= 4 && input[2] == 0 && input[3] == 0 { confidence = 0 }
                break
            }
            if unit == 0 { confidence -= 10 } else if (unit >= 0x20 && unit <= 0xFF) || unit == 0x0A { confidence += 10 }
            confidence = max(0, min(100, confidence))
            if confidence == 0 || confidence == 100 { break }
            i += 2
        }
        if toCheck < 4 && confidence < 100 { confidence = 0 }
        return CharsetMatch(charset: bigEndian ? .utf16BigEndian : .utf16LittleEndian, language: nil, confidence: confidence)
    }

    func utf32(_ text: InputText, bigEndian: Bool) -> CharsetMatch {
        let input = text.raw
        let limit = (input.count / 4) * 4
        func char(_ i: Int) -> Int32 {
            let a = UInt32(input[i]), b = UInt32(input[i + 1]), c = UInt32(input[i + 2]), d = UInt32(input[i + 3])
            return Int32(bitPattern: bigEndian ? a << 24 | b << 16 | c << 8 | d : d << 24 | c << 16 | b << 8 | a)
        }
        let hasBOM = limit > 0 && char(0) == 0xFEFF
        var valid = 0, invalid = 0
        for i in stride(from: 0, to: limit, by: 4) {
            let c = char(i)
            if c < 0 || c >= 0x10FFFF || (c >= 0xD800 && c <= 0xDFFF) { invalid += 1 } else { valid += 1 }
        }
        var confidence = 0
        if hasBOM && invalid == 0 { confidence = 100 } else if hasBOM && valid > invalid * 10 { confidence = 80 }
        else if valid > 3 && invalid == 0 { confidence = 100 } else if valid > 0 && invalid == 0 { confidence = 80 }
        else if valid > invalid * 10 { confidence = 25 }
        return CharsetMatch(charset: bigEndian ? .utf32BigEndian : .utf32LittleEndian, language: nil, confidence: confidence)
    }

    // ------------------------------------------------------------------------------------------------ ISO-2022

    static let escapes2022JP: [[UInt8]] = [[0x1B, 0x24, 0x28, 0x43], [0x1B, 0x24, 0x28, 0x44], [0x1B, 0x24, 0x40], [0x1B, 0x24, 0x41], [0x1B, 0x24, 0x42],
                                           [0x1B, 0x26, 0x40], [0x1B, 0x28, 0x42], [0x1B, 0x28, 0x48], [0x1B, 0x28, 0x49], [0x1B, 0x28, 0x4A],
                                           [0x1B, 0x2E, 0x41], [0x1B, 0x2E, 0x46]]
    static let escapes2022KR: [[UInt8]] = [[0x1B, 0x24, 0x29, 0x43]]
    static let escapes2022CN: [[UInt8]] = [[0x1B, 0x24, 0x29, 0x41], [0x1B, 0x24, 0x29, 0x47], [0x1B, 0x24, 0x2A, 0x48], [0x1B, 0x24, 0x29, 0x45],
                                           [0x1B, 0x24, 0x2B, 0x49], [0x1B, 0x24, 0x2B, 0x4A], [0x1B, 0x24, 0x2B, 0x4B], [0x1B, 0x24, 0x2B, 0x4C],
                                           [0x1B, 0x24, 0x2B, 0x4D], [0x1B, 0x4E], [0x1B, 0x4F]]

    /// CharsetRecog_2022::match_2022, on the bytes without markup.
    func iso2022(_ text: InputText, _ escapes: [[UInt8]], _ charset: DetectedCharset) -> CharsetMatch {
        let bytes = text.input
        var hits = 0, misses = 0, shifts = 0, i = 0
        scan: while i < bytes.count {
            if bytes[i] == 0x1B {
                var matched = false
                for seq in escapes where bytes.count - i >= seq.count {
                    if (1..<seq.count).allSatisfy({ seq[$0] == bytes[i + $0] }) {
                        hits += 1
                        i += seq.count - 1
                        matched = true
                        break
                    }
                }
                if matched {
                    i += 1
                    continue scan
                }
                misses += 1
            }
            if bytes[i] == 0x0E || bytes[i] == 0x0F { shifts += 1 }
            i += 1
        }
        guard hits > 0 else { return CharsetMatch(charset: charset, language: nil, confidence: 0) }
        var quality = (100 * hits - 100 * misses) / (hits + misses)
        if hits + shifts < 5 { quality -= (5 - (hits + shifts)) * 10 }
        return CharsetMatch(charset: charset, language: nil, confidence: max(quality, 0))
    }
}

extension CharsetDetectionData {
    /// A detector over this data. `stripTags`: leave out what is inside "<" and ">" (HTML and XML markup), as ICU4C's
    /// ucsdet_enableInputFilter.
    @usableFromInline
    package func detector(stripTags: Bool = false) -> CharsetDetector {
        CharsetDetector(tables: detectionTables(), stripTags: stripTags)
    }

    @usableFromInline
    func detectionTables() -> DetectionTables {
        let table = TableReader(table: self.table, locales: self.locales, kind: 36, name: "charsetdetection")
        guard let root = table.locales.locale("und".utf8), let reference = table.reference(locale: root, key: 0) else { preconditionFailure("no charset detection data") }
        return DetectionTables(table.largeValue(reference))
    }
}

// One form of each initializer (decision 112).

extension CharsetDetector {
    /// A detector. `stripTags`: leave out what is inside "<" and ">" (HTML and XML markup), as ICU4C's
    /// ucsdet_enableInputFilter.
    @_alwaysEmitIntoClient
    public convenience init(stripTags: Bool = false) {
        self.init(tables: CharsetDetectionData.table.detectionTables(), stripTags: stripTags)
    }
}
