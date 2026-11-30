// IDNA (UTS #46), ported from ICU4C 80's uts46.cpp and punycode.cpp (decision 134). The processing works on UTF-16 code
// units, as ICU4C's does, so that the errors and the lengths are ICU4C's. The mapping of ICU4C's "uts46" normalizer is
// the kind idna (its decompositions that differ from the canonical ones) followed by NFC of the module Normalization,
// which gives the same text. The API was a draft of the unattended run, reviewed with the user on 2026-11-23: the names
// DomainNameConverter, toASCII, toUnicode, and a default with the checks that browsers use (decision 153).

import Core
import Normalization

extension IDNAData: @unchecked @retroactive Sendable {}

/// The errors of IDNA processing, with ICU4C's values (UIDNA_ERROR_...).
public struct DomainNameErrors: OptionSet, Sendable, Hashable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }
    /// A label is empty, or the whole name is (UIDNA_ERROR_EMPTY_LABEL).
    public static let emptyLabel = DomainNameErrors(rawValue: 0x1)
    /// A label is longer than 63 bytes in ASCII (UIDNA_ERROR_LABEL_TOO_LONG; only when converting to ASCII).
    public static let labelTooLong = DomainNameErrors(rawValue: 0x2)
    /// The name is longer than 253 bytes in ASCII (UIDNA_ERROR_DOMAIN_NAME_TOO_LONG; only when converting to ASCII).
    public static let domainNameTooLong = DomainNameErrors(rawValue: 0x4)
    /// A label starts with a hyphen (UIDNA_ERROR_LEADING_HYPHEN).
    public static let leadingHyphen = DomainNameErrors(rawValue: 0x8)
    /// A label ends with a hyphen (UIDNA_ERROR_TRAILING_HYPHEN).
    public static let trailingHyphen = DomainNameErrors(rawValue: 0x10)
    /// A label has hyphens in its third and fourth positions, as "ab--c" (UIDNA_ERROR_HYPHEN_3_4).
    public static let hyphen3And4 = DomainNameErrors(rawValue: 0x20)
    /// A label starts with a combining mark (UIDNA_ERROR_LEADING_COMBINING_MARK).
    public static let leadingCombiningMark = DomainNameErrors(rawValue: 0x40)
    /// A label has a character that UTS #46 does not allow (UIDNA_ERROR_DISALLOWED).
    public static let disallowed = DomainNameErrors(rawValue: 0x80)
    /// A label starts with "xn--" but is not valid Punycode (UIDNA_ERROR_PUNYCODE).
    public static let punycode = DomainNameErrors(rawValue: 0x100)
    /// A label has a dot: only for the functions of one label (UIDNA_ERROR_LABEL_HAS_DOT).
    public static let labelHasDot = DomainNameErrors(rawValue: 0x200)
    /// An "xn--" label decodes to a text that is not a valid label (UIDNA_ERROR_INVALID_ACE_LABEL).
    public static let invalidACELabel = DomainNameErrors(rawValue: 0x400)
    /// A label does not meet the bidi rules of RFC 5893 (UIDNA_ERROR_BIDI).
    public static let bidi = DomainNameErrors(rawValue: 0x800)
    /// A zero width joiner or non-joiner is where RFC 5892's CONTEXTJ rules do not allow it (UIDNA_ERROR_CONTEXTJ).
    public static let contextJ = DomainNameErrors(rawValue: 0x1000)
    /// A punctuation character is where RFC 5892's CONTEXTO rules do not allow it: the middle dot, the Greek keraia, the
    /// Hebrew geresh and gershayim, the katakana middle dot (UIDNA_ERROR_CONTEXTO_PUNCTUATION).
    public static let contextOPunctuation = DomainNameErrors(rawValue: 0x2000)
    /// Arabic-Indic digits and extended Arabic-Indic digits are mixed in a label (UIDNA_ERROR_CONTEXTO_DIGITS).
    public static let contextODigits = DomainNameErrors(rawValue: 0x4000)
}

/// The code points of valid UTF-16 (a pair is one code point), for the quick check of NFC without an array. Made on
/// each call: plain values over memory the caller lends (the project's rule; it held an ArraySlice).
struct UTF16CodePoints: Sequence, IteratorProtocol {
    let units: UnsafeBufferPointer<UInt16>
    var at = 0

    init(_ units: UnsafeBufferPointer<UInt16>) { self.units = units }

    mutating func next() -> UInt32? {
        guard at < units.count else { return nil }
        var c = UInt32(units[at])
        at += 1
        if c & 0xFC00 == 0xD800, at < units.count, units[at] & 0xFC00 == 0xDC00 {
            c = 0x10000 + ((c - 0xD800) << 10) + UInt32(units[at] - 0xDC00)
            at += 1
        }
        return c
    }
}

/// The result of an IDNA conversion: the text, the errors, and whether transitional processing would give another text
/// (ICU4C's IDNAInfo).
public struct DomainNameResult: Sendable, Hashable {
    /// The converted name; with errors, the text that ICU4C gives too.
    public let text: String
    /// The errors; empty when the name is valid.
    public let errors: DomainNameErrors
    /// Whether transitional processing would give another text (the name has "ß", "ς", or a joiner).
    public let isTransitionalDifferent: Bool
}

/// The data of UTS #46 that the processing reads (the kind idna, DataBuild/kind_idna.py).
struct IDNAProperties: @unchecked Sendable {
    let mapping: CompactTrie
    let properties: CompactTrie

