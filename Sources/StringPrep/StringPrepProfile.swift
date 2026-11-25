// StringPrep (RFC 3454), ported from ICU4C 80's common/usprep.cpp (decision 141): the profiles of ICU4C (nameprep,
// NFS4, iSCSI, XMPP nodeprep and resourceprep, MIB, SASLprep, trace, LDAP) as data (the kinds stringprep/<file>), the
// mapping, ICU4C's filtered NFKC (only the code points of Unicode 3.2 are normalized), the prohibited code points and the
// bidi check. The API was a draft of the unattended run, reviewed with the user on 2026-11-23: errors with the character
// that fails, not ICU4C's offsets (decision 158).

import Core
import Normalization
import UnicodeProperties

/// The bytes of the root value of a kind.
func rootBytes(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String) -> UnsafeRawBufferPointer {
    let reader = TableReader(table: table, locales: locales, kind: kind, name: name)
    guard let root = reader.locales.locale("und".utf8), let reference = reader.reference(locale: root, key: 0) else {
        preconditionFailure("the data has no \(name)")
    }
    return reader.largeValue(reference)
}

// Decision 158.
/// An error of StringPrep (ICU4C's U_STRINGPREP_... errors), with the character that fails.
public enum StringPrepError: Error, Sendable, Hashable {
    /// A character not assigned in Unicode 3.2 (without `allowUnassigned`).
    case unassigned(Unicode.Scalar)
    /// A character that the profile prohibits, after its mapping and normalization: the character of the prepared text.
    case prohibited(Unicode.Scalar)
    /// The bidi rule of RFC 3454 section 6: the text has right-to-left and left-to-right characters, or a right-to-left
    /// text does not start and end with a right-to-left character.
    case bidi
}

/// The error with ICU4C's offset in UTF-16 code units, for the comparison with ICU4C: in the given text for an
/// unassigned character, in the text after mapping and normalization for the others (which the caller does not see,
/// so the public error has the character).
package struct StringPrepFailure: Error {
    package let error: StringPrepError
    package let offset: Int
}

/// A StringPrep profile (ICU4C's UStringPrepProfile).
public struct StringPrepProfile: @unchecked Sendable {
    let flags: UInt32
    let trie: CompactTrie
    let unicode32: CodePointSet
    let bidi: CodePointMap
    let nfkc: ComposingNormalizer

    init(profile: UnsafePointer<UInt8>, unicode32: UnsafePointer<UInt8>, bidi: UnsafePointer<UInt8>, canonical: UnsafePointer<UInt8>,
                 compat: UnsafePointer<UInt8>, locales: UnsafePointer<UInt8>, kind: Int, name: String) {
        let bytes = rootBytes(profile, locales, kind: kind, name: name)
        flags = UInt32(littleEndian: bytes.loadUnaligned(as: UInt32.self))
        trie = CompactTrie(UnsafeRawBufferPointer(rebasing: bytes[4...]))
        self.unicode32 = CodePointSet(unicode32, locales, kind: 50, name: "stringprep/unicode32", property: -1)
        self.bidi = CodePointMap(bidi, locales, kind: 176, name: "properties/bc", property: 0x1000)
        nfkc = CompatibilityNormalization(canonical: canonical, compat: compat, locales: locales).composingNormalizer()
    }

    /// usprep_prepare: the prepared text, or the error. allowUnassigned: ICU4C's USPREP_ALLOW_UNASSIGNED.
    public func prepare(_ text: String, allowUnassigned: Bool = false) throws(StringPrepError) -> String {
        do {
            return try prepareReportingOffset(text, allowUnassigned: allowUnassigned)
        } catch {
            throw error.error
        }
    }

    /// The same, with ICU4C's offset in the error.
    package func prepareReportingOffset(_ text: String, allowUnassigned: Bool = false) throws(StringPrepFailure) -> String {
        // usprep_map.
        // The mapped code points, then the String in one pass (S2, 2026-11-24: UTF-16, with arrays for each mapping).
        var mapped: [UInt32] = []
        mapped.reserveCapacity(text.utf8.count)
        var at = 0
        for scalar in text.unicodeScalars {
            let c = scalar.value
            let value = trie.value(c)
            let type = value & 3
            let length = scalar.utf16.count
            defer { at += length }
            if type == 1 && !allowUnassigned { throw StringPrepFailure(error: .unassigned(scalar), offset: at) }
            if type == 3 {
                let first = mapped.count
                trie.appendUnits(Int(value >> 8), Int((value >> 3) & 0x1F), to: &mapped)
                // A code point that is not a scalar (a surrogate) is U+FFFD in the String, as its UTF-16 unit was.
                for k in first..<mapped.count where Unicode.Scalar(mapped[k]) == nil { mapped[k] = 0xFFFD }
                continue
            }
            mapped.append(c)
        }
        // The filtered NFKC: spans of code points of Unicode 3.2 are normalized, the others stay (FilteredNormalizer2).
        // A text that is all of Unicode 3.2 (as most are) is one span: normalized at once (S2, 2026-11-24: the spans were
        // built one scalar at a time and the text went through UTF-16 and back).
        let mappedText = string(fromScalars: mapped)
        let result: String
        if flags & 1 == 0 {
            result = mappedText
        } else if mapped.allSatisfy({ unicode32.contains($0) }) {
            result = nfkc.normalize(mappedText)
        } else {
            var normalized: [UInt16] = []
            var span = String.UnicodeScalarView(), inside: Bool? = nil
            func flush() {
                if inside == true { normalized += nfkc.normalize(String(span)).utf16 } else { normalized += String(span).utf16 }
                span = String.UnicodeScalarView()
            }
            for scalar in mappedText.unicodeScalars {
                let member = unicode32.contains(scalar.value)
                if inside != nil && member != inside { flush() }
                inside = member
                span.append(scalar)
            }
            flush()
            result = string(fromUTF16: normalized)
        }
        // The prohibited code points and the bidi check (RFC 3454 section 6).
        var firstDirection = -1, direction = -1, leftToRight = false, rightToLeft = false, rtlPosition = -1, ltrPosition = -1
        var index = 0
        for scalar in result.unicodeScalars {
            let c = scalar.value
            index += scalar.utf16.count
            let value = trie.value(c)
            if value & 3 == 2 || (value & 3 == 3 && value & 4 != 0) { throw StringPrepFailure(error: .prohibited(scalar), offset: index - scalar.utf16.count) }
            if flags & 2 != 0 {
                direction = bidi.value(c)
                if firstDirection < 0 { firstDirection = direction }
                if direction == 0 { leftToRight = true; ltrPosition = index - 1 }
                if direction == 1 || direction == 13 { rightToLeft = true; rtlPosition = index - 1 }
            }
        }
        if flags & 2 != 0 {
            if leftToRight && rightToLeft { throw StringPrepFailure(error: .bidi, offset: max(rtlPosition, ltrPosition)) }
            if rightToLeft && !((firstDirection == 1 || firstDirection == 13) && (direction == 1 || direction == 13)) {
                throw StringPrepFailure(error: .bidi, offset: rtlPosition)
            }
        }
        return result
    }
}
