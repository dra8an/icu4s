// The parts of a locale identifier, as ICU4C's Locale has them. A port of the code that reads an identifier in
// ICU4C: uloc.cpp (ulocimp_getName, ulocimp_getSubtags, ulocimp_getKeywords), uloc_tag.cpp (ulocimp_forLanguageTag,
// for an identifier with an extension) and locid.cpp (Locale::init). It reads what ICU4C reads, and in the same way:
// "zh-Hant-TW", "zh_Hant_TW", "de_DE_1901", "en-u-ca-gregory", "en@calendar=gregorian", "x-private", "eng-USA".
// The public entry (`localeDisplayName`) takes BCP 47 only (decision 214); ICU's form is how the parts are kept inside.

/// The parts of a locale identifier: "zh-Hant-TW" is zh, Hant, TW; "ca-ES-valencia" has the variant VALENCIA;
/// "en-u-ca-gregory" and "en@calendar=gregorian" have the keyword calendar with the value gregorian.
struct LocaleParts {
    var language = "", script = "", region = "", variant = ""
    /// The keywords, in the order of their keys.
    var keywords: [(key: String, value: String)] = []
    /// ICU4C's name of the locale: "zh_Hant_TW", "en@calendar=gregorian".
    var name = ""

    typealias Bytes = ArraySlice<UInt8>

    /// `legacy`: what the data has for a code. Group 7: the key of a Unicode extension ("ca" gives "calendar");
    /// group 8: a key and a value ("ca/gregory" gives "gregorian"); group 9: a language of 3 letters ("eng" gives
    /// "en"); group 10: a region of 3 letters ("USA" gives "US"). nil: the code stays.
    /// The result is nil for an identifier that ICU4C does not take ("en@=b", a language of 12 letters).
    init?(_ identifier: String, legacy: (Int, String) -> String? = { _, _ in nil }) {
        guard let full = LocaleParts.name(of: Array(identifier.utf8), legacy) else { return nil }
        name = String(decoding: full, as: UTF8.self)
        // Locale::init: the fields between "_", up to "@".
        let length = full.count
        let at = full.firstIndex(of: 64)
        var field = [0, 0, 0, 0, 0], fieldLength = [0, 0, 0, 0, 0]
        var index = 1
        while index < 4, let separator = full[field[index - 1]...].firstIndex(of: 95), at == nil || separator < at! {
            field[index] = separator + 1
            fieldLength[index - 1] = separator - field[index - 1]
            index += 1
        }
        let last = field[index - 1]
        if let end = full[last...].firstIndex(where: { $0 == 64 || $0 == 46 }) {
            fieldLength[index - 1] = end - last
        } else {
            fieldLength[index - 1] = length - last
        }
        let hasKeywords = at != nil && full[(at! + 1)...].contains(61)
        if fieldLength[0] >= 12 { return nil }
        func text(_ start: Int, _ count: Int) -> String { String(decoding: full[start..<(start + count)], as: UTF8.self) }
        language = text(0, fieldLength[0])
        var variantField = 1
        if fieldLength[1] == 4, full[field[1]..<(field[1] + 4)].allSatisfy(LocaleParts.isLetter) {
            script = text(field[1], 4)
            variantField += 1
        }
        if fieldLength[variantField] == 2 || fieldLength[variantField] == 3 {
            region = text(field[variantField], fieldLength[variantField])
            variantField += 1
        } else if fieldLength[variantField] == 0 {
            variantField += 1
        }
        let baseEnd = hasKeywords ? at! : length
        if fieldLength[variantField] > 0 { variant = String(decoding: full[field[variantField]..<baseEnd], as: UTF8.self) }
        if hasKeywords {
            for pair in full[(at! + 1)...].split(separator: 59) {
                guard let equals = pair.firstIndex(of: 61) else { continue }
                keywords.append((String(decoding: pair[..<equals], as: UTF8.self), String(decoding: pair[(equals + 1)...], as: UTF8.self)))
            }
        }
    }

    // MARK: uloc.cpp