    init(_ bytes: UnsafeRawBufferPointer) {
        let length = Int(UInt32(littleEndian: bytes.loadUnaligned(as: UInt32.self)))
        mapping = CompactTrie(UnsafeRawBufferPointer(rebasing: bytes[4..<(4 + length)]))
        properties = CompactTrie(UnsafeRawBufferPointer(rebasing: bytes[(4 + length)...]))
    }

    @inline(__always) func direction(_ c: UInt32) -> UInt32 { properties.value(c) & 0x1F }
    @inline(__always) func joiningType(_ c: UInt32) -> UInt32 { (properties.value(c) >> 5) & 7 }
    @inline(__always) func isMark(_ c: UInt32) -> Bool { properties.value(c) & 0x100 != 0 }
    @inline(__always) func isVirama(_ c: UInt32) -> Bool { properties.value(c) & 0x200 != 0 }
    @inline(__always) func scriptGroup(_ c: UInt32) -> UInt32 { (properties.value(c) >> 10) & 3 }
}

/// Converts domain names between Unicode and ASCII ("bücher.de" and "xn--bcher-kva.de"), as UTS #46 says: ICU4C's
/// IDNA::createUTS46Instance, uidna_openUTS46.
public struct DomainNameConverter: Sendable {
    /// ICU4C's options of UTS #46 (UIDNA_...), with its values.
    public struct Options: OptionSet, Sendable, Hashable {
        public let rawValue: UInt32
        public init(rawValue: UInt32) { self.rawValue = rawValue }
        /// Only letters, digits and hyphens in ASCII, as the host names of STD 3 (UIDNA_USE_STD3_RULES).
        public static let useSTD3Rules = Options(rawValue: 0x2)
        /// Check the bidi rules of RFC 5893 (UIDNA_CHECK_BIDI).
        public static let checkBidi = Options(rawValue: 0x4)
        /// Check RFC 5892's CONTEXTJ rules for the zero width joiner and non-joiner (UIDNA_CHECK_CONTEXTJ).
        public static let checkContextJ = Options(rawValue: 0x8)
        /// Nontransitional processing to ASCII: "ß" stays "ß" ("xn--zca"), not "ss" (UIDNA_NONTRANSITIONAL_TO_ASCII).
        public static let nontransitionalToASCII = Options(rawValue: 0x10)
        /// Nontransitional processing to Unicode (UIDNA_NONTRANSITIONAL_TO_UNICODE).
        public static let nontransitionalToUnicode = Options(rawValue: 0x20)
        /// Check RFC 5892's CONTEXTO rules for some punctuation and digits (UIDNA_CHECK_CONTEXTO).
        public static let checkContextO = Options(rawValue: 0x40)
        // Decision 153.
        /// Nontransitional processing both ways, with the checks of bidi (CheckBidi) and of joiners (CheckJoiners), as
        /// the WHATWG URL Standard uses UTS #46. ICU4C 80's UIDNA_DEFAULT is only
        /// `[.nontransitionalToASCII, .nontransitionalToUnicode]`, without the checks.
        public static let `default`: Options = [.checkBidi, .checkContextJ, .nontransitionalToASCII, .nontransitionalToUnicode]
    }

    let data: IDNAProperties
    let nfc: ComposingNormalizer
    /// The options of the converter.
    public let options: Options

    init(data: IDNAProperties, nfc: ComposingNormalizer, options: Options) { (self.data, self.nfc, self.options) = (data, nfc, options) }

    /// One label (no dots) to ASCII (ICU4C's labelToASCII).
    public func labelToASCII(_ label: String) -> DomainNameResult { process(label, isLabel: true, toASCII: true) }
    /// One label (no dots) to Unicode (ICU4C's labelToUnicode).
    public func labelToUnicode(_ label: String) -> DomainNameResult { process(label, isLabel: true, toASCII: false) }
    /// A domain name to ASCII (ICU4C's nameToASCII).
    public func toASCII(_ name: String) -> DomainNameResult {
        // UTS46::nameToASCII: a name of more than 253 ASCII characters (not counting a trailing dot) is too long.
        let result = process(name, isLabel: false, toASCII: true)
        // A text has at least as many UTF-8 bytes as UTF-16 units: a shorter one needs no check (S2).
        guard result.text.utf8.count >= 254 else { return result }
        let units = utf16Units(of: result.text)
        if units.count >= 254 && !result.errors.contains(.domainNameTooLong) && units.allSatisfy({ $0 < 0x80 }) && (units.count > 254 || units[253] != 0x2E) {
            return DomainNameResult(text: result.text, errors: result.errors.union(.domainNameTooLong), isTransitionalDifferent: result.isTransitionalDifferent)
        }
        return result
    }
    /// A domain name to Unicode (ICU4C's nameToUnicode).
    public func toUnicode(_ name: String) -> DomainNameResult { process(name, isLabel: false, toASCII: false) }

    // ------------------------------------------------------------------------------------------------ ICU4C's code

    static let severeErrors: UInt32 = 0x40 | 0x80 | 0x100 | 0x200 | 0x400

    /// -1 disallowed, 0 valid, 1 mapped (lowercase), for ASCII (ICU4C's asciiData).
    static let asciiData: [Int8] = {
        var data = [Int8](repeating: -1, count: 128)
        data[0x2D] = 0
        data[0x2E] = 0
        for c in 0x30...0x39 { data[c] = 0 }
        for c in 0x41...0x5A { data[c] = 1 }
        for c in 0x61...0x7A { data[c] = 0 }
        return data
    }()

    struct Info {
        var errors: UInt32 = 0, labelErrors: UInt32 = 0
        var isTransDiff = false, isBiDi = false, isOkBiDi = true
    }

