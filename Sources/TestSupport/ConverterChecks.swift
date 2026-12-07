// Parts of ICU4C's converter API that only the checks use (overnight T24, decision 224): here, so that no app carries
// them (package code is kept in every app that links its module). ucnv_getNextUChar (832 bytes in a converter app) and
// the checked setters ucnv_setSubstChars and ucnv_setSubstString (1.3 KB), whose API is Converter.with(...).

import Converters
import Core

extension ToUnicodeConversion {
    /// ucnv_getNextUChar: the next code point of `source` from `position`, which moves past its bytes. All of the
    /// input is there (ICU4C converts with flush). nil and no error: no more input (U_INDEX_OUTOFBOUNDS_ERROR);
    /// nil and an error: the error that the callback left (with "stop").
    package mutating func nextCodePoint(_ source: [UInt8], _ position: inout Int) -> (UInt32?, ConversionError?) {
        if let first = overflow.first {
            if first & 0xFC00 == 0xD800, overflow.count > 1, overflow[1] & 0xFC00 == 0xDC00 {
                let c = (UInt32(first) << 10) + UInt32(overflow[1]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                overflow.removeFirst(2)
                return (c, nil)
            }
            overflow.removeFirst()
            // A lead surrogate that is the last of the overflow: ICU4C reads on for its trail.
            guard first & 0xFC00 == 0xD800, overflow.isEmpty, position < source.count else { return (UInt32(first), nil) }
            let (units, error) = nextUnits(source, &position)
            if let error { return (UInt32(first), error) }
            if let trail = units.first, trail & 0xFC00 == 0xDC00 {
                overflow = Array(units.dropFirst())
                return ((UInt32(first) << 10) + UInt32(trail) - ((0xD800 << 10) + 0xDC00 - 0x10000), nil)
            }
            overflow = units
            return (UInt32(first), nil)
        }
        let (units, error) = nextUnits(source, &position)
        if let error {
            // ICU4C reads on for the trail of a lead surrogate that came out; with an error there, the lead is gone.
            overflow = units.first.map { $0 & 0xFC00 == 0xD800 } == true ? [] : units
            return (nil, error)
        }
        guard !units.isEmpty else { return (nil, nil) }
        var c = UInt32(units[0])
        var rest = units.dropFirst()
        if c & 0xFC00 == 0xD800, let trail = rest.first, trail & 0xFC00 == 0xDC00 {
            c = (c << 10) + UInt32(trail) - ((0xD800 << 10) + 0xDC00 - 0x10000)
            rest = rest.dropFirst()
        }
        overflow = Array(rest)
        return (c, nil)
    }

    /// The output of the shortest piece of the input from `position` that gives some (a lead surrogate only with what
    /// follows it, or at the end), or an error, on a copy of the state that then becomes the state.
    mutating func nextUnits(_ source: [UInt8], _ position: inout Int) -> ([UInt16], ConversionError?) {
        var end = position
        while true {
            end = end < source.count ? end + 1 : end
            var copy = self
            copy.stopAfterOutput = true
            var out = UnicodeOutput(keepsOffsets: false)
            let (error, consumed) = copy.convert(Array(source[position..<end]), flush: end == source.count, into: &out)
            copy.stopAfterOutput = false
            let units = out.units
            if error != nil || (!units.isEmpty && (units[0] & 0xFC00 != 0xD800 || units.count > 1 || end == source.count)) {
                self = copy
                position += consumed
                return (units, error)
            }
            if end == source.count {
                self = copy
                position = end
                return ([], nil)
            }
        }
    }
}

extension Converter {
    /// ucnv_setSubstChars: the converter with these substitution bytes, if there are at least minCharSize and at most
    /// maxCharSize of them (else ICU4C gives U_ILLEGAL_ARGUMENT_ERROR, here nil). A substitution text is cleared. (The
    /// API is `with(substitute:)`; this is ICU4C's checked form, for the ported tests.)
    package func settingSubstituteChars(_ bytes: [UInt8]) -> Converter? {
        guard (minCharSize...maxCharSize).contains(bytes.count) else { return nil }
        return with(substitute: bytes)
    }

    /// ucnv_setSubstString: the converter with the substitution as a text. It must convert with no error, to at most 32
    /// bytes (else nil). A stateful converter (ISO-2022, HZ, EBCDIC_STATEFUL) keeps the text and converts it at each
    /// substitution; any other keeps the bytes, which substituteChars then gives.
    package func settingSubstituteString(_ text: String) -> Converter? {
        guard let bytes = try? with(fromUnicode: .stop).encodeUnits(Array(text.utf16)), bytes.count <= 32 else { return nil }
        return [.iso2022, .hz, .ebcdicStateful].contains(type) ? with(substituteText: text) : with(substitute: bytes)
    }
}