    static func isLetter(_ byte: UInt8) -> Bool { (byte | 0x20) >= 97 && (byte | 0x20) <= 122 }
    static func isDigit(_ byte: UInt8) -> Bool { byte >= 48 && byte <= 57 }
    static func isSeparator(_ byte: UInt8) -> Bool { byte == 95 || byte == 45 }
    static func isTerminator(_ byte: UInt8) -> Bool { byte == 46 || byte == 64 }
    static func lower(_ byte: UInt8) -> UInt8 { byte >= 65 && byte <= 90 ? byte + 32 : byte }
    static func upper(_ byte: UInt8) -> UInt8 { byte >= 97 && byte <= 122 ? byte - 32 : byte }
    static func text(_ bytes: some Sequence<UInt8>) -> String { String(decoding: Array(bytes), as: UTF8.self) }

    /// "-u-", "-t-", "-x-": the start of an extension. (With "-" only, as in ICU4C.)
    static func isExtension(_ bytes: Bytes) -> Bool {
        guard bytes.count >= 3 else { return false }
        let first = bytes.startIndex
        return bytes[first] == 45 && [116, 117, 120].contains(lower(bytes[first + 1])) && bytes[first + 2] == 45
    }

    /// _hasBCP47Extension: no "@", and a part of one character (the last part does not count, as in ICU4C).
    static func hasExtension(_ id: [UInt8]) -> Bool {
        if id.contains(64) { return false }
        var length = id.count, current = 0, reset = true
        for byte in id {
            if !isSeparator(byte) {
                if reset { (current, reset) = (0, false) }
                current += 1
            } else {
                if current != 0 && current < length { length = current }
                reset = true
            }
        }
        return length == 1
    }

    /// ulocimp_getName: the identifier in ICU4C's form. nil: an error.
    static func name(of id: [UInt8], _ legacy: (Int, String) -> String?) -> [UInt8]? {
        var source = id
        if hasExtension(id) {
            var tag = id
            // All "_" become "-", unless the identifier starts with an extension.
            if id.count >= 2, id.contains(95), !isSeparator(id[1]) { tag = id.map { $0 == 95 ? 45 : $0 } }
            if let converted = forLanguageTag(tag, legacy), !converted.isEmpty { source = converted } else { source = tag }
        }
        guard let parts = subtags(source[...], legacy) else { return nil }
        var rest = source[parts.end...]
        var tag = parts.language
        if !parts.script.isEmpty { tag += [95] + parts.script }
        if !parts.region.isEmpty { tag += [95] + parts.region }
        if !parts.variant.isEmpty {
            if parts.region.isEmpty { tag.append(95) }
            tag += [95] + parts.variant
        }
        // A character set in the style of POSIX: ".UTF-8".
        if rest.first == 46 {
            tag.append(46)
            rest = rest.dropFirst()
            let length = (rest.firstIndex(of: 64) ?? rest.endIndex) - rest.startIndex
            if length > 64 { return nil }
            tag += rest.prefix(length)
            rest = rest.dropFirst(length)
        }
        var assign: Int?, semicolon: Int?
        if let at = rest.firstIndex(of: 64) {
            rest = rest[at...]
            assign = rest.firstIndex(of: 61)
            semicolon = rest.firstIndex(of: 59)
        } else {
            rest = []
        }
        // A variant in the style of POSIX: "mr@FOO".
        if !rest.isEmpty && assign == nil {
            if rest.count - (parts.variant.isEmpty ? 1 : 0) + parts.variant.count > 179 { return nil }
            tag += rest
            rest = []
        }
        if !rest.isEmpty, let assign, semicolon == nil || semicolon! > assign {
            guard let list = keywords(rest.dropFirst()) else { return nil }
            tag += [64] + list
        }
        return tag
    }