    /// The mapping and normalization of ICU4C's "uts46" normalizer.
    func normalize(_ units: ArraySlice<UInt16>) -> [UInt16] {
        // ASCII: the mapping lowercases A to Z and keeps the rest (IDNATests checks it against the data), and ASCII is in
        // NFC (S2, 2026-11-28: the "xn--" labels of toUnicode went through the trie and the quick check).
        if !units.contains(where: { $0 >= 0x80 }) { return units.map { $0 >= 0x41 && $0 <= 0x5A ? $0 + 0x20 : $0 } }
        // Code points that the mapping keeps, in NFC by the quick check, as most labels: the units as they are, with no
        // array of code points and no new UTF-16 (S2, 2026-11-29). Else the mapping below.
        if keepsInNFC(units) { return Array(units) }
        // The code points, then the String in one pass (S2: appending to a UnicodeScalarView one at a time is slow).
        var mapped: [UInt32] = []
        mapped.reserveCapacity(units.count)
        var i = units.startIndex
        while i < units.endIndex {
            var c = UInt32(units[i])
            i += 1
            if c & 0xFC00 == 0xD800, i < units.endIndex, units[i] & 0xFC00 == 0xDC00 {
                c = 0x10000 + ((c - 0xD800) << 10) + UInt32(units[i] - 0xDC00)
                i += 1
            }
            let value = data.mapping.value(c)
            if value & 1 == 0 {
                mapped.append(Unicode.Scalar(c) == nil ? 0xFFFD : c)
            } else {
                let before = mapped.count
                data.mapping.appendUnits(Int(value >> 8), Int((value >> 1) & 0x7F), to: &mapped)
                for k in before..<mapped.count where Unicode.Scalar(mapped[k]) == nil { mapped[k] = 0xFFFD }
            }
        }
        // Code points that the quick check says are in NFC (as most labels): their UTF-16 at once, without the String
        // and its NFC (S2, 2026-11-24).
        if nfc.checkScalars(mapped, stopAtMaybe: true) == .yes {
            var units: [UInt16] = []
            units.reserveCapacity(mapped.count)
            for c in mapped {
                if c < 0x10000 {
                    units.append(UInt16(c))
                } else {
                    units.append(UInt16(0xD7C0 + (c >> 10)))
                    units.append(UInt16(0xDC00 | (c & 0x3FF)))
                }
            }
            return units
        }
        return utf16Units(of: nfc.normalize(string(fromScalars: mapped)))
    }

    /// Whether the mapping keeps every code point of the units (no lone surrogate, which becomes U+FFFD) and the quick
    /// check says they are in NFC: then `normalize` gives the units as they are.
    func keepsInNFC(_ units: ArraySlice<UInt16>) -> Bool {
        var k = units.startIndex
        while k < units.endIndex {
            var c = UInt32(units[k])
            k += 1
            if c & 0xF800 == 0xD800 {
                guard c & 0x400 == 0, k < units.endIndex, units[k] & 0xFC00 == 0xDC00 else { return false }
                c = 0x10000 + ((c - 0xD800) << 10) + UInt32(units[k] - 0xDC00)
                k += 1
            }
            if data.mapping.value(c) & 1 != 0 { return false }
        }
        return units.withUnsafeBufferPointer({ nfc.checkScalars(UTF16CodePoints($0), stopAtMaybe: true) }) == .yes
    }

    func isNormalized(_ units: [UInt16]) -> Bool {
        // The pre-pass of `normalize` (most labels), with no array of code points (S2, 2026-11-29); else, for a code
        // point that the mapping changes, a lone surrogate or a quick check's maybe, the round trip.
        if keepsInNFC(units[...]) { return true }
        return normalize(units[...]) == units
    }

    /// The ASCII fast path of UTS46::processUnicode on code units (UTF-16, or the UTF-8 bytes of an ASCII text): the
    /// units it maps go to `dest`. True when it reached the end of `src` (the errors are in `info`); false where the
    /// Unicode path must go on from `labelStart` and `i` (a unit above 0x7F, an "xn--" label, a disallowed character).
    /// One function for both kinds of units (S2, 2026-11-24).
    func asciiPath<Unit: FixedWidthInteger>(_ src: UnsafeBufferPointer<Unit>, _ dest: inout [Unit], _ info: inout Info, _ isLabel: Bool,
                                            _ toASCII: Bool, _ labelStart: inout Int, _ i: inout Int) -> Bool {
        // What the path maps is always the units it went over with A to Z lowercased (asciiData 1 is A to Z): written
        // in one go when it stops.
        let start = i
        let reachedEnd = asciiScan(src, &info, isLabel, toASCII, &labelStart, &i)
        dest.append(contentsOf: src[start..<i].lazy.map { $0 >= 0x41 && $0 <= 0x5A ? $0 + 0x20 : $0 })
        return reachedEnd
    }

