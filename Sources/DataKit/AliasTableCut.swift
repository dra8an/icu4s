// The alias table of the converters (converters/names: ICU4C's cnvalias.icu, format "CvAl" 3.0.1, written by
// DataBuild/gencnval.py) for some of its converters (overnight T15, decision 213): an app that ships only a few
// converters gets only their names (the whole table is about 64 KB). The layout is gencnval.py's `write`: a table of
// contents (u32 count 9 and the 9 sizes, in 16-bit units), then the converters, the tags, the aliases (sorted by their
// stripped names), the converter of each alias (with the ambiguous and option bits), the array of tagged lists (tag ×
// converter: 1-based index into the lists, 0: none), the lists (each its count and its names), the options, the strings
// and the same strings stripped for comparison. Strings are offsets in 16-bit units into the string section, each with
// a NUL and padded to 16 bits; the tags' names come first in it.

extension Registry {
    /// The alias table with only the converters that `keep` names (by their names in the table). An alias of another
    /// converter is gone; the ambiguous bit of an alias stays as it is (ICU4C's answer for the whole data).
    public static func cutAliasTable(_ table: [UInt8], keeping keep: (String) -> Bool) -> [UInt8] {
        func u32(_ at: Int) -> Int { Int(table[at]) | Int(table[at + 1]) << 8 | Int(table[at + 2]) << 16 | Int(table[at + 3]) << 24 }
        let count = u32(0)
        precondition(count == 9, "the alias table has an unknown format")
        let sizes = (1...9).map { u32(4 * $0) }
        var starts: [Int] = [], at = 2 * (count + 1)
        for size in sizes { starts.append(at); at += size }
        func unit(_ index: Int) -> Int { Int(table[2 * index]) | Int(table[2 * index + 1]) << 8 }
        func section(_ i: Int) -> [Int] { (0..<sizes[i]).map { unit(starts[i] + $0) } }
        let converters = section(0), tags = section(1), aliases = section(2), untagged = section(3)
        let tagged = section(4), lists = section(5), options = section(6)
        let stringStart = 2 * starts[7]
        func string(_ offset: Int) -> [UInt8] { Array(table[(stringStart + 2 * offset)...].prefix { $0 != 0 }) }

        // The converters that stay, and their new numbers.
        var kept: [Int] = [], newNumber: [Int: Int] = [:]
        for (number, name) in converters.enumerated() where keep(String(decoding: string(name), as: UTF8.self)) {
            newNumber[number] = kept.count
            kept.append(number)
        }
        // The strings: the tags' names as they are (before the first other string), then each other string that stays.
        let tagEnd = tags.map { $0 + (string($0).count + 2) / 2 }.max() ?? 0
        var store = Array(table[stringStart..<(stringStart + 2 * tagEnd)])
        var moved: [Int: Int] = [:]
        func put(_ offset: Int) -> Int {
            if offset < tagEnd { return offset }
            if let new = moved[offset] { return new }
            let new = store.count / 2
            let text = string(offset)
            store += text + [0]
            if text.count % 2 == 0 { store.append(0) }
            moved[offset] = new
            return new
        }
        let newConverters = kept.map { put(converters[$0]) }
        var newAliases: [Int] = [], newUntagged: [Int] = []
        for (i, alias) in aliases.enumerated() {
            let value = untagged[i], flags = value & 0xF000
            guard let number = newNumber[value & 0xFFF] else { continue }
            newAliases.append(put(alias))
            newUntagged.append(flags | number)
        }
        // The tagged lists, for the converters that stay; index 0 of the lists is gencnval's 0xDEAD.
        var newLists = [lists[0]], newTagged: [Int] = []
        let tagCount = tags.count
        for tag in 0..<tagCount {
            for number in kept {
                let index = tagged[tag * converters.count + number]
                guard index != 0 else { newTagged.append(0); continue }
                let length = lists[index]
                newTagged.append(newLists.count)
                newLists.append(length)
                for name in lists[(index + 1)..<(index + 1 + length)] { newLists.append(name == 0 ? 0 : put(name)) }
            }
        }
        // The stripped strings, in the same places (gencnval's `normalized`).
        var stripped = store
        var i = 0
        while i < store.count {
            var end = i
            while store[end] != 0 { end += 1 }
            if end > i {
                let short = ConverterNameStrip.strip(Array(store[i..<end]))
                for k in i...end { stripped[k] = 0 }
                for (k, c) in short.enumerated() { stripped[i + k] = c }
            }
            i = end + 1
        }
        var out: [UInt8] = []
        func put32(_ v: Int) { for shift in stride(from: 0, to: 32, by: 8) { out.append(UInt8((v >> shift) & 0xFF)) } }
        func put16(_ v: Int) { out.append(UInt8(v & 0xFF)); out.append(UInt8((v >> 8) & 0xFF)) }
        put32(9)
        for size in [kept.count, tagCount, newAliases.count, newUntagged.count, newTagged.count, newLists.count, options.count,
                     store.count / 2, store.count / 2] { put32(size) }
        for list in [newConverters, tags, newAliases, newUntagged, newTagged, newLists, options] { list.forEach(put16) }
        return out + store + stripped
    }
}

/// ucnv_io_stripASCIIForCompare (gencnval.py's strip_for_compare): letters in small letters and digits; no zero before
/// another digit at the start of a number.
enum ConverterNameStrip {
    static func strip(_ name: [UInt8]) -> [UInt8] {
        var out: [UInt8] = [], afterDigit = false
        for (i, c) in name.enumerated() {
            switch c {
            case 0x41...0x5A, 0x61...0x7A: out.append(c | 0x20); afterDigit = false
            case 0x30:
                if !afterDigit && i + 1 < name.count && (0x30...0x39).contains(name[i + 1]) { continue }
                out.append(c)
            case 0x31...0x39: out.append(c); afterDigit = true
            default: afterDigit = false
            }
        }
        return out
    }
}