    /// ulocimp_getSubtags: the language, the script, the region, the variant, and where they end.
    static func subtags(_ id: Bytes, _ legacy: (Int, String) -> String?) -> (language: [UInt8], script: [UInt8], region: [UInt8], variant: [UInt8], end: Int)? {
        var language: [UInt8] = [], script: [UInt8] = [], region: [UInt8] = [], variant: [UInt8] = []
        var rest = id
        if rest.isEmpty { return (language, script, region, variant, rest.startIndex) }
        // _getLanguage. "root" and "und" are the empty language.
        if rest.count == 4, text(rest.map(lower)) == "root" {
            rest = rest.dropFirst(4)
        } else if rest.count >= 3, text(rest.prefix(3).map(lower)) == "und", rest.count == 3 || isSeparator(rest[rest.startIndex + 3]) || rest[rest.startIndex + 3] == 64 {
            rest = rest.dropFirst(3)
        }
        do {
            let bytes = Array(rest)
            // "i-" and "x-" are a part of the language.
            var length = bytes.count >= 2 && [105, 120].contains(lower(bytes[0])) && isSeparator(bytes[1]) ? 2 : 0
            while length < bytes.count && !isTerminator(bytes[length]) && !isSeparator(bytes[length]) {
                if length == 11 { return nil }
                length += 1
            }
            if length > 0 {
                language = bytes.prefix(length).map(lower)
                if length >= 2, isSeparator(bytes[1]) { language[1] = 45 }
                // A code of 3 letters becomes the code of 2 letters, if there is one.
                if length == 3, let short = legacy(9, text(language)) { language = Array(short.utf8) }
                rest = rest.dropFirst(length)
            }
        }
        var end = rest.startIndex
        if rest.isEmpty { return (language, script, region, variant, end) }
        // _getScript: 4 letters.
        if isSeparator(rest.first!) {
            let sub = Array(rest.dropFirst())
            var length = 0, valid = true
            while length < sub.count && !isTerminator(sub[length]) && !isSeparator(sub[length]) && isLetter(sub[length]) {
                if length == 4 { valid = false; break }
                length += 1
            }
            if valid && length == 4 {
                script = [upper(sub[0])] + sub[1..<4].map(lower)
                rest = rest.dropFirst(5)
                end = rest.startIndex
            }
        }
        if rest.isEmpty { return (language, script, region, variant, end) }
        // _getRegion: 2 or 3 characters.
        var hasRegion = false
        if isSeparator(rest.first!) {
            let sub = Array(rest.dropFirst())
            var length = 0, valid = true
            while length < sub.count && !isTerminator(sub[length]) && !isSeparator(sub[length]) {
                if length == 3 { valid = false; break }
                length += 1
            }
            if valid && length >= 2 {
                region = sub.prefix(length).map(upper)
                if length == 3, let short = legacy(10, text(region)) { region = Array(short.utf8) }
                hasRegion = true
                rest = rest.dropFirst(length + 1)
                end = rest.startIndex
            }
        }
        if rest.isEmpty { return (language, script, region, variant, end) }
        // _getVariant: the parts up to "@", "." or an extension, with "_" between them.
        var hasVariant = false
        if isSeparator(rest.first!) && !isExtension(rest) {
            // With no region, one more separator is skipped ("de__PHONEBOOK").
            let skip = !hasRegion && rest.count > 1 && isSeparator(rest[rest.startIndex + 1]) ? 2 : 1
            var sub = rest.dropFirst(skip)
            var consumed = 0, needSeparator = false
            while !sub.isEmpty {
                let next = sub.firstIndex(where: { $0 == 46 || $0 == 64 || $0 == 95 || $0 == 45 })
                // As in ICU4C, a separator at the very end is a part of the variant.
                let finished = next == nil || next! + 1 == sub.endIndex
                let limit = finished ? sub.count : next! - sub.startIndex
                consumed += limit
                if consumed > 179 { return nil }
                if needSeparator { variant.append(95) } else { needSeparator = true }
                variant += sub.prefix(limit).map(upper)
                if finished { break }
                sub = sub[next!...]
                if isTerminator(sub.first!) || isExtension(sub) { break }
                sub = sub.dropFirst()
                consumed += 1
            }
            if consumed > 0 {
                hasVariant = true
                rest = rest.dropFirst(skip + consumed)
                end = rest.startIndex
            }
        }
        if rest.isEmpty { return (language, script, region, variant, end) }
        // What is left of an extension that was not read as a language tag: only "-va-posix" counts.
        if isExtension(rest) {
            rest = rest.dropFirst(2)
            while true {
                guard let first = rest.dropFirst().firstIndex(of: 45) else { break }
                let second = rest[(first + 1)...].firstIndex(of: 45)
                let sub = second == nil ? rest : rest[..<second!]
                if text(sub.map(lower)) == "-va-posix" {
                    if hasVariant { variant.append(95) }
                    variant += Array("POSIX".utf8)
                    end = rest.startIndex + 9
                }
                guard let second else { break }
                rest = rest[second...]
            }
        }
        return (language, script, region, variant, end)
    }