    /// The checks of the ASCII fast path from `i` on, with no output: true when it reached the end of `src`; else `i`
    /// stops where the Unicode path must go on.
    func asciiScan<Unit: FixedWidthInteger>(_ src: UnsafeBufferPointer<Unit>, _ info: inout Info, _ isLabel: Bool,
                                            _ toASCII: Bool, _ labelStart: inout Int, _ i: inout Int) -> Bool {
        let disallowNonLDHDot = options.contains(.useSTD3Rules)
        while true {
            if i == src.count {
                if toASCII {
                    if i - labelStart > 63 { info.labelErrors |= DomainNameErrors.labelTooLong.rawValue }
                    if !isLabel && i >= 254 && (i > 254 || labelStart < i) { info.errors |= DomainNameErrors.domainNameTooLong.rawValue }
                }
                info.errors |= info.labelErrors
                return true
            }
            let c = src[i]
            if c > 0x7F { return false }
            let cData = DomainNameConverter.asciiData[Int(c)]
            if cData > 0 {
            } else if cData < 0 && disallowNonLDHDot {
                return false
            } else {
                if c == 0x2D {
                    if i == labelStart + 3 && src[i - 1] == 0x2D {
                        i += 1
                        return false
                    }
                    if i == labelStart { info.labelErrors |= DomainNameErrors.leadingHyphen.rawValue }
                    if i + 1 == src.count || src[i + 1] == 0x2E { info.labelErrors |= DomainNameErrors.trailingHyphen.rawValue }
                } else if c == 0x2E {
                    if isLabel {
                        i += 1
                        return false
                    }
                    if i == labelStart { info.labelErrors |= DomainNameErrors.emptyLabel.rawValue }
                    if toASCII && i - labelStart > 63 { info.labelErrors |= DomainNameErrors.labelTooLong.rawValue }
                    info.errors |= info.labelErrors
                    info.labelErrors = 0
                    labelStart = i + 1
                }
            }
            i += 1
        }
    }

    func process(_ text: String, isLabel: Bool, toASCII: Bool) -> DomainNameResult {
        // A text whose path is ASCII to its end: on its UTF-8 bytes, with no UTF-16 (S2, 2026-11-24); else the path
        // below from the start.
        if !text.isEmpty, let fast = text.utf8.withContiguousStorageIfAvailable({ bytes -> DomainNameResult? in
            guard !bytes.contains(where: { $0 >= 0x80 }) else { return nil }   // before anything is allocated
            var info = Info(), labelStart = 0, i = 0
            if asciiScan(bytes, &info, isLabel, toASCII, &labelStart, &i) {
                // The text with A to Z lowercased, written into the String itself: no array (S2, 2026-11-29: the array
                // and the String were 2 of the allocations that were a third of toASCII); a text with no capital is
                // the result as it is.
                let errors = DomainNameErrors(rawValue: info.errors)
                guard bytes.contains(where: { $0 >= 0x41 && $0 <= 0x5A }) else {
                    return DomainNameResult(text: text, errors: errors, isTransitionalDifferent: info.isTransDiff)
                }
                let lowered = String(unsafeUninitializedCapacity: bytes.count) { buffer in
                    for k in 0..<bytes.count { let b = bytes[k]; buffer[k] = b >= 0x41 && b <= 0x5A ? b + 0x20 : b }
                    return bytes.count
                }
                return DomainNameResult(text: lowered, errors: errors, isTransitionalDifferent: info.isTransDiff)
            }
            // An ASCII text that the ASCII path stopped in (an "xn--" label): its UTF-16 units are its bytes, at the same
            // places, so the Unicode path goes on from there (S2, 2026-11-28: the ASCII path ran again on UTF-16).
            let src = bytes.map(UInt16.init)
            var dest16: [UInt16] = []
            dest16.reserveCapacity(src.count)
            dest16.append(contentsOf: src[..<i].lazy.map { $0 >= 0x41 && $0 <= 0x5A ? $0 + 0x20 : $0 })
            return finish(src, &dest16, &info, labelStart, i, isLabel, toASCII)
        }), let fast { return fast }
        let src = utf16Units(of: text)
        var info = Info()
        var dest: [UInt16] = []
        dest.reserveCapacity(src.count)   // the ASCII path writes as many units as it reads (S2: dest grew several times)
        func result() -> DomainNameResult {
            DomainNameResult(text: string(fromUTF16: dest), errors: DomainNameErrors(rawValue: info.errors), isTransitionalDifferent: info.isTransDiff)
        }
        if src.isEmpty {
            info.errors |= DomainNameErrors.emptyLabel.rawValue
            return result()
        }
        var labelStart = 0
        var i = 0
        if src.withUnsafeBufferPointer({ asciiPath($0, &dest, &info, isLabel, toASCII, &labelStart, &i) }) { return result() }
        return finish(src, &dest, &info, labelStart, i, isLabel, toASCII)
    }

    /// The Unicode path of `process` from where the ASCII path stopped (`labelStart`, `i`), and the result.
    func finish(_ src: [UInt16], _ dest: inout [UInt16], _ info: inout Info, _ labelStart: Int, _ i: Int, _ isLabel: Bool, _ toASCII: Bool) -> DomainNameResult {
        info.errors |= info.labelErrors
        processUnicode(src, labelStart, i, isLabel, toASCII, &dest, &info)
        if info.isBiDi && info.errors & DomainNameConverter.severeErrors == 0 && (!info.isOkBiDi || (labelStart > 0 && !DomainNameConverter.isASCIIOkBiDi(dest, labelStart))) {
            info.errors |= DomainNameErrors.bidi.rawValue
        }
        return DomainNameResult(text: string(fromUTF16: dest), errors: DomainNameErrors(rawValue: info.errors), isTransitionalDifferent: info.isTransDiff)
    }

