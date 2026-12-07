// The names of time zones in a date pattern (overnight T17, decision of T12's option A, 2026-12-04): a product of its
// own, so that a date app that shows no zone names carries none of this code (34.7 KB of DatePatterns before; measured by
// T12). DatePatterns reaches it through a hook of the app's data (icu4s_zone_names_hook), which the data tool writes only
// for an app that links this product; without it, a zone is written as its offset ("GMT+01:00"), as ICU4C writes a zone
// that has no name. The kind "zones/names" (DataBuild/kind_zone_names.py); the rules are those of ICU4C's TimeZoneFormat
// and TimeZoneGenericNames (i18n/tzfmt.cpp, tzgnames.cpp).

import CData
import Core
import NumberingSystems
import DatePatterns
internal import Synchronization

/// The names of zones in one locale.
final class ZoneNames: Sendable {
    let table: TableReader
    /// Where the lookups of the locale start.
    let start: Int?
    let strings: StringList?
    let digits: Digits
    /// The locale, in canonical form.
    let locale: String
    /// The GMT format of the locale ("GMT{0}"), its format of the offset 0 if it has one, and the two halves of its
    /// offset pattern ("+HH:mm", "-HH:mm") as parts: read and parsed once (overnight T17, the cache of zone names).
    let gmtFormat: String, zeroFormat: String?
    let positiveParts: [OffsetPart], negativeParts: [OffsetPart]

    /// `locale`: an identifier in canonical form (the formatter's own).
    init(table: TableReader, locale: String, digits: Digits) {
        self.table = table
        self.locale = locale
        // LocaleStart's search, for an identifier that is already canonical (the formatter's own): the longest prefix
        // that the table has, else "und". Here, not in Core, so that only apps with zones carry it; LocaleStart would
        // parse the identifier again on every call (S2, 2026-11-25).
        var candidate = locale
        var start = table.locales.locale(candidate.utf8)
        while start == nil, let dash = candidate.lastIndex(of: "-") {
            candidate = String(candidate[..<dash])
            start = table.locales.locale(candidate.utf8)
        }
        if start == nil {
            candidate = "und"
            start = table.locales.locale(candidate.utf8)
        }
        if Recorder.isOn { Recorder.write("resolve\tzones/names\t\(locale)\t\(candidate)") }
        self.start = start
        self.strings = table.section != 0 ? StringList(bytes: table.bytes, at: table.section) : nil
        self.digits = digits
        func value(_ item: Int) -> String? {
            guard let found = table.find(from: start, key: item) else { return nil }
            let text = table.string(found.reference)
            return text.isEmpty ? nil : text
        }
        gmtFormat = value(1) ?? "GMT{0}"
        zeroFormat = value(2)
        // The halves of "+HH:mm;-HH:mm" for the sign.
        let both = value(0) ?? "+HH:mm;-HH:mm"
        if let semicolon = both.utf8.firstIndex(of: UInt8(ascii: ";")) {
            positiveParts = ZoneNames.parts(both[..<semicolon])
            negativeParts = ZoneNames.parts(both[both.utf8.index(after: semicolon)...])
        } else {
            positiveParts = ZoneNames.parts(Substring(both))
            negativeParts = positiveParts
        }
    }

    /// Whether this is the names of `table` for `locale` and `digits` (the cache's key: the table by its address, as
    /// tests and tools have more than one data at a time).
    func isFor(_ table: TableReader, _ locale: String, _ digits: Digits) -> Bool {
        unsafeBitCast(self.table.bytes, to: UnsafeRawPointer.self) == unsafeBitCast(table.bytes, to: UnsafeRawPointer.self)
            && self.locale == locale && self.digits.system == digits.system && self.digits.minusSign == digits.minusSign
    }

    /// The region in the identifier of the locale: "GB" of "en-GB". nil when it has none. Only the generic names need
    /// it, so it is found there (S2, 2026-11-25).
    var localeRegion: String? {
        locale.split(separator: "-").dropFirst().first {
            ($0.utf8.count == 2 && $0.utf8.allSatisfy { ($0 | 0x20) >= 97 && ($0 | 0x20) <= 122 }) || ($0.utf8.count == 3 && $0.utf8.allSatisfy { $0 >= 48 && $0 <= 57 })
        }.map { $0.uppercased() }
    }