    /// ulocimp_getKeywords: "calendar = gregorian; Numbers=thai" gives "calendar=gregorian;numbers=thai". nil: an error.
    static func keywords(_ text: Bytes) -> [UInt8]? {
        var list: [(key: [UInt8], value: [UInt8])] = []
        var rest = text
        repeat {
            while rest.first == 32 { rest = rest.dropFirst() }
            if rest.isEmpty { break }
            if list.count == 25 { return nil }
            let equals = rest.firstIndex(of: 61), semicolon = rest.firstIndex(of: 59)
            guard let equals, semicolon == nil || semicolon! > equals, equals != rest.startIndex, equals - rest.startIndex < 25 else { return nil }
            let key = rest[..<equals].filter { $0 != 32 }.map(lower)
            var start = equals + 1
            while start < rest.endIndex && rest[start] == 32 { start += 1 }
            if start == rest.endIndex || start == semicolon { return nil }
            var value = rest[start..<(semicolon ?? rest.endIndex)]
            if let lastIndex = value.lastIndex(where: { $0 != 32 }) { value = value[...lastIndex] }
            rest = semicolon == nil ? [] : rest[(semicolon! + 1)...]
            if !list.contains(where: { $0.key == key }) { list.append((key, Array(value))) }
        } while !rest.isEmpty
        list.sort { $0.key.lexicographicallyPrecedes($1.key) }
        return Array(list.map { $0.key + [61] + $0.value }.joined(separator: [59]))
    }

    // MARK: uloc_tag.cpp

    /// Whole tags of older standards, and the tags in their place (the lists LEGACY and REDUNDANT of uloc_tag.cpp,
    /// which come from the IANA language subtag registry).
    static let oldTags: [(old: String, new: String)] = [
        ("art-lojban", "jbo"), ("en-gb-oed", "en-gb-oxendict"), ("i-ami", "ami"), ("i-bnn", "bnn"), ("i-hak", "hak"), ("i-klingon", "tlh"),
        ("i-lux", "lb"), ("i-navajo", "nv"), ("i-pwn", "pwn"), ("i-tao", "tao"), ("i-tay", "tay"), ("i-tsu", "tsu"), ("no-bok", "nb"),
        ("no-nyn", "nn"), ("sgn-be-fr", "sfb"), ("sgn-be-nl", "vgt"), ("sgn-ch-de", "sgg"), ("zh-guoyu", "cmn"), ("zh-hakka", "hak"),
        ("zh-min-nan", "nan"), ("zh-xiang", "hsn"), ("i-default", "en-x-i-default"), ("i-enochian", "und-x-i-enochian"),
        ("i-mingo", "see-x-i-mingo"), ("zh-min", "nan-x-zh-min"),
        ("sgn-br", "bzs"), ("sgn-co", "csn"), ("sgn-de", "gsg"), ("sgn-dk", "dsl"), ("sgn-es", "ssp"), ("sgn-fr", "fsl"), ("sgn-gb", "bfi"),
        ("sgn-gr", "gss"), ("sgn-ie", "isg"), ("sgn-it", "ise"), ("sgn-jp", "jsl"), ("sgn-mx", "mfs"), ("sgn-ni", "ncs"), ("sgn-nl", "dse"),
        ("sgn-no", "nsl"), ("sgn-pt", "psr"), ("sgn-se", "swl"), ("sgn-us", "ase"), ("sgn-za", "sfs"), ("zh-cmn", "cmn"),
        ("zh-cmn-hans", "cmn-hans"), ("zh-cmn-hant", "cmn-hant"), ("zh-gan", "gan"), ("zh-wuu", "wuu"), ("zh-yue", "yue"),
        ("ja-latn-hepburn-heploc", "ja-latn-alalc97"),
    ]