    func processUnicode(_ src: [UInt16], _ start: Int, _ mappingStart: Int, _ isLabel: Bool, _ toASCII: Bool, _ dest: inout [UInt16], _ info: inout Info) {
        var labelStart = start
        // normalizeSecondAndAppend: the first part is normalized ASCII, so normalizing the whole gives the same.
        dest = mappingStart == 0 ? normalize(src[...]) : normalize((dest + src[mappingStart...])[...])
        var doMapDevChars = toASCII ? !options.contains(.nontransitionalToASCII) : !options.contains(.nontransitionalToUnicode)
        var labelLimit = labelStart
        while labelLimit < dest.count {
            let c = dest[labelLimit]
            if c == 0x2E && !isLabel {
                let labelLength = labelLimit - labelStart
                let newLength = processLabel(&dest, labelStart, labelLength, toASCII, &info)
                info.errors |= info.labelErrors
                info.labelErrors = 0
                labelStart += newLength + 1
                labelLimit = labelStart
                continue
            } else if c < 0xDF {
            } else if c <= 0x200D && (c == 0xDF || c == 0x3C2 || c >= 0x200C) {
                info.isTransDiff = true
                if doMapDevChars {
                    mapDevChars(&dest, labelStart, labelLimit)
                    doMapDevChars = false
                    continue
                }
            } else if c & 0xF800 == 0xD800 {
                let unpaired = c & 0x400 == 0 ? labelLimit + 1 == dest.count || dest[labelLimit + 1] & 0xFC00 != 0xDC00
                                              : labelLimit == labelStart || dest[labelLimit - 1] & 0xFC00 != 0xD800
                if unpaired {
                    info.labelErrors |= DomainNameErrors.disallowed.rawValue
                    dest[labelLimit] = 0xFFFD
                }
            }
            labelLimit += 1
        }
        if labelStart == 0 || labelStart < labelLimit {
            _ = processLabel(&dest, labelStart, labelLimit - labelStart, toASCII, &info)
            info.errors |= info.labelErrors
        }
    }

    /// Transitional processing: ß to ss, ς to σ, ZWJ and ZWNJ removed, from mappingStart to the end; then normalized again.
    func mapDevChars(_ dest: inout [UInt16], _ labelStart: Int, _ mappingStart: Int) {
        var out = Array(dest[..<mappingStart])
        var changed = false
        for c in dest[mappingStart...] {
            switch c {
            case 0xDF: out += [0x73, 0x73]; changed = true
            case 0x3C2: out.append(0x3C3); changed = true
            case 0x200C, 0x200D: changed = true
            default: out.append(c)
            }
        }
        dest = out
        if changed { dest = Array(dest[..<labelStart]) + normalize(dest[labelStart...]) }
    }

    /// Returns the new length of the label in dest.
    func processLabel(_ dest: inout [UInt16], _ start: Int, _ length: Int, _ toASCII: Bool, _ info: inout Info) -> Int {
        let destLabelStart = start, destLabelLength = length
        var label = Array(dest[start..<(start + length)])
        var wasPunycode = false
        func replace(_ with: [UInt16]) -> Int {
            dest.replaceSubrange(destLabelStart..<(destLabelStart + destLabelLength), with: with)
            return with.count
        }
        if label.count >= 4 && label[0] == 0x78 && label[1] == 0x6E && label[2] == 0x2D && label[3] == 0x2D {
            if label.count == 4 || (label.count > 5 && label[label.count - 1] == 0x2D) {
                info.labelErrors |= DomainNameErrors.invalidACELabel.rawValue
                return markBadACELabel(&dest, start, length, toASCII, &info)
            }
            wasPunycode = true
            guard let decoded = Punycode.decode(label[4...]) else {
                info.labelErrors |= DomainNameErrors.punycode.rawValue
                return markBadACELabel(&dest, start, length, toASCII, &info)
            }
            let startsWithXN = decoded.count >= 4 && decoded[0] == 0x78 && decoded[1] == 0x6E && decoded[2] == 0x2D && decoded[3] == 0x2D
            if !isNormalized(decoded) || startsWithXN {
                info.labelErrors |= DomainNameErrors.invalidACELabel.rawValue
                return markBadACELabel(&dest, start, length, toASCII, &info)
            }
            label = decoded
        }
        if label.isEmpty {
            info.labelErrors |= DomainNameErrors.emptyLabel.rawValue
            return replace(label)
        }
        if label.count >= 4 && label[2] == 0x2D && label[3] == 0x2D { info.labelErrors |= DomainNameErrors.hyphen3And4.rawValue }
        if label[0] == 0x2D { info.labelErrors |= DomainNameErrors.leadingHyphen.rawValue }
        if label[label.count - 1] == 0x2D { info.labelErrors |= DomainNameErrors.trailingHyphen.rawValue }
        var oredChars: UInt16 = 0
        let disallowNonLDHDot = options.contains(.useSTD3Rules)
        for k in label.indices {
            let c = label[k]
            if c <= 0x7F {
                if c == 0x2E {
                    info.labelErrors |= DomainNameErrors.labelHasDot.rawValue
                    label[k] = 0xFFFD
                } else if disallowNonLDHDot && DomainNameConverter.asciiData[Int(c)] < 0 {
                    info.labelErrors |= DomainNameErrors.disallowed.rawValue
                    label[k] = 0xFFFD
                }
            } else {
                oredChars |= c
                if c == 0xFFFD { info.labelErrors |= DomainNameErrors.disallowed.rawValue }
            }
        }
        // A leading combining mark, after the other checks.
        let (first, firstLength) = DomainNameConverter.codePoint(label, 0)
        if data.isMark(first) {
            info.labelErrors |= DomainNameErrors.leadingCombiningMark.rawValue
            label.replaceSubrange(0..<firstLength, with: [0xFFFD])
        }
        if info.labelErrors & DomainNameConverter.severeErrors == 0 {
            if options.contains(.checkBidi) && (!info.isBiDi || info.isOkBiDi) { checkLabelBiDi(label, &info) }
            if options.contains(.checkContextJ) && oredChars & 0x200C == 0x200C && !isLabelOkContextJ(label) {
                info.labelErrors |= DomainNameErrors.contextJ.rawValue
            }
            if options.contains(.checkContextO) && oredChars >= 0xB7 { checkLabelContextO(label, &info) }
            if toASCII {
                if wasPunycode {
                    // A Punycode label without severe errors stays as it is.
                    if destLabelLength > 63 { info.labelErrors |= DomainNameErrors.labelTooLong.rawValue }
                    return destLabelLength
                } else if oredChars >= 0x80 {
                    guard let punycode = Punycode.encode(label, prefix: [0x78, 0x6E, 0x2D, 0x2D]) else {
                        info.labelErrors |= DomainNameErrors.labelTooLong.rawValue
                        return destLabelLength
                    }
                    if punycode.count > 63 { info.labelErrors |= DomainNameErrors.labelTooLong.rawValue }
                    return replace(punycode)
                } else if label.count > 63 {
                    info.labelErrors |= DomainNameErrors.labelTooLong.rawValue
                }
            }
        } else if wasPunycode {
            info.labelErrors |= DomainNameErrors.invalidACELabel.rawValue
            return markBadACELabel(&dest, destLabelStart, destLabelLength, toASCII, &info)
        }
        return replace(label)
    }