    /// A value of the locale: a set and an item. An empty text is "no value": the lookup stops there, with no result.
    func text(_ set: Int, _ item: Int) -> String? {
        guard let found = table.find(from: start, key: set << 16 | item) else { return nil }
        let text = table.string(found.reference)
        return text.isEmpty ? nil : text
    }

    /// A value of the locale for a zone, or for a metazone ("+" and its name).
    func text(_ set: Int, _ name: String) -> String? {
        strings?.index(of: name).flatMap { text(set, $0) }
    }

    /// The identifier of CLDR for an identifier of the tz database: "Asia/Kolkata" is "Asia/Calcutta".
    func canonical(_ identifier: String) -> String { text(15, identifier) ?? identifier }

    /// The index in the strings of `canonical(identifier)`: one search when the zone is not an alias, where `canonical`
    /// and then `index` searched twice for the same text (S2, 2026-11-28). nil when the strings do not have it.
    func canonicalIndex(_ identifier: String) -> Int? { canonicalNameAndIndex(identifier).index }

    /// `canonical(identifier)` and its index in the strings, with one search when the zone is not an alias.
    func canonicalNameAndIndex(_ identifier: String) -> (name: String, index: Int?) {
        guard let found = index(identifier) else { return (identifier, nil) }
        if let alias = text(15, found) { return (alias, index(alias)) }
        return (identifier, found)
    }

    /// The index of a name in the strings of the table (a zone's identifier), or nil.
    func index(_ name: String) -> Int? { strings?.index(of: name) }

    /// The index of a metazone ("+" and its name) in the strings: a binary search for the text "+name", which it makes.
    func metazoneIndex(_ name: Substring) -> Int? { strings?.index(of: "+" + name) }

    /// The metazone of a zone at a point in time: "Europe_Central" for "Europe/Berlin". `zone`: its index in the strings.
    func metazone(ofIndex zone: Int, at seconds: Double) -> Substring? {
        guard let periods = text(14, zone) else { return nil }
        // "name" or "name,from,to" with ";" between, the numbers seconds from 1970 (empty: open). Read byte by byte
        // (S2, 2026-11-25: split and Double(String) on every call).
        // A period with no start is from 1970, as in ICU4C: before it, a zone has no metazone unless CLDR says so.
        // A period with no end is to the end of the year 9999, as in ICU4C: after it, a zone has no metazone.
        let bytes = periods.utf8
        var i = bytes.startIndex
        while i < bytes.endIndex {
            let nameStart = i
            while i < bytes.endIndex, bytes[i] != UInt8(ascii: ","), bytes[i] != UInt8(ascii: ";") { bytes.formIndex(after: &i) }
            let nameEnd = i
            var from = 0.0, to = 253_402_300_740.0
            var field = 0
            while i < bytes.endIndex, bytes[i] == UInt8(ascii: ","), field < 2 {
                bytes.formIndex(after: &i)
                var value = 0, negative = false, any = false
                if i < bytes.endIndex, bytes[i] == UInt8(ascii: "-") { negative = true; bytes.formIndex(after: &i) }
                while i < bytes.endIndex, bytes[i] >= 48, bytes[i] <= 57 { value = value * 10 + Int(bytes[i] - 48); any = true; bytes.formIndex(after: &i) }
                if any { if field == 0 { from = Double(negative ? -value : value) } else { to = Double(negative ? -value : value) } }
                field += 1
            }
            // An empty period (";;", a ";" at the end) is skipped, as split dropped it (the code review of 2026-11-29).
            if nameStart != nameEnd, seconds >= from && seconds < to { return periods[nameStart..<nameEnd] }
            // To the next period.
            while i < bytes.endIndex, bytes[i] != UInt8(ascii: ";") { bytes.formIndex(after: &i) }
            if i < bytes.endIndex { bytes.formIndex(after: &i) }
        }
        return nil
    }

