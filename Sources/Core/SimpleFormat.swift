// The simple formatter of ICU: "{0} ({2}: {1})" with the values in the places (SimpleFormatter of ICU4C), with the quotes
// of ICU ('{' and '' ). In the core: numbers, units, dates and names all use it.

/// The text of `format` with `values` in the places {0}, {1}, ...
@usableFromInline
package func icuSimpleFormat(_ format: String, _ values: [String]) -> String {
    // The marks "{", "}", "'" and the digits are found in the UTF-8 of the format; the runs between them are appended
    // as substrings, and the values as strings (S2, 2026-11-24: it was an array of the format's scalars, appended one at
    // a time). The marks are ASCII, which UTF-8 never has inside another character: the runs end at character
    // boundaries, and the steps are those of the scalars.
    let bytes = format.utf8
    var out = ""
    var i = bytes.startIndex, run = i, quoted = false
    func byte(_ k: Int) -> UInt8? {
        guard let at = bytes.index(i, offsetBy: k, limitedBy: bytes.endIndex), at < bytes.endIndex else { return nil }
        return bytes[at]
    }
    func cut(_ skip: Int, _ insert: String?) {
        if run < i { out += format[run..<i] }
        if let insert { out += insert }
        i = bytes.index(i, offsetBy: skip)
        run = i
    }
    while i < bytes.endIndex {
        let b = bytes[i], next = byte(1)
        if quoted {
            if b == 0x27 {
                cut(1, nil)
                quoted = false
            } else {
                bytes.formIndex(after: &i)
            }
        } else if b == 0x27, next == 0x27 {
            cut(2, "'")
        } else if b == 0x27, next == 0x7B || next == 0x7D {
            cut(1, nil)
            quoted = true
        } else if b == 0x7B, byte(2) == 0x7D, let digit = next, digit >= 48, digit <= 57, Int(digit) - 48 < values.count {
            cut(3, values[Int(digit) - 48])
        } else {
            bytes.formIndex(after: &i)
        }
    }
    if run < i { out += format[run..<i] }
    return out
}
