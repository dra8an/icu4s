// Reading and writing the UTF-8 of a Swift String fast (S2, 2026-11-24): its bytes are always valid UTF-8, so a code point is read
// from its lead byte with no checks; and its UTF-16 units into an array with one pass over the bytes (String's UTF16View
// transcodes one unit at a time). All are emitted into the modules that call them (@_alwaysEmitIntoClient): a package
// function of Core would be kept in every app (swiftc marks package symbols "no dead strip"; +3.6 KB in each).

/// The code point of the valid UTF-8 at `i`, and the number of its bytes.
@_alwaysEmitIntoClient @inline(__always)
package func decodeValidUTF8(_ bytes: UnsafeBufferPointer<UInt8>, _ i: Int) -> (codePoint: UInt32, length: Int) {
    let b = bytes[i]
    if b < 0x80 { return (UInt32(b), 1) }
    if b < 0xE0 { return (UInt32(b & 0x1F) << 6 | UInt32(bytes[i + 1] & 0x3F), 2) }
    if b < 0xF0 { return (UInt32(b & 0x0F) << 12 | UInt32(bytes[i + 1] & 0x3F) << 6 | UInt32(bytes[i + 2] & 0x3F), 3) }
    return (UInt32(b & 0x07) << 18 | UInt32(bytes[i + 1] & 0x3F) << 12 | UInt32(bytes[i + 2] & 0x3F) << 6 | UInt32(bytes[i + 3] & 0x3F), 4)
}

/// The UTF-16 code units of a text (as `Array(text.utf16)`), read from its UTF-8 in one pass when the UTF-8 is
/// contiguous (a native string).
@_alwaysEmitIntoClient
package func utf16Units(of text: String) -> [UInt16] {
    let fast = text.utf8.withContiguousStorageIfAvailable { bytes -> [UInt16] in
        // An empty array with reserved capacity, then appends: the array's type is found through a cache. The
        // initializers that make an array of a given count (Array(unsafeUninitializedCapacity:), Array(repeating:count:))
        // looked up the prespecialized type of the stdlib on every call, about 40 ns (S2, 2026-11-24).
        var units: [UInt16] = []
        units.reserveCapacity(bytes.count)
        var i = 0
        while i < bytes.count {
            let b = bytes[i]
            if b < 0x80 {
                units.append(UInt16(b))
                i += 1
                continue
            }
            let (c, length) = decodeValidUTF8(bytes, i)
            if c < 0x10000 {
                units.append(UInt16(c))
            } else {
                units.append(UInt16(0xD7C0 + (c >> 10)))
                units.append(UInt16(0xDC00 | (c & 0x3FF)))
            }
            i += length
        }
        return units
    }
    return fast ?? Array(text.utf16)
}

/// Writes the UTF-8 of a code point at `n`; returns the offset after it.
@_alwaysEmitIntoClient @inline(__always)
package func encodeUTF8(_ c: UInt32, _ out: UnsafeMutablePointer<UInt8>, _ n: Int) -> Int {
    if c < 0x80 {
        out[n] = UInt8(c)
        return n + 1
    } else if c < 0x800 {
        out[n] = UInt8(0xC0 | c >> 6); out[n + 1] = UInt8(0x80 | c & 0x3F)
        return n + 2
    } else if c < 0x10000 {
        out[n] = UInt8(0xE0 | c >> 12); out[n + 1] = UInt8(0x80 | (c >> 6) & 0x3F); out[n + 2] = UInt8(0x80 | c & 0x3F)
        return n + 3
    }
    out[n] = UInt8(0xF0 | c >> 18); out[n + 1] = UInt8(0x80 | (c >> 12) & 0x3F)
    out[n + 2] = UInt8(0x80 | (c >> 6) & 0x3F); out[n + 3] = UInt8(0x80 | c & 0x3F)
    return n + 4
}

/// A String of UTF-16 code units (as `String(decoding: units, as: UTF16.self)`: a surrogate alone becomes U+FFFD), made
/// by writing its UTF-8 in one pass (the generic initializer takes a slow path; S2, 2026-11-24). A unit takes at most 3
/// bytes of UTF-8 (a pair: 4 bytes for 2 units).
@_alwaysEmitIntoClient
package func string(fromUTF16 units: [UInt16]) -> String {
    String(unsafeUninitializedCapacity: 3 * units.count) { buffer in
        var i = 0, n = 0
        while i < units.count {
            let u = UInt32(units[i])
            i += 1
            if u < 0x80 {
                buffer[n] = UInt8(u)
                n += 1
                continue
            }
            var c = u
            if u & 0xF800 == 0xD800 {
                if u <= 0xDBFF && i < units.count && units[i] & 0xFC00 == 0xDC00 {
                    c = 0x10000 + ((u - 0xD800) << 10) + (UInt32(units[i]) - 0xDC00)
                    i += 1
                } else {
                    c = 0xFFFD
                }
            }
            n = encodeUTF8(c, buffer.baseAddress!, n)
        }
        return n
    }
}

/// A String of code points (each a valid scalar), written as UTF-8 in one pass (appending to a UnicodeScalarView one
/// scalar at a time is slow; S2, 2026-11-24).
@_alwaysEmitIntoClient
package func string(fromScalars values: [UInt32]) -> String {
    String(unsafeUninitializedCapacity: 4 * values.count) { buffer in
        var n = 0
        for c in values { n = encodeUTF8(c, buffer.baseAddress!, n) }
        return n
    }
}