    /// The metazone of a zone at a point in time: "Europe_Central" for "Europe/Berlin".
    func metazone(of zone: String, at seconds: Double) -> String? {
        index(zone).flatMap { metazone(ofIndex: $0, at: seconds) }.map(String.init)
    }

    /// A name of a zone at a point in time: its own name, or the name of its metazone.
    /// Type: 0 long generic, 1 long standard, 2 long daylight, 3 short generic, 4 short standard, 5 short daylight.
    func name(of zone: String, type: Int, at seconds: Double) -> String? {
        // The zone's index once, for its own name and its metazones (S2, 2026-11-25).
        guard let zoneIndex = index(zone) else { return nil }
        return name(ofIndex: zoneIndex, type: type, at: seconds)
    }

    /// `name(of:type:at:)` for the index of the zone in the strings.
    func name(ofIndex zoneIndex: Int, type: Int, at seconds: Double) -> String? {
        if let own = text(2 + type, zoneIndex) { return own }
        guard let metazone = metazone(ofIndex: zoneIndex, at: seconds), let metazoneIndex = metazoneIndex(metazone) else { return nil }
        return text(8 + type, metazoneIndex)
    }

    /// The city of a zone: the name that the locale has for it, or else the last part of the identifier.
    func exemplarCity(of zone: String) -> String? { exemplarCity(of: zone, index: index(zone)) }

    /// `exemplarCity(of:)` with the zone's index in the strings (nil: the strings do not have it).
    func exemplarCity(of zone: String, index zoneIndex: Int?) -> String? {
        if let zoneIndex, let city = text(1, zoneIndex) { return city }
        guard zone.contains("/"), !zone.hasPrefix("Etc/"), !zone.hasPrefix("SystemV/") else { return nil }
        // The last part between "/" that is not empty, its "_" as spaces (runs of them as one, none at the ends), as a
        // split on "/", then on "_", joined with " " gave; on the bytes (S2, 2026-11-28: the splits made arrays).
        let bytes = Array(zone.utf8)
        var end = bytes.count
        while end > 0, bytes[end - 1] == 0x2F { end -= 1 }
        guard end > 0 else { return nil }
        var start = end
        while start > 0, bytes[start - 1] != 0x2F { start -= 1 }
        var out: [UInt8] = []
        var space = false
        for byte in bytes[start..<end] {
            if byte == 0x5F {
                space = !out.isEmpty
            } else {
                if space { out.append(0x20) }
                space = false
                out.append(byte)
            }
        }
        return String(decoding: out, as: UTF8.self)
    }

    // ------------------------------------------------------------ generic names
    // The rules are those of the class TZGNCore of ICU4C (i18n/tzgnames.cpp).

    /// The region of a zone ("DE"), and whether the zone stands for the whole region. nil for a zone in no region.
    func region(of zone: String) -> (code: String, primary: Bool)? { index(zone).flatMap { region(ofIndex: $0) } }

    /// `region(of:)` by the zone's index in the strings.
    func region(ofIndex zoneIndex: Int) -> (code: String, primary: Bool)? {
        guard let value = text(18, zoneIndex) else { return nil }
        return value.hasSuffix("!") ? (String(value.dropLast()), true) : (value, false)
    }

    /// The name of a region in the locale, or else its code.
    func regionName(_ code: String) -> String { text(19, "=" + code) ?? code }

