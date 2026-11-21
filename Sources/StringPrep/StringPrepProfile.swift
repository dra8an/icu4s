// StringPrep (RFC 3454), ported from ICU4C 80's common/usprep.cpp (decision 141): the profiles of ICU4C (nameprep,
// NFS4, iSCSI, XMPP nodeprep and resourceprep, MIB, SASLprep, trace, LDAP) as data (the kinds stringprep/<file>), the
// mapping, ICU4C's filtered NFKC (only the code points of Unicode 3.2 are normalized), the prohibited code points and the
// bidi check. The public API is a draft for the user's review (Docs: "New components 2026-11-21").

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

/// An error of StringPrep (ICU4C's U_STRINGPREP_... errors), with the offset in UTF-16 code units.
public enum StringPrepError: Error, Sendable, Hashable {
    case unassigned(offset: Int)
    case prohibited(offset: Int)
    case bidi(offset: Int)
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
    public func prepare(_ text: String, allowUnassigned: Bool = false) throws -> String {
        // usprep_map.
        var mapped: [UInt16] = []
        var at = 0
        for scalar in text.unicodeScalars {
            let c = scalar.value
            let value = trie.value(c)
            let type = value & 3
            let length = scalar.utf16.count
            defer { at += length }
            if type == 1 && !allowUnassigned { throw StringPrepError.unassigned(offset: at) }
            if type == 3 {
                var units: [UInt32] = []
                trie.appendUnits(Int(value >> 8), Int((value >> 3) & 0x1F), to: &units)
                for u in units { mapped += Unicode.Scalar(u).map { Array(String($0).utf16) } ?? [UInt16(u)] }
                continue
            }
            mapped += scalar.utf16
        }
        // The filtered NFKC: spans of code points of Unicode 3.2 are normalized, the others stay (FilteredNormalizer2).
        var normalized: [UInt16]
        if flags & 1 != 0 {
            normalized = []
            var span = String.UnicodeScalarView(), inside: Bool? = nil
            func flush() {
                if inside == true { normalized += nfkc.normalize(String(span)).utf16 } else { normalized += String(span).utf16 }
                span = String.UnicodeScalarView()
            }
            for scalar in String(decoding: mapped, as: UTF16.self).unicodeScalars {
                let member = unicode32.contains(scalar.value)
                if inside != nil && member != inside { flush() }
                inside = member
                span.append(scalar)
            }
            flush()
        } else {
            normalized = mapped
        }
        // The prohibited code points and the bidi check (RFC 3454 section 6).
        var firstDirection = -1, direction = -1, leftToRight = false, rightToLeft = false, rtlPosition = -1, ltrPosition = -1
        var index = 0
        let result = String(decoding: normalized, as: UTF16.self)
        for scalar in result.unicodeScalars {
            let c = scalar.value
            index += scalar.utf16.count
            let value = trie.value(c)
            if value & 3 == 2 || (value & 3 == 3 && value & 4 != 0) { throw StringPrepError.prohibited(offset: index - scalar.utf16.count) }
            if flags & 2 != 0 {
                direction = bidi.value(c)
                if firstDirection < 0 { firstDirection = direction }
                if direction == 0 { leftToRight = true; ltrPosition = index - 1 }
                if direction == 1 || direction == 13 { rightToLeft = true; rtlPosition = index - 1 }
            }
        }
        if flags & 2 != 0 {
            if leftToRight && rightToLeft { throw StringPrepError.bidi(offset: max(rtlPosition, ltrPosition)) }
            if rightToLeft && !((firstDirection == 1 || firstDirection == 13) && (direction == 1 || direction == 13)) {
                throw StringPrepError.bidi(offset: rtlPosition)
            }
        }
        return result
    }
}