    static func isAlphanumeric(_ bytes: Bytes, _ low: Int, _ high: Int) -> Bool {
        bytes.count >= low && bytes.count <= high && bytes.allSatisfy { isLetter($0) || isDigit($0) }
    }

    /// ulocimp_forLanguageTag: a language tag as an identifier of ICU4C, "en-u-ca-gregory" gives "en@calendar=gregorian".
    /// As in ICU4C, what follows a part that is not valid is not read. nil: an error.
    static func forLanguageTag(_ given: [UInt8], _ legacy: (Int, String) -> String?) -> [UInt8]? {
        if given.count < 2 { return [] }
        var tag = given
        let small = text(given.map(lower))
        for (old, new) in oldTags where small.hasPrefix(old) && (small.utf8.count == old.utf8.count || given[old.utf8.count] == 45) {
            tag = Array(new.utf8) + given[old.utf8.count...]
            break
        }
        var language: [UInt8] = [], extlang: [[UInt8]] = [], script: [UInt8] = [], region: [UInt8] = [], variants: [[UInt8]] = []
        var extensions: [(key: [UInt8], value: [UInt8])] = [], privateUse: [UInt8] = []
        let (LANG, EXTL, SCRT, REGN, VART, EXTS, EXTV, PRIV) = (1, 2, 4, 8, 16, 32, 64, 128)
        var next = LANG | PRIV
        let subtags = tag.split(separator: 45, omittingEmptySubsequences: false)
        var open: (key: [UInt8], value: [Bytes])?
        var privateVariants = false
        /// The extension that is open goes to the list. false: it has no value, or its letter is there already.
        func close() -> Bool {
            guard let last = open else { return true }
            open = nil
            if last.value.isEmpty || extensions.contains(where: { $0.key == last.key }) { return false }
            extensions.append((last.key, Array(last.value.joined(separator: [45])).map(lower)))
            return true
        }
        var index = 0
        parse: while index < subtags.count {
            let subtag = subtags[index]
            index += 1
            if next & LANG != 0, subtag.count >= 2 && subtag.count <= 8, subtag.allSatisfy(isLetter) {
                language = subtag.map(lower)
                next = SCRT | REGN | VART | EXTS | PRIV | (subtag.count <= 3 ? EXTL : 0)
                continue
            }
            if next & EXTL != 0, subtag.count == 3, subtag.allSatisfy(isLetter) {
                extlang.append(subtag.map(lower))
                next = SCRT | REGN | VART | EXTS | PRIV | (extlang.count < 3 ? EXTL : 0)
                continue
            }
            if next & SCRT != 0, subtag.count == 4, subtag.allSatisfy(isLetter) {
                script = [upper(subtag.first!)] + subtag.dropFirst().map(lower)
                next = REGN | VART | EXTS | PRIV
                continue
            }
            if next & REGN != 0, (subtag.count == 2 && subtag.allSatisfy(isLetter)) || (subtag.count == 3 && subtag.allSatisfy(isDigit)) {
                region = subtag.map(upper)
                next = VART | EXTS | PRIV
                continue
            }
            if next & VART != 0, isAlphanumeric(subtag, 5, 8) || (subtag.count == 4 && isDigit(subtag.first!) && isAlphanumeric(subtag, 4, 4))
                || (privateVariants && isAlphanumeric(subtag, 1, 8)) {
                let one = subtag.map(upper)
                if variants.contains(one) { break parse }
                variants.append(one)
                next = VART | EXTS | PRIV
                continue
            }
            if next & EXTS != 0, subtag.count == 1, isLetter(subtag.first!) || isDigit(subtag.first!), lower(subtag.first!) != 120 {
                if !close() { break parse }
                open = (subtag.map(lower), [])
                next = EXTV
                continue
            }
            if next & EXTV != 0, isAlphanumeric(subtag, 2, 8) {
                open!.value.append(subtag)
                next = EXTS | EXTV | PRIV
                continue
            }
            if next & PRIV != 0, subtag.count == 1, lower(subtag.first!) == 120 {
                if !close() { break parse }
                var values: [Bytes] = []
                var toVariants = false
                while index < subtags.count {
                    let value = subtags[index]
                    index += 1
                    // "x-lvariant-...": variants of ICU4C in a private use part.
                    if text(value).hasPrefix("lvariant") {
                        (next, privateVariants, toVariants) = (VART, true, true)
                        break
                    }
                    if !isAlphanumeric(value, 1, 8) { break }
                    values.append(value)
                }
                if toVariants { continue }
                if !values.isEmpty { privateUse = Array(values.joined(separator: [45])).map(lower) }
            }
            break
        }
        _ = close()

        var out: [UInt8] = []
        var isEmpty = true
        let first = extlang.first ?? language
        if !first.isEmpty && text(first) != "und" {
            out += first
            isEmpty = false
        }
        if !script.isEmpty {
            out += [95] + script
            isEmpty = false
        }
        if !region.isEmpty {
            out += [95] + region
            isEmpty = false
        }
        if !variants.isEmpty {
            if region.isEmpty {
                out.append(95)
                isEmpty = false
            }
            for one in variants.sorted(by: { $0.lexicographicallyPrecedes($1) }) { out += [95] + one }
        }
        guard !extensions.isEmpty || !privateUse.isEmpty else { return out }
        if isEmpty && !extensions.isEmpty { out += Array("und".utf8) }
        // _appendKeywords: the extensions as keywords.
        var found: [(key: String, value: String)] = []
        /// false: the key is there already.
        func add(_ key: String, _ value: String) -> Bool {
            if found.contains(where: { $0.key == key }) { return false }
            found.append((key, value))
            return true
        }
        var posix = false
        for (letter, value) in extensions.sorted(by: { $0.key.lexicographicallyPrecedes($1.key) }) {
            if text(letter) != "u" {
                if !add(text(letter), text(value)) { return nil }
                continue
            }
            // The Unicode extension: attributes, then keys of 2 characters, each with its value.
            var attributes: [String] = [], key: String?, type: [String] = []
            var own: [(key: String, value: String)] = []
            func emit() -> Bool {
                guard let bcp = key else { return true }
                if bcp.utf8.count != 2 { return false }
                let name = legacy(7, bcp) ?? bcp
                let joined = type.joined(separator: "-")
                let value = type.isEmpty ? "yes" : legacy(8, bcp + "/" + joined) ?? joined
                if variants.isEmpty && name == "va" && value == "posix" {
                    posix = true
                } else if !own.contains(where: { $0.key == name }) {
                    own.append((name, value))
                }
                return true
            }
            for part in value.split(separator: 45).map({ text($0) }) {
                let bytes = Array(part.utf8)
                if bytes.count == 2 && (isLetter(bytes[0]) || isDigit(bytes[0])) && isLetter(bytes[1]) {
                    if !emit() { return nil }
                    (key, type) = (part, [])
                } else if key == nil {
                    if !attributes.contains(part) { attributes.append(part) }
                } else {
                    type.append(part)
                }
            }
            if !emit() { return nil }
            if !attributes.isEmpty, !add("attribute", attributes.sorted().joined(separator: "-")) { return nil }
            for (name, value) in own { _ = add(name, value) }
        }
        if !privateUse.isEmpty, !add("x", text(privateUse)) { return nil }
        if posix { out += Array("_POSIX".utf8) }
        if !found.isEmpty {
            let sorted = found.sorted { $0.key.utf8.lexicographicallyPrecedes($1.key.utf8) }
            out += [64] + Array(sorted.map { $0.key + "=" + $0.value }.joined(separator: ";").utf8)
        }
        return out
    }
}