    /// The zone that a metazone has for a region, or else for the world.
    func referenceZone(of metazone: String, region: String) -> String? {
        guard let pairs = text(17, "+" + metazone) else { return nil }
        // "region=zone;region=zone", read on the bytes (S2, 2026-11-28: two splits into Substrings on each call were 44%
        // of a generic name). As the splits read it: empty pairs and pairs with no "=" are left out, the first "="
        // divides, and the first pair of the region wins, else the last pair of the world ("001").
        let bytes = Array(pairs.utf8), wanted = Array(region.utf8)
        var world: Range<Int>?
        var pairStart = 0
        while pairStart < bytes.count {
            var pairEnd = pairStart
            while pairEnd < bytes.count, bytes[pairEnd] != UInt8(ascii: ";") { pairEnd += 1 }
            var equals = pairStart
            while equals < pairEnd, bytes[equals] != UInt8(ascii: "=") { equals += 1 }
            if equals > pairStart, equals + 1 < pairEnd {   // the splits drop empty parts
                if bytes[pairStart..<equals].elementsEqual(wanted) { return String(decoding: bytes[(equals + 1)..<pairEnd], as: UTF8.self) }
                if equals - pairStart == 3, bytes[pairStart] == 0x30, bytes[pairStart + 1] == 0x30, bytes[pairStart + 2] == 0x31 {
                    world = (equals + 1)..<pairEnd
                }
            }
            pairStart = pairEnd + 1
        }
        return world.map { String(decoding: bytes[$0], as: UTF8.self) }
    }

    /// The name of a zone by its place: "Germany Time" for a zone that stands for its region, or else
    /// "Los Angeles Time" with the city of the zone. nil for a zone in no region.
    func genericLocation(of zone: String) -> String? { genericLocation(of: zone, index: index(zone)) }

    /// `genericLocation(of:)` with the zone's index in the strings, found once (S2, 2026-11-28).
    func genericLocation(of zone: String, index zoneIndex: Int?) -> String? {
        guard let zoneIndex, let region = region(ofIndex: zoneIndex) else { return nil }
        let place = region.primary ? regionName(region.code) : exemplarCity(of: zone, index: zoneIndex) ?? ""
        return icuSimpleFormat(text(0, 3) ?? "{0}", [place])
    }

    /// The generic name of a zone at a point in time: "Pacific Time", "PT". nil when the locale has no such name.
    /// `canonical`: the identifier of CLDR for the zone.
    func generic(_ zone: TimeZoneRules, canonical: String, long: Bool, at seconds: Double, offset: (standard: Int, daylight: Int)) -> String? {
        let type = long ? 0 : 3
        if let own = text(2 + type, canonical) { return own }
        guard let metazone = metazone(of: canonical, at: seconds) else { return nil }
        let time = Int(seconds.rounded(.down))
        var name: String?
        // A zone with no daylight saving in the half year before and after: its standard name,
        // unless that is the generic name of the metazone.
        var useStandard = false
        if offset.daylight == 0 {
            useStandard = true
            let range = 184
            if let before = zone.previousChange(atOrBefore: time, days: range), time - before.time < range * 86_400, before.daylightBefore != 0 {
                useStandard = false
            } else if let after = zone.nextChange(after: time, days: range), after.time - time < range * 86_400, after.daylightAfter != 0 {
                useStandard = false
            }
        }
        let metazoneName = text(8 + type, "+" + metazone)
        if useStandard, let standard = self.name(of: canonical, type: type + 1, at: seconds) {
            name = standard
            if let metazoneName, standard.lowercased() == metazoneName.lowercased() { name = nil }
        }
        if name == nil, let metazoneName {
            // The name of the metazone, when the zone has the offset of the zone that the metazone has
            // for the region of the locale. Otherwise the place is added: "Pacific Time (Canada)".
            name = metazoneName
            let target = localeRegion ?? text(0, 8) ?? ""
            if let golden = referenceZone(of: metazone, region: target), golden != canonical,
               let other = TimeZoneRules.find(golden, rules: zone.rules, names: zone.names) {
                let there = other.offset(atLocalSeconds: time + offset.standard + offset.daylight)
                if there.standard != offset.standard || there.daylight != offset.daylight {
                    name = partialLocation(canonical, metazone: metazone, name: metazoneName)
                }
            }
        }
        return name
    }