    /// An ACE label must not look valid: U+FFFD at its end if it has only LDH characters.
    func markBadACELabel(_ dest: inout [UInt16], _ start: Int, _ length: Int, _ toASCII: Bool, _ info: inout Info) -> Int {
        let disallowNonLDHDot = options.contains(.useSTD3Rules)
        var isASCII = true, onlyLDH = true
        var k = start + 4
        while k < start + length {
            let c = dest[k]
            if c <= 0x7F {
                if c == 0x2E {
                    info.labelErrors |= DomainNameErrors.labelHasDot.rawValue
                    dest[k] = 0xFFFD
                    isASCII = false
                    onlyLDH = false
                } else if DomainNameConverter.asciiData[Int(c)] < 0 {
                    onlyLDH = false
                    if disallowNonLDHDot {
                        dest[k] = 0xFFFD
                        isASCII = false
                    }
                }
            } else {
                isASCII = false
                onlyLDH = false
            }
            k += 1
        }
        if onlyLDH {
            dest.insert(0xFFFD, at: start + length)
            return length + 1
        }
        if toASCII && isASCII && length > 63 { info.labelErrors |= DomainNameErrors.labelTooLong.rawValue }
        return length
    }

    static func codePoint(_ s: [UInt16], _ i: Int) -> (UInt32, Int) {
        let c = UInt32(s[i])
        if c & 0xFC00 == 0xD800, i + 1 < s.count, s[i + 1] & 0xFC00 == 0xDC00 {
            return (0x10000 + ((c - 0xD800) << 10) + UInt32(s[i + 1] - 0xDC00), 2)
        }
        return (c, 1)
    }

    static func previousCodePoint(_ s: [UInt16], _ end: Int) -> (UInt32, Int) {
        let c = UInt32(s[end - 1])
        if c & 0xFC00 == 0xDC00, end >= 2, s[end - 2] & 0xFC00 == 0xD800 {
            return (0x10000 + ((UInt32(s[end - 2]) - 0xD800) << 10) + (c - 0xDC00), 2)
        }
        return (c, 1)
    }

    // The bidi classes as ICU4C's masks (U_MASK of UCharDirection).
    static let L: UInt32 = 1 << 0, R: UInt32 = 1 << 1, EN: UInt32 = 1 << 2, ES: UInt32 = 1 << 3, ET: UInt32 = 1 << 4, AN: UInt32 = 1 << 5
    static let CS: UInt32 = 1 << 6, ON: UInt32 = 1 << 10, AL: UInt32 = 1 << 13, NSM: UInt32 = 1 << 17, BN: UInt32 = 1 << 18
    static let rAL = R | AL, lRAL = L | R | AL, rALAN = R | AL | AN, enAN = EN | AN, rALENAN = R | AL | EN | AN, lEN = L | EN
    static let esCSETONBNNSM = ES | CS | ET | ON | BN | NSM

    func checkLabelBiDi(_ label: [UInt16], _ info: inout Info) {
        var (c, i) = DomainNameConverter.codePoint(label, 0)
        let firstMask: UInt32 = 1 << data.direction(c)
        if firstMask & ~DomainNameConverter.lRAL != 0 { info.isOkBiDi = false }
        var lastMask: UInt32
        var end = label.count
        while true {
            if i >= end {
                lastMask = firstMask
                break
            }
            let (d, n) = DomainNameConverter.previousCodePoint(label, end)
            end -= n
            c = d
            let direction = data.direction(c)
            if direction != 17 {
                lastMask = 1 << direction
                break
            }
        }
        if firstMask & DomainNameConverter.L != 0 ? lastMask & ~DomainNameConverter.lEN != 0 : lastMask & ~DomainNameConverter.rALENAN != 0 { info.isOkBiDi = false }
        var mask = firstMask | lastMask
        while i < end {
            let (d, n) = DomainNameConverter.codePoint(label, i)
            i += n
            mask |= 1 << data.direction(d)
        }
        if firstMask & DomainNameConverter.L != 0 {
            if mask & ~(DomainNameConverter.lEN | DomainNameConverter.esCSETONBNNSM) != 0 { info.isOkBiDi = false }
        } else {
            if mask & ~(DomainNameConverter.rAL | DomainNameConverter.enAN | DomainNameConverter.esCSETONBNNSM) != 0 { info.isOkBiDi = false }
            if mask & DomainNameConverter.enAN == DomainNameConverter.enAN { info.isOkBiDi = false }
        }
        if mask & DomainNameConverter.rALAN != 0 { info.isBiDi = true }
    }

