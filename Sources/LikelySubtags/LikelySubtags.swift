// The likely region of a language (CLDR's likely subtags; overnight T5, decision 202): for the week and the hour cycle of
// an identifier with no region that the data does not have ("dv" is MV, "und-Hira" JP, "en-Shaw" GB), as ICU4C's
// addLikelySubtags gives it. The data is key 1 of the kind regions/preferences (DataBuild/kind_region_preferences.py),
// which only an app whose configuration asks for it gets ({"keys": {"likely-subtags": ["on"]}}). The date modules reach
// this code through a hook that the app's data defines (as RuleNumbers, decision 91), so that only an app that lists the
// product LikelySubtags and asks for the data links it.

/// The likely region of a locale identifier ("dv", "und-Hira", "en_Shaw", "und-u-rg-zzzzzz"), packed: its 2 or 3 ASCII
/// bytes, the first in the lowest 8 bits ("JP" is 0x504A); 0 when there is none. `table`: key 1 of regions/preferences.
/// The order of UTS #35: the language and the script, the language, "und" and the script, "und" (en-Latn-US); a
/// language that CLDR does not know has none.
@_cdecl("icu4s_likely_region")
@_spi(DataHooks) public func icu4sLikelyRegion(_ table: UnsafePointer<UInt8>, _ identifier: UnsafePointer<CChar>) -> Int32 {
    func u8(_ at: Int) -> Int { Int(table[at]) }
    func u16(_ at: Int) -> Int { Int(table[at]) | Int(table[at + 1]) << 8 }
    func u64(_ at: Int) -> UInt64 { (0..<8).reduce(0) { $0 | UInt64(table[at + $1]) << UInt64(8 * $1) } }
    let regionCount = u16(0), undAt = 2 + 3 * regionCount
    let twoAt = undAt + 2, bitsAt = twoAt + 676, countsAt = bitsAt + 275 * 8, threeAt = countsAt + 275 * 2
    let recordsAt = threeAt + u16(countsAt + 2 * 274) + u64(bitsAt + 8 * 274).nonzeroBitCount
    /// Region number `number` (1 + its index; 0: none), packed.
    func packed(_ number: Int) -> Int32 {
        guard number > 0 else { return 0 }
        let at = 2 + 3 * (number - 1)
        return Int32(u8(at) | u8(at + 1) << 8 | u8(at + 2) << 16)
    }
    // The subtags before an extension (a singleton: "-u-", "-x-"), the language lowercased, a script as "Hira".
    var parts: [[UInt8]] = [[]]
    var k = 0
    while identifier[k] != 0 {
        let c = UInt8(bitPattern: identifier[k])
        if c == UInt8(ascii: "-") || c == UInt8(ascii: "_") {
            if parts.count > 1, parts.last!.count == 1 { parts.removeLast(); break }
            parts.append([])
        } else {
            parts[parts.count - 1].append(c | 0x20)
        }
        k += 1
    }
    let code = parts[0]
    guard code.count == 2 || code.count == 3, code.allSatisfy({ $0 >= 97 && $0 <= 122 }) else { return 0 }
    let isUnd = code == Array("und".utf8)
    let scriptCode = parts.dropFirst().first { $0.count == 4 && $0.allSatisfy { $0 >= 97 && $0 <= 122 } }.map { [$0[0] - 32] + $0.dropFirst() }
    /// The record of a language and a script (sorted records of 8 bytes: 3 of the language, 4 of the script, the region).
    func ofScript(_ language: [UInt8], _ script: [UInt8]) -> Int {
        let key = language + Array(repeating: 0, count: 3 - language.count) + script
        var low = 0, high = u16(recordsAt) - 1
        while low <= high {
            let middle = (low + high) / 2, at = recordsAt + 2 + 8 * middle
            var order = 0
            for k in 0..<7 where order == 0 { order = u8(at + k) - Int(key[k]) }
            if order == 0 { return u8(at + 7) }
            if order < 0 { low = middle + 1 } else { high = middle - 1 }
        }
        return 0
    }
    func ofLanguage() -> Int {
        if code.count == 2 { return u8(twoAt + (Int(code[0]) - 97) * 26 + Int(code[1]) - 97) }
        let n = (Int(code[0]) - 97) * 676 + (Int(code[1]) - 97) * 26 + Int(code[2]) - 97
        let word = u64(bitsAt + 8 * (n >> 6)), bit = UInt64(1) << UInt64(n & 63)
        guard word & bit != 0 else { return 0 }
        return u8(threeAt + u16(countsAt + 2 * (n >> 6)) + (word & (bit - 1)).nonzeroBitCount)
    }
    if let scriptCode, !isUnd, case let found = ofScript(code, scriptCode), found > 0 { return packed(found) }
    if !isUnd, case let found = ofLanguage(), found > 0 { return packed(found) }
    if let scriptCode, case let found = ofScript(Array("und".utf8), scriptCode), found > 0 { return packed(found) }
    return isUnd ? packed(u16(undAt) + 1) : 0
}