    /// "Pacific Time (Canada)": the name of a metazone with the place of the zone.
    private func partialLocation(_ zone: String, metazone: String, name: String) -> String {
        var place: String
        if let region = region(of: zone) {
            place = referenceZone(of: metazone, region: region.code) == zone ? regionName(region.code) : exemplarCity(of: zone) ?? ""
        } else {
            place = exemplarCity(of: zone) ?? zone
        }
        return icuSimpleFormat(text(0, 6) ?? "{1} ({0})", [place, name])
    }

    // ------------------------------------------------------------ offsets

    /// The parts of an offset pattern: "+HH:mm" is "+", hours, ":", minutes.
    enum OffsetPart { case literal(String), hours, minutes, seconds }

    private static func parts(_ pattern: Substring) -> [OffsetPart] {
        // On the UTF-8 bytes: the letters and the quote are ASCII (S2, 2026-11-28: by Characters, and a String grown
        // one Character at a time, it was 40% of a short zone name in the GMT format).
        var parts: [OffsetPart] = [], literal: [UInt8] = []
        parts.reserveCapacity(5)
        var last: UInt8 = 0
        func flush() { if !literal.isEmpty { parts.append(.literal(String(decoding: literal, as: UTF8.self))); literal.removeAll(keepingCapacity: true) } }
        var quoted = false
        for byte in pattern.utf8 {
            if byte == UInt8(ascii: "'") { quoted.toggle(); last = 0; continue }
            if !quoted, byte == UInt8(ascii: "H") || byte == UInt8(ascii: "m") || byte == UInt8(ascii: "s") {
                if last != byte {
                    flush()
                    parts.append(byte == UInt8(ascii: "H") ? .hours : byte == UInt8(ascii: "m") ? .minutes : .seconds)
                }
                last = byte
            } else {
                literal.append(byte)
                last = 0
            }
        }
        flush()
        return parts
    }

    /// An offset from UTC with the words of the locale: "GMT+01:00", or "GMT+1" in the short form.
    func localizedGMT(_ offset: Int, short: Bool) -> String {
        // ICU4C writes no offset of 24 hours or more (a fixed offset can be one); the field is empty.
        guard abs(offset) < 86_400 else { return "" }
        // The offset 0 has a format of its own only when the locale gives one. CLDR 49 has none, and
        // ICU4C 80 then writes "GMT+0" and "GMT+00:00".
        if offset == 0, let zero = zeroFormat { return zero }
        let value = abs(offset)
        let hours = value / 3600, minutes = value / 60 % 60, seconds = value % 60
        var parts = offset < 0 ? negativeParts : positiveParts
        let minutesAt = parts.firstIndex { if case .minutes = $0 { return true } else { return false } }
        let hoursAt = parts.lastIndex { if case .hours = $0 { return true } else { return false } }
        if seconds != 0, let minutesAt {
            // Seconds come after the minutes, with what is between the hours and the minutes before them.
            var added: [OffsetPart] = [.seconds]
            if minutesAt > 0, case .literal(let text) = parts[minutesAt - 1] { added.insert(.literal(text), at: 0) }
            parts.insert(contentsOf: added, at: minutesAt + 1)
        } else if short && minutes == 0, let hoursAt {
            // The short form of a whole hour: the pattern up to its hours, and nothing after them.
            parts = Array(parts[...hoursAt])
        }
        var out = ""
        for part in parts {
            switch part {
            case .literal(let text): out += text
            case .hours: out += digits.text(hours, minimum: short ? 1 : 2)
            case .minutes: out += digits.text(minutes, minimum: 2)
            case .seconds: out += digits.text(seconds, minimum: 2)
            }
        }
        // "{0}" is the offset (S2, 2026-11-25: a split by a text of 3 characters cost most of the time of a short name).
        // The simple formatter that the date code already has: CLDR's GMT formats have one "{0}" and no apostrophe,
        // so its quoting changes nothing.
        return icuSimpleFormat(gmtFormat, [out])
    }

}

/// The writer of zone names that DatePatterns calls through the hook of the app's data: the forms z, v, O, the long GMT
/// of Z, and V, VVV, VVVV (the forms that need the names of the locale).
final class ZoneNameFormat: ZoneNameWriter {
    static let shared = ZoneNameFormat()