    static func isASCIIOkBiDi(_ s: [UInt16], _ length: Int) -> Bool {
        var labelStart = 0
        for i in 0..<length {
            var c = s[i]
            if c == 0x2E {
                if i > labelStart {
                    c = s[i - 1]
                    if !(0x61...0x7A).contains(c) && !(0x30...0x39).contains(c) { return false }
                }
                labelStart = i + 1
            } else if i == labelStart {
                if !(0x61...0x7A).contains(c) { return false }
            } else if c <= 0x20 && (c >= 0x1C || (9...0xD).contains(c)) {
                return false
            }
        }
        return true
    }

    // ICU4C's UJoiningType: 1 join causing, 2 dual, 3 left, 4 right, 5 transparent.
    func isLabelOkContextJ(_ label: [UInt16]) -> Bool {
        for i in label.indices {
            if label[i] == 0x200C {
                if i == 0 { return false }
                var j = i
                var (c, n) = DomainNameConverter.previousCodePoint(label, j)
                j -= n
                if data.isVirama(c) { continue }
                while true {
                    let type = data.joiningType(c)
                    if type == 5 {
                        if j == 0 { return false }
                        (c, n) = DomainNameConverter.previousCodePoint(label, j)
                        j -= n
                    } else if type == 3 || type == 2 {
                        break
                    } else {
                        return false
                    }
                }
                j = i + 1
                while true {
                    if j == label.count { return false }
                    let (d, m) = DomainNameConverter.codePoint(label, j)
                    j += m
                    let type = data.joiningType(d)
                    if type == 5 {
                    } else if type == 4 || type == 2 {
                        break
                    } else {
                        return false
                    }
                }
            } else if label[i] == 0x200D {
                if i == 0 { return false }
                let (c, _) = DomainNameConverter.previousCodePoint(label, i)
                if !data.isVirama(c) { return false }
            }
        }
        return true
    }

    func checkLabelContextO(_ label: [UInt16], _ info: inout Info) {
        let labelEnd = label.count - 1
        var arabicDigits = 0
        var i = 0
        while i <= labelEnd {
            let c = UInt32(label[i])
            if c < 0xB7 {
            } else if c <= 0x6F9 {
                if c == 0xB7 {
                    if !(0 < i && label[i - 1] == 0x6C && i < labelEnd && label[i + 1] == 0x6C) { info.labelErrors |= DomainNameErrors.contextOPunctuation.rawValue }
                } else if c == 0x375 {
                    var greek = false
                    if i < labelEnd { greek = data.scriptGroup(DomainNameConverter.codePoint(label, i + 1).0) == 1 }
                    if !greek { info.labelErrors |= DomainNameErrors.contextOPunctuation.rawValue }
                } else if c == 0x5F3 || c == 0x5F4 {
                    var hebrew = false
                    if 0 < i { hebrew = data.scriptGroup(DomainNameConverter.previousCodePoint(label, i).0) == 2 }
                    if !hebrew { info.labelErrors |= DomainNameErrors.contextOPunctuation.rawValue }
                } else if 0x660 <= c {
                    if c <= 0x669 {
                        if arabicDigits > 0 { info.labelErrors |= DomainNameErrors.contextODigits.rawValue }
                        arabicDigits = -1
                    } else if 0x6F0 <= c {
                        if arabicDigits < 0 { info.labelErrors |= DomainNameErrors.contextODigits.rawValue }
                        arabicDigits = 1
                    }
                }
            } else if c == 0x30FB {
                var j = 0
                while true {
                    if j > labelEnd {
                        info.labelErrors |= DomainNameErrors.contextOPunctuation.rawValue
                        break
                    }
                    let (d, n) = DomainNameConverter.codePoint(label, j)
                    j += n
                    if data.scriptGroup(d) == 3 { break }
                }
            }
            i += 1
        }
    }
}

/// Punycode (RFC 3492), as ICU4C's punycode.cpp, on UTF-16 code units.
enum Punycode {
    static let base = 36, tMin = 1, tMax = 26, skew = 38, damp = 700, initialBias = 72, initialN = 0x80

    static func adaptBias(_ delta: Int, _ length: Int, _ firstTime: Bool) -> Int {
        var delta = firstTime ? delta / damp : delta / 2
        delta += delta / length
        var count = 0
        while delta > ((base - tMin) * tMax) / 2 {
            delta /= base - tMin
            count += base
        }
        return count + ((base - tMin + 1) * delta) / (delta + skew)
    }

    static func digitToBasic(_ digit: Int) -> UInt16 { digit < 26 ? UInt16(0x61 + digit) : UInt16(0x30 - 26 + digit) }

    static func decodeDigit(_ c: UInt16) -> Int {
        switch c {
        case 0x30...0x39: return Int(c) - 0x30 + 26
        case 0x41...0x5A: return Int(c) - 0x41
        case 0x61...0x7A: return Int(c) - 0x61
        default: return -1
        }
    }

    /// nil for an error (ICU4C's U_INPUT_TOO_LONG_ERROR, U_INVALID_CHAR_FOUND, U_INTERNAL_PROGRAM_ERROR).
    /// `prefix` is written before the Punycode ("xn--"), into the same array (S2, 2026-11-29: the prefix was joined to
    /// the result in a second array).
    static func encode(_ src: [UInt16], prefix: [UInt16] = []) -> [UInt16]? {
        guard src.count <= 1000 else { return nil }
        // The label's code points in temporary memory (S2, 2026-11-29: an array of them was made for each label).
        return withUnsafeTemporaryAllocation(of: Int.self, capacity: max(1, src.count)) { codePoints -> [UInt16]? in
            var count = 0
            var dest: [UInt16] = prefix
            // Reserved (S2, 2026-11-24): its Punycode (about twice the units of a label).
            dest.reserveCapacity(prefix.count + 2 * src.count + 1)
            var j = 0
            while j < src.count {
                let c = src[j]
                if c < 0x80 {
                    codePoints[count] = 0
                    dest.append(c)
                } else if c & 0xF800 != 0xD800 {
                    codePoints[count] = Int(c)
                } else if c & 0x400 == 0, j + 1 < src.count, src[j + 1] & 0xFC00 == 0xDC00 {
                    codePoints[count] = 0x10000 + ((Int(c) - 0xD800) << 10) + (Int(src[j + 1]) - 0xDC00)
                    j += 1
                } else {
                    return nil
                }
                count += 1
                j += 1
            }
            let all = UnsafeBufferPointer(rebasing: codePoints[..<count])
            let basicLength = dest.count - prefix.count
            if basicLength > 0 { dest.append(0x2D) }
            var n = initialN, delta = 0, bias = initialBias
            var handled = basicLength
            while handled < count {
                var m = 0x7FFFFFFF
                for q in all where n <= q && q < m { m = q }
                if m - n > (0x7FFFFFFF - handled - delta) / (handled + 1) { return nil }
                delta += (m - n) * (handled + 1)
                n = m
                for q0 in all {
                    if q0 < n {
                        delta += 1
                    } else if q0 == n {
                        var q = delta
                        var k = base
                        while true {
                            var t = k - bias
                            if t < tMin { t = tMin } else if k >= bias + tMax { t = tMax }
                            if q < t { break }
                            dest.append(digitToBasic(t + (q - t) % (base - t)))
                            q = (q - t) / (base - t)
                            k += base
                        }
                        dest.append(digitToBasic(q))
                        bias = adaptBias(delta, handled + 1, handled == basicLength)
                        delta = 0
                        handled += 1
                    }
                }
                delta += 1
                n += 1
            }
            return dest
        }
    }

    /// nil for an error.
    static func decode(_ slice: ArraySlice<UInt16>) -> [UInt16]? {
        guard slice.count <= 2000 else { return nil }
        // The slice's units from 0 (S2, 2026-11-28: no copy of the label).
        return slice.withUnsafeBufferPointer { src -> [UInt16]? in decode(src) }
    }

    static func decode(_ src: UnsafeBufferPointer<UInt16>) -> [UInt16]? {
        var j = src.count
        while j > 0 {
            j -= 1
            if src[j] == 0x2D { break }
        }
        let basicLength = j
        // The code points in a buffer on the stack, inserted with a move of the ones after (S2, 2026-11-29: an [Int] and
        // its insert were about 7% of toUnicode). At most one code point for each unit of the label: the basic ones are
        // before the last "-", and each inserted one takes at least one unit after it.
        return withUnsafeTemporaryAllocation(of: UInt32.self, capacity: max(src.count, 1)) { output -> [UInt16]? in
            guard let base0 = output.baseAddress else { return nil }
            var count = 0
            for k in 0..<basicLength {
                guard src[k] < 0x80 else { return nil }
                output[count] = UInt32(src[k])
                count += 1
            }
            var n = initialN, i = 0, bias = initialBias
            var at = basicLength > 0 ? basicLength + 1 : 0
            while at < src.count {
                let oldi = i
                var w = 1
                var k = base
                while true {
                    guard at < src.count else { return nil }
                    let digit = decodeDigit(src[at])
                    at += 1
                    guard digit >= 0, digit <= (0x7FFFFFFF - i) / w else { return nil }
                    i += digit * w
                    var t = k - bias
                    if t < tMin { t = tMin } else if k >= bias + tMax { t = tMax }
                    if digit < t { break }
                    guard w <= 0x7FFFFFFF / (base - t) else { return nil }
                    w *= base - t
                    k += base
                }
                let newCount = count + 1
                bias = adaptBias(i - oldi, newCount, oldi == 0)
                guard i / newCount <= 0x7FFFFFFF - n else { return nil }
                n += i / newCount
                i %= newCount
                guard n <= 0x10FFFF, !(0xD800...0xDFFF).contains(n), count < output.count else { return nil }
                // The regions overlap: update(from:count:) moves as memmove does.
                (base0 + i + 1).update(from: base0 + i, count: count - i)
                output[i] = UInt32(n)
                count = newCount
                i += 1
            }
            var units: [UInt16] = []
            units.reserveCapacity(2 * count)
            for c in output[..<count] {
                if c < 0x10000 { units.append(UInt16(c)) } else {
                    units.append(UInt16(0xD800 + ((c - 0x10000) >> 10)))
                    units.append(UInt16(0xDC00 + ((c - 0x10000) & 0x3FF)))
                }
            }
            return units
        }
    }
}

extension IDNAData {
    /// A converter over this data, with `.default` options unless others are given.
    @usableFromInline
    package func converter(options: DomainNameConverter.Options = .default) -> DomainNameConverter {
        let table = TableReader(table: self.idna, locales: self.locales, kind: 33, name: "idna")
        guard let root = table.locales.locale("und".utf8), let reference = table.reference(locale: root, key: 0) else { preconditionFailure("no idna data") }
        let nfc = CanonicalNormalization(table: self.normalization, locales: self.locales).composingNormalizer()
        return DomainNameConverter(data: IDNAProperties(table.largeValue(reference)), nfc: nfc, options: options)
    }
}

// One form of each initializer (decision 112). The data does not depend on the locale.

extension DomainNameConverter {
    /// A converter, with `.default` options unless others are given (the WHATWG URL Standard's processing).
    @_alwaysEmitIntoClient
    public init(options: Options = .default) { self = IDNAData.tables.converter(options: options) }
}