    /// The names of the last table and locale: its locale resolved and its offset patterns parsed once (overnight T17;
    /// made on every format before). One slot (the user, 2026-12-02: small, with an aggressive eviction): an app mostly
    /// formats in one locale; another locale replaces it.
    let last = Mutex<ZoneNames?>(nil)

    func names(_ table: TableReader, _ locale: String, _ digits: Digits) -> ZoneNames {
        last.withLock { cached in
            if let cached, cached.isFor(table, locale, digits) { return cached }
            let made = ZoneNames(table: table, locale: locale, digits: digits)
            cached = made
            return made
        }
    }

    /// The text of a time zone field with a name, as ICU4C: z a name of the zone at that time ("PST", "Pacific Standard
    /// Time"); v a name of the zone for the whole year ("PT", "Pacific Time"); O and the long Z an offset with the words of
    /// the locale; V the short identifier, the identifier, the city, or the place of the zone ("Los Angeles Time").
    /// A form with no name in the data is the offset with the words of the locale.
    /// DatePatterns calls this only for a context with a zone, and not for the offsets in digits (Z of 1 to 3 and 5
    /// letters, X, x), which it writes itself.
    package func text(_ letter: UInt8, _ count: Int, _ context: ZoneContext, zone: TimeZoneRules, locale requestedLocale: String, digits: Digits) -> String {
        let names = names(zone.names, requestedLocale, digits)
        /// A name of the zone at that time: 1 long standard, 2 long daylight, 4 short standard, 5 short daylight.
        func specific(long: Bool) -> String? {
            let type = (long ? 1 : 4) + (context.daylight != 0 ? 1 : 0)
            guard let zoneIndex = names.canonicalIndex(zone.identifier) else { return nil }
            return names.name(ofIndex: zoneIndex, type: type, at: context.seconds)
        }
        switch letter {   // on the byte (S2, 2026-11-24: a Character compares grapheme clusters)
        case UInt8(ascii: "z"):
            return count < 4 ? specific(long: false) ?? names.localizedGMT(context.offset, short: true)
                : specific(long: true) ?? names.localizedGMT(context.offset, short: false)
        case UInt8(ascii: "v"):
            guard count == 1 || count == 4 else { return "" }
            let canonical = names.canonical(zone.identifier)
            let offset = (context.offset - context.daylight, context.daylight)
            return names.generic(zone, canonical: canonical, long: count == 4, at: context.seconds, offset: offset)
                ?? names.genericLocation(of: canonical) ?? names.localizedGMT(context.offset, short: count == 1)
        case UInt8(ascii: "Z"):
            // 4, and 6 or more (as ICU4C): the long GMT form.
            return names.localizedGMT(context.offset, short: false)
        case UInt8(ascii: "O"):
            // Only 1 and 4 letters: other widths write nothing in ICU4C.
            return count == 1 || count == 4 ? names.localizedGMT(context.offset, short: count == 1) : ""
        case UInt8(ascii: "V"):
            guard count <= 4 else { return "" }   // 5 letters or more: nothing, as in ICU4C
            // The canonical identifier and its index, searched once (S2, 2026-11-28).
            let canonical = names.canonicalNameAndIndex(zone.identifier)
            switch count {
            case 1: return canonical.index.flatMap { names.text(16, $0) } ?? "unk"
            case 2: return zone.identifier
            case 3: return names.exemplarCity(of: canonical.name, index: canonical.index) ?? names.exemplarCity(of: "Etc/Unknown") ?? "Unknown"
            default: return names.genericLocation(of: canonical.name, index: canonical.index) ?? names.localizedGMT(context.offset, short: false)
            }
        default:
            return ""
        }
    }
}

/// The hook of the app's data names this when the app links TimeZoneNames (the data tool writes the hook).
@_cdecl("icu4s_zone_names")
public func icu4sZoneNames() -> UnsafeRawPointer {
    UnsafeRawPointer(Unmanaged.passUnretained(ZoneNameFormat.shared).toOpaque())
}
