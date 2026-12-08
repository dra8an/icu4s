// The data set in format 3: one list of locales, shared by a table for each kind.
// The layout is described in DataBuild/tables.py. This file writes the same bytes.

import TableConverters
import UnicodeConverters

public struct FormatError: Error, CustomStringConvertible {
    public let description: String
    public init(_ description: String) { self.description = description }
}

/// The locales of a data set: each with its parent.
public struct LocaleList: Equatable, Sendable {
    /// locale -> parent. Root ("und") has the parent "".
    public private(set) var parentOf: [String: String] = [:]

    public init() {}

    public var locales: [String] { parentOf.keys.sorted(by: byBytes) }
    public var count: Int { parentOf.count }
    public func contains(_ locale: String) -> Bool { parentOf[locale] != nil }
    public func parent(of locale: String) -> String? { parentOf[locale].flatMap { $0.isEmpty ? nil : $0 } }
    public mutating func add(_ locale: String, parent: String?) { parentOf[locale] = parent ?? "" }

    /// The locale, then its parent, and so on up to root.
    public func chain(_ locale: String) -> [String] {
        var result: [String] = []
        var step: String? = locale
        while let current = step {
            result.append(current)
            step = parent(of: current)
        }
        return result
    }

    /// The locale that a lookup of an identifier starts from, as the library finds it.
    public func start(_ identifier: String) -> String {
        var candidate = identifier
        while !contains(candidate) {
            guard let dash = candidate.lastIndex(of: "-") else { return "und" }
            candidate = String(candidate[..<dash])
        }
        return candidate
    }

    static let header = 32

    public func bytes() -> [UInt8] {
        let order = locales
        let index = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
        var records = ByteWriter(), pool = ByteWriter()
        for locale in order {
            records.u16(pool.count)
            records.u16(parent(of: locale).map { index[$0]! } ?? 0xFFFF)
            pool.u8(locale.utf8.count)
            pool.append(Array(locale.utf8))
        }
        pool.pad()
        var out = ByteWriter()
        out.append(Array("I4SL".utf8))
        out.u16(Registry.format)
        out.u16(0)
        out.u32(LocaleList.header + records.count + pool.count)
        out.u32(order.count)
        out.u32(crc32(records.bytes + pool.bytes))
        out.u32(LocaleList.header)
        out.u32(LocaleList.header + records.count)
        out.u32(pool.count)
        out.append(records.bytes)
        out.append(pool.bytes)
        return out.bytes
    }

    public var stamp: Int { ByteReader(bytes: bytes()).u32(16) }

    public init(bytes: [UInt8]) throws {
        let data = ByteReader(bytes: bytes)
        guard bytes.count >= LocaleList.header, Array(bytes[0..<4]) == Array("I4SL".utf8) else { throw FormatError("not a list of locales") }
        let count = data.u32(12), recordsAt = data.u32(20), poolAt = data.u32(24)
        guard data.u16(4) == Registry.format, data.u32(8) == bytes.count, data.u32(16) == crc32(bytes[recordsAt...]) else {
            throw FormatError("the list of locales has a bad version, length or stamp")
        }
        var identifiers: [String] = []
        for i in 0..<count {
            let at = poolAt + data.u16(recordsAt + 4 * i)
            identifiers.append(String(decoding: data.slice(at + 1, data.u8(at)), as: UTF8.self))
        }
        for i in 0..<count {
            let parent = data.u16(recordsAt + 4 * i + 2)
            add(identifiers[i], parent: parent == 0xFFFF ? nil : identifiers[parent])
        }
    }
}

/// One kind: for each locale that has any, its own entries. A text is its UTF-8 bytes.
public struct Table: Equatable, Sendable {
    public let kind: String
    /// locale -> key -> text, only for the locales that have entries.
    public var entries: [String: [Int: [UInt8]]] = [:]
    /// The locales of the list whose data in this kind is not complete.
    public var partial: Set<String> = []
    /// Kinds with calendars: the calendars that the table has in full.
    public var calendars: Set<Int> = []
    /// Kinds with calendars: for a set (calendar * 256 + set), the set that root names as "the same".
    public var fallbacks: [Int: Int] = [:]
    /// dates/patterns: the identifiers of the skeletons.
    public var strings: [String] = []

    public init(kind: String) { self.kind = kind }

    /// The text of a key in a locale or its parents, and the locale that has it.
    public func direct(_ locales: LocaleList, _ locale: String, _ key: Int) -> (text: [UInt8], source: String)? {
        for step in locales.chain(locale) {
            if let text = entries[step]?[key] { return (text, step) }
        }
        return nil
    }

    /// The full lookup: for dates/names it follows the fallbacks of the sets.
    public func lookup(_ locales: LocaleList, _ locale: String, _ key: Int) -> (text: [UInt8], source: String)? {
        let first = key >> 16
        var key = key
        for _ in 0..<8 {
            if let found = direct(locales, locale, key) { return found }
            guard Registry.calendarKinds.contains(kind), let target = fallbacks[key >> 16] else { break }
            key = target << 16 | key & 0xFFFF
        }
        // A set can inherit the items of another set: the eras of the Japanese calendar.
        if let inherited = fallbacks[first | Table.inherits] { return lookup(locales, locale, inherited << 16 | key & 0xFFFF) }
        return nil
    }

    /// The bit of a set in the "from" of a fallback that makes it an inheritance (see DataBuild/tables.py).
    public static let inherits = 128

    /// Kinds with calendars: the items that a set has. Root has every item of every set, or a fallback
    /// to a set that has them. The items of a set that it inherits are added.
    public func items(_ group: Int) -> [Int] {
        let first = group
        var group = group, found: [Int] = []
        for _ in 0..<8 {
            found = (entries["und"] ?? [:]).keys.filter { $0 >> 16 == group }.map { $0 & 0xFFFF }.sorted()
            guard found.isEmpty, let next = fallbacks[group] else { break }
            group = next
        }
        if let inherited = fallbacks[first | Table.inherits] { found = Set(found).union(items(inherited)).sorted() }
        return found
    }

    /// dates/names: the table with these calendars, and the sets that their fallbacks reach.
    public func cutCalendars(_ asked: [String]) -> Table {
        let codes = Set(asked.compactMap { Registry.calendars[$0] }).intersection(calendars)
        var reached = Set(0..<256)   // calendar 0: what belongs to no calendar
        // Every set of the calendar (the low 8 bits): not only the 40 sets of names, also the names of the years of a
        // cycle (40), the leap month patterns (41-47) and the day of a month (48), which a cut to 0..<40 left out of every
        // app (found 2026-11-24 by Tests/Benchmark: an app with the Chinese calendar wrote "1989(6)" for "1989(ji-si)").
        var groups = codes.flatMap { calendar in (0..<256).map { calendar << 8 | $0 } }
        while let start = groups.popLast() {
            var group: Int? = start
            while let current = group, !reached.contains(current) {
                reached.insert(current)
                if let inherited = fallbacks[current | Table.inherits] {
                    reached.insert(current | Table.inherits)
                    groups.append(inherited)
                }
                group = fallbacks[current]
            }
        }
        var result = Table(kind: kind)
        result.calendars = codes
        result.strings = strings
        result.fallbacks = fallbacks.filter { reached.contains($0.key) }
        for (locale, own) in entries {
            let left = own.filter { reached.contains($0.key >> 16) }
            if !left.isEmpty { result.entries[locale] = left }
        }
        return result
    }

    /// converters: the table with these converters. A name is any name of a converter that ICU4C takes
    /// ("windows-1252", "ibm-1047,swaplfnl"), found in the alias table `aliases` (the value of converters/names); without
    /// it, ICU4C's canonical name ("ibm-5348_P100-1997"). A converter that extends the table of another converter (an
    /// extension-only table) brings that converter with it. The same as cut_converters of DataBuild/tables.py.
    public func cutConverters(_ asked: [String], aliases: [UInt8]? = nil) -> Table {
        var names = Set<String>()
        for name in asked {
            let base = String(name.split(separator: ",", maxSplits: 1, omittingEmptySubsequences: false)[0])
            var canonical = aliases.flatMap { Registry.converterName(in: $0, base) }
            if let aliases, canonical == nil, base.hasPrefix("x-") { canonical = Registry.converterName(in: aliases, String(base.dropFirst(2))) }
            // The options of the name, then those of the canonical name, as ICU4C reads them; a converter with states
            // brings the tables that it reads.
            let parts = name.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            let canonicalParts = canonical.map { $0.split(separator: ",", omittingEmptySubsequences: false).map(String.init) } ?? []
            let found = canonicalParts.first ?? base
            names.insert(found)
            let options = Array(parts.dropFirst()) + Array(canonicalParts.dropFirst())
            names.formUnion(Registry.statefulTables(([found] + options).joined(separator: ",")))
        }
        var numbers = Set(names.map(Registry.converterNumber))
        for own in entries.values {
            for number in numbers {
                if let base = Registry.extensionBase(own[number]) { numbers.insert(Registry.converterNumber(base)) }
            }
        }
        var result = Table(kind: kind)
        for (locale, own) in entries {
            let left = own.filter { numbers.contains($0.key) }
            if !left.isEmpty { result.entries[locale] = left }
        }
        return result
    }

    /// currencies: the table with these currencies, and what belongs to no currency.
    public func cutCurrencies(_ asked: [String]) -> Table {
        var codes: Set<Int> = [0]
        for name in asked { if let code = Registry.currencyCode(name) { codes.insert(code) } }
        var result = Table(kind: kind)
        for (locale, own) in entries {
            let left = own.filter { codes.contains($0.key >> 16) }
            if !left.isEmpty { result.entries[locale] = left }
        }
        return result
    }

    /// units: the table with these units ("meter", or with the category: "length-meter").
    /// What belongs to no unit (the patterns that make a compound unit: "per", square, "kilo") stays only when
    /// a unit that is asked for is not a unit of the table: then it is a compound unit.
    /// `conversion`: the data set has the kind units/conversion; then the list of the simple units stays, for
    /// reading the units of a conversion, and the list patterns of mixed units and the regions of the locales.
    public func cutUnits(_ asked: [String], conversion: Bool = false) -> Table {
        let known = Set(units.map { Registry.unitNumber(String($0.split(separator: "-", maxSplits: 1).last!)) })
        var numbers: Set<Int> = []
        var compounds: [String] = []
        for name in asked {
            let whole = Registry.unitNumber(name)
            numbers.insert(whole)
            var isKnown = known.contains(whole)
            if let dash = name.firstIndex(of: "-") {
                let short = Registry.unitNumber(String(name[name.index(after: dash)...]))
                numbers.insert(short)
                isKnown = isKnown || known.contains(short)
            }
            if !isKnown { compounds.append(name) }
        }
        // A compound unit is made of simple units: every simple unit whose name is in the name of the compound unit
        // stays, and the list of the simple units and of the old names, which the library reads a compound unit with.
        let simpleKey = 1 << 14 | 11, oldNameKey = 1 << 14 | 12
        for (key, value) in entries["und"] ?? [:] where key & 0xFFFF == simpleKey {
            let name = String(decoding: value, as: UTF8.self).split(separator: " ").last.map(String.init) ?? ""
            if compounds.contains(where: { $0.contains(name) }) { numbers.insert(Registry.unitNumber(name)) }
        }
        // The patterns of a duration in numbers (unit 40) stay when an hour, a minute or a second is asked for, and the list
        // patterns of units (unit 6), which join the measures of a duration (Durations, overnight T10).
        let durations = !numbers.isDisjoint(with: ["hour", "minute", "second"].map(Registry.unitNumber))
        var result = Table(kind: kind)
        for (locale, own) in entries {
            let left = own.filter { key, _ in
                (!compounds.isEmpty && key >> 16 < 64) || (conversion && (key >> 16 == 6 || key >> 16 == 7)) || (durations && (key >> 16 == 40 || key >> 16 == 6))
                    || ((!compounds.isEmpty || conversion) && (key & 0xFFFF == simpleKey || key & 0xFFFF == oldNameKey))
                    || numbers.contains(key >> 16)
            }
            if !left.isEmpty { result.entries[locale] = left }
        }
        return result
    }

    /// units: the units that the table has, with their categories ("length-meter").
    public var units: [String] {
        (entries["und"] ?? [:]).filter { $0.key & 0xFFFF == 1 << 14 | 9 }.map { String(decoding: $0.value, as: UTF8.self) }.sorted(by: byBytes)
    }

    // Decision 168.
    /// collation: the table with another root (key 0 of und): the tailorings are the same.
    public func withCollationRoot(_ root: [UInt8]) -> Table {
        var result = self
        result.entries["und", default: [:]][0] = root
        return result
    }

    /// collation/types: the table with only these collation types (ICU4C's names). The same as cut_collation_types.
    public func cutCollationTypes(_ asked: [String]) -> Table {
        let keep = Set(asked.compactMap { Registry.collationTypes.firstIndex(of: $0) })
        var result = Table(kind: kind)
        for (locale, own) in entries {
            let left = own.filter { keep.contains($0.key) }
            if !left.isEmpty { result.entries[locale] = left }
        }
        return result
    }

    /// transliteration: only the values that these identifiers need (their "deps:" lists) and the values that every
    /// transliterator reads; no "deps:" values. The same as cut_transliteration.
    public func cutTransliteration(_ ids: [String]) -> Table {
        let root = entries["und"] ?? [:]
        var keep = Set(["likely", "bundles", "parents", "scripts"].map(Registry.transliterationKey))
        for (key, value) in root where value.starts(with: Array("anytarget\t".utf8)) { keep.insert(key) }
        for id in ids {
            guard let value = root[Registry.transliterationKey("deps:" + id.lowercased())] else { continue }
            let fields = String(decoding: value, as: UTF8.self).split(separator: "\t", omittingEmptySubsequences: false)
            guard fields.count > 2 else { continue }
            for hex in fields[2].split(separator: " ") { if let key = Int(hex, radix: 16) { keep.insert(key) } }
        }
        var result = Table(kind: kind)
        let left = root.filter { keep.contains($0.key) }
        if !left.isEmpty { result.entries["und"] = left }
        return result
    }

    // Decision 147.
    /// transliteration: the identifiers of the transliterators of the data (their "deps:" values).
    public var transliterators: [String] {
        (entries["und"] ?? [:]).values.compactMap { value in
            guard value.starts(with: Array("deps\t".utf8)) else { return nil }
            return String(decoding: value, as: UTF8.self).split(separator: "\t", omittingEmptySubsequences: false)[1].description
        }.sorted(by: byBytes)
    }

    // Decision 144.
    /// transliteration: the property kinds that a transliterator of the data reads (its "deps:" value); nil
    /// when the data has no list for the identifier.
    public func transliterationProperties(_ id: String) -> [String]? {
        guard let value = entries["und"]?[Registry.transliterationKey("deps:" + id.lowercased())] else { return nil }
        let fields = String(decoding: value, as: UTF8.self).split(separator: "\t", omittingEmptySubsequences: false)
        return fields.count > 3 ? fields[3].split(separator: " ").map(String.init) : []
    }

    /// regions/preferences without key 1, the likely regions of languages, which only an app that asks for them gets.
    public func withoutLikelyRegions() -> Table {
        var result = Table(kind: kind)
        for (locale, own) in entries {
            let left = own.filter { $0.key != 1 }
            if !left.isEmpty { result.entries[locale] = left }
        }
        return result
    }

    /// regions/preferences: the table with these regions and the world (001), and the regions valid for rg (key 0).
    /// With no region at all, the table is empty: the keyword rg then changes nothing.
    public func cutRegions(_ regions: [String]) -> Table {
        guard !regions.isEmpty else { return Table(kind: kind) }
        let keep = Set(regions.compactMap(Registry.regionNumber)).union([Registry.regionNumber("001")!, 0])
        var result = Table(kind: kind)
        for (locale, own) in entries {
            let left = own.filter { keep.contains($0.key >> 2) }
            if !left.isEmpty { result.entries[locale] = left }
        }
        return result
    }

    /// currencies: the table with the currency of these regions only, and not of the other regions.
    public func cutCurrencyRegions(_ regions: Set<String>) -> Table {
        let keep = Set(regions.compactMap(Registry.currencyRegionKey))
        var result = Table(kind: kind)
        for (locale, own) in entries {
            let left = own.filter { key, _ in
                key >> 16 != 0 || !(Registry.currencyRegionSet...Registry.currencyRegionSet + 2).contains(key >> 8) || keep.contains(key)
            }
            if !left.isEmpty { result.entries[locale] = left }
        }
        return result
    }

    /// currencies: the codes that the table has.
    public var currencies: [String] {
        var codes: Set<Int> = []
        for own in entries.values { for key in own.keys where key >> 16 != 0 { codes.insert(key >> 16) } }
        return codes.map(Registry.currencyName).sorted(by: byBytes)
    }

    // Decision 115.
    /// zones/rules and zones/names: the table with these zones, what they need, and nothing of the other zones.
    ///
    /// zones/rules: an alias needs the zone that has its rules. zones/names: a zone needs its identifier of
    /// CLDR, and the metazones that it is in at any time. The strings of the section are only what is kept,
    /// so the items of the keys get new numbers.
    /// `recent` (zones/rules only): more zones, with only their rules from `Registry.recentZoneYear` on; "*"
    /// in it is every zone. A zone of `asked` keeps all its rules. The same as cut_zones of DataBuild/tables.py.
    /// The record of a zone with only its rules from 1 January of `year` (UTC) on: the transitions before that
    /// instant are gone, and the type in force at it becomes type 0 (the type before the first transition). Byte 9 of the
    /// header is 1, bytes 10 and 11 the year. A zone with no transition before the instant keeps its record. The same as
    /// recent_record of DataBuild/kind_zone_rules.py, byte for byte.
    static func recentZoneRecord(_ data: [UInt8], year: Int) -> [UInt8] {
        let r = ByteReader(bytes: data)
        func s32(_ at: Int) -> Int { Int(Int32(truncatingIfNeeded: r.u32(at))) }
        func s64(_ at: Int) -> Int { Int(Int64(bitPattern: UInt64(r.u32(at)) | UInt64(r.u32(at + 4)) << 32)) }
        let count = r.u8(1), sizes = [r.u16(2), r.u16(4), r.u16(6)], final = r.u8(8)
        let offsets = (0..<(2 * count)).map { s32(12 + 4 * $0) }
        var at = 12 + 8 * count
        var times: [(time: Int, group: Int)] = []
        for (group, n) in sizes.enumerated() {
            for i in 0..<n { times.append((group == 1 ? s32(at + 4 * i) : s64(at + 8 * i), group)) }
            at += (group == 1 ? 4 : 8) * n
        }
        let typeMap = Array(data[at..<(at + times.count)])
        at += times.count
        at += (4 - at % 4) % 4
        let finalRule = final == 1 ? Array(data[at..<(at + 52)]) : []
        // 1 January of the year, 00:00 UTC: the days from 1970 (the civil calendar, proleptic Gregorian).
        let y = year - 1, days = 365 * y + y / 4 - y / 100 + y / 400 - 719_162
        let since = days * 86_400
        let first = times.firstIndex { $0.time >= since } ?? times.count
        if first == 0 { return data }
        var order = [Int(typeMap[first - 1])]
        for t in typeMap[first...] where !order.contains(Int(t)) { order.append(Int(t)) }
        let kept = times[first...]
        let groups = (0..<3).map { g in kept.filter { $0.group == g }.map(\.time) }
        var out = ByteWriter()
        out.u8(1); out.u8(order.count); out.u16(groups[0].count); out.u16(groups[1].count); out.u16(groups[2].count)
        out.u8(final); out.u8(1); out.u16(year)
        for t in order { out.u32(offsets[2 * t]); out.u32(offsets[2 * t + 1]) }
        for time in groups[0] { out.u32(time); out.u32(time >> 32) }
        for time in groups[1] { out.u32(time) }
        for time in groups[2] { out.u32(time); out.u32(time >> 32) }
        for t in typeMap[first...] { out.u8(order.firstIndex(of: Int(t))!) }
        out.pad()
        out.append(finalRule)
        return out.bytes
    }

    public func cutZones(_ asked: [String], recent: [String]? = nil) -> Table {
        let index = Dictionary(uniqueKeysWithValues: strings.enumerated().map { ($1, $0) })
        let root = entries["und"] ?? [:]
        func text(_ key: Int) -> String? { root[key].map { String(decoding: $0, as: UTF8.self) } }
        var keep = Set(asked.filter { index[$0] != nil })
        var short: Set<String> = []
        if kind == "zones/rules" {
            for name in keep {
                if let alias = text(1 << 16 | index[name]!), let target = Int(alias) { keep.insert(strings[target]) }
            }
            if let recent {
                short = recent.contains(Manifest.all) ? Set(strings) : Set(recent.filter { index[$0] != nil })
                for name in short {
                    if let alias = text(1 << 16 | index[name]!), let target = Int(alias) { short.insert(strings[target]) }
                }
                short.subtract(keep)
                keep.formUnion(short)
            }
        } else {
            // The city of a zone with no city is the city of the zone "unknown": that name always stays.
            if index["Etc/Unknown"] != nil { keep.insert("Etc/Unknown") }
            for name in keep {
                if let canonical = text(15 << 16 | index[name]!) { keep.insert(canonical) }
            }
            for name in keep {
                for period in (text(14 << 16 | index[name]!) ?? "").split(separator: ";") {
                    let metazone = "+" + (period.split(separator: ",", omittingEmptySubsequences: false).first ?? "")
                    if index[metazone] != nil { keep.insert(metazone) }
                }
                // The region of the zone, for its name in the generic name of the zone.
                let region = "=" + (text(18 << 16 | index[name]!) ?? "").filter { $0 != "!" }
                if index[region] != nil { keep.insert(region) }
            }
        }
        var result = Table(kind: kind)
        result.strings = keep.sorted(by: byBytes)
        let newIndex = Dictionary(uniqueKeysWithValues: result.strings.enumerated().map { (index[$1]!, $0) })
        for (locale, own) in entries {
            var left: [Int: [UInt8]] = [:]
            for (key, value) in own {
                let set = key >> 16, item = key & 0xFFFF
                if kind == "zones/names" && set == 0 {
                    left[key] = value                      // the formats of the locale
                } else if let renumbered = newIndex[item] {
                    var value = value
                    if kind == "zones/rules" && set == 1, let target = Int(String(decoding: value, as: UTF8.self)) {
                        value = Array(String(newIndex[target]!).utf8)   // an alias: the new number of its zone
                    }
                    if kind == "zones/rules" && set == 0 && short.contains(strings[item]) {
                        value = Table.recentZoneRecord(value, year: Registry.recentZoneYear)
                    }
                    left[set << 16 | renumbered] = value
                }
            }
            if !left.isEmpty { result.entries[locale] = left }
        }
        return result
    }

    static let header = 64

    func section() -> [UInt8] {
        var out = ByteWriter()
        if Registry.calendarKinds.contains(kind) {
            out.u32(calendars.reduce(0) { $0 | 1 << $1 })
            out.u32(fallbacks.count)
            for (group, target) in fallbacks.sorted(by: { $0.key < $1.key }) {
                out.u16(group)
                out.u16(target)
            }
        } else if strings.isEmpty {
            return []
        }
        if !strings.isEmpty {
            var offsets = ByteWriter(), texts = ByteWriter()
            for text in strings {
                offsets.u16(2 * strings.count + texts.count)
                texts.u8(text.utf8.count)
                texts.append(Array(text.utf8))
            }
            out.u32(strings.count)
            out.append(offsets.bytes)
            out.append(texts.bytes)
            out.pad()
        }
        return out.bytes
    }

    public func bytes(_ locales: LocaleList) throws -> [UInt8] {
        guard let code = Registry.kindCodes[kind], let size = Registry.keySizes[kind] else { throw FormatError("not a kind: \(kind)") }
        var pool = ByteWriter()
        var placed: [[UInt8]: Int] = [:]
        let large = Registry.largeValueKinds.contains(kind)
        func reference(_ text: [UInt8]) -> Int {
            if let at = placed[text] { return at }
            placed[text] = pool.count
            if large { pool.u32(text.count) } else { pool.u16(text.count) }
            pool.append(text)
            return placed[text]!
        }
        let order = locales.locales
        if let stray = entries.keys.first(where: { !locales.contains($0) }) {
            throw FormatError("the table \(kind) has entries for \(stray), which is not in the list of locales")
        }
        var indexes = ByteWriter(), firsts = ByteWriter(), keys = ByteWriter(), references = ByteWriter()
        var count = 0, withEntries = 0
        // The texts of one locale are next to each other in the pool.
        for (index, locale) in order.enumerated() {
            guard let own = entries[locale], !own.isEmpty else { continue }
            withEntries += 1
            indexes.u16(index)
            firsts.u32(count)
            for (key, text) in own.sorted(by: { $0.key < $1.key }) {
                if size == 2 { keys.u16(key) } else { keys.u32(key) }
                references.u32(reference(text))
            }
            count += own.count
        }
        firsts.u32(count)
        indexes.pad()
        keys.pad()
        var bits = ByteWriter()
        if !partial.isEmpty {
            bits.bytes = [UInt8](repeating: 0, count: (order.count + 7) / 8)
            for (index, locale) in order.enumerated() where partial.contains(locale) {
                bits.bytes[index / 8] |= 1 << UInt8(index % 8)
            }
            bits.pad()
        }
        let section = section()
        let indexesAt = Table.header
        let firstsAt = indexesAt + indexes.count
        let keysAt = firstsAt + firsts.count
        let referencesAt = keysAt + keys.count
        let sectionAt = referencesAt + references.count
        let bitsAt = sectionAt + section.count
        let poolAt = bitsAt + bits.count
        var out = ByteWriter()
        out.append(Array("I4SK".utf8))
        out.u16(Registry.format)
        out.u16(code)
        out.u32(poolAt + pool.count)
        out.u32(locales.stamp)
        out.u32(withEntries)
        out.u32(count)
        out.u32(indexesAt)
        out.u32(firstsAt)
        out.u32(keysAt)
        out.u32(referencesAt)
        out.u32(poolAt)
        out.u32(pool.count)
        out.u32(size)
        out.u32(section.isEmpty ? 0 : sectionAt)
        out.u32(section.count)
        out.u32(bits.count == 0 ? 0 : bitsAt)
        for part in [indexes, firsts, keys, references] { out.append(part.bytes) }
        out.append(section)
        out.append(bits.bytes)
        out.append(pool.bytes)
        return out.bytes
    }

    public init(bytes: [UInt8], locales: LocaleList) throws {
        let data = ByteReader(bytes: bytes)
        guard bytes.count >= Table.header, Array(bytes[0..<4]) == Array("I4SK".utf8) else { throw FormatError("not a table") }
        guard data.u16(4) == Registry.format, data.u32(8) == bytes.count, let kind = Registry.kindNames[data.u16(6)] else {
            throw FormatError("a table has a bad version, kind or length")
        }
        guard data.u32(12) == locales.stamp else { throw FormatError("the table \(kind) belongs to another list of locales") }
        self.kind = kind
        let withEntries = data.u32(16), indexesAt = data.u32(24), firstsAt = data.u32(28), keysAt = data.u32(32)
        let referencesAt = data.u32(36), poolAt = data.u32(40), size = data.u32(48), sectionAt = data.u32(52), bitsAt = data.u32(60)
        let order = locales.locales
        for i in 0..<withEntries {
            var own: [Int: [UInt8]] = [:]
            for entry in data.u32(firstsAt + 4 * i)..<data.u32(firstsAt + 4 * i + 4) {
                let key = size == 2 ? data.u16(keysAt + 2 * entry) : data.u32(keysAt + 4 * entry)
                let at = poolAt + data.u32(referencesAt + 4 * entry)
                own[key] = Registry.largeValueKinds.contains(kind) ? data.slice(at + 4, data.u32(at)) : data.slice(at + 2, data.u16(at))
            }
            entries[order[data.u16(indexesAt + 2 * i)]] = own
        }
        if bitsAt != 0 {
            for (index, locale) in order.enumerated() where data.u8(bitsAt + index / 8) >> (index % 8) & 1 == 1 {
                partial.insert(locale)
            }
        }
        if sectionAt != 0 {
            // Kinds with calendars: the calendars and the fallbacks. Then, for the kinds that have them, the strings.
            var stringsAt = sectionAt
            if Registry.calendarKinds.contains(kind) {
                let mask = data.u32(sectionAt)
                calendars = Set((0..<32).filter { mask >> $0 & 1 == 1 })
                let count = data.u32(sectionAt + 4)
                for i in 0..<count {
                    fallbacks[data.u16(sectionAt + 8 + 4 * i)] = data.u16(sectionAt + 8 + 4 * i + 2)
                }
                stringsAt = sectionAt + 8 + 4 * count
            }
            if sectionAt + data.u32(56) > stringsAt {
                for i in 0..<data.u32(stringsAt) {
                    let at = stringsAt + 4 + data.u16(stringsAt + 4 + 2 * i)
                    strings.append(String(decoding: data.slice(at + 1, data.u8(at)), as: UTF8.self))
                }
            }
        }
    }
}

/// What a kind is asked for in a cut. nil means all.
public struct CutRequest: Sendable {
    public var locales: [String]?
    public var calendars: [String]?
    /// For the kind numbers: more numbering systems to ship, beside the systems that the kept locales use.
    public var numberingSystems: [String]?
    /// For the kinds of time zones: the zones to ship. nil means all.
    public var zones: [String]?
    // Decision 115.
    /// For zones/rules: more zones, with only their rules from `Registry.recentZoneYear` on; "*": all zones.
    public var recentZones: [String]?
    /// For the kind of currencies: the currencies to ship. nil means all.
    public var currencies: [String]?
    /// For the kind of units: the units to ship ("meter", or with the category: "length-meter"). nil means all.
    public var units: [String]?
    /// For the kind of converters: the converters to ship (ICU4C's names). nil means all.
    public var converters: [String]?
    /// For the kind of region preferences: the regions to ship ("GB", "001"). nil means all; none, an empty table.
    public var regions: [String]?
    /// For the kind of region preferences: the likely regions of languages (key 1, 12.9 KB; overnight T5), for the week
    /// and hour cycle of an identifier with no region that the data does not have. false: left out; nil: kept (all).
    public var likelySubtags: Bool?
    /// For collation/types: the collation types to ship (ICU4C's names: "phonebook", "pinyin"). nil means all.
    public var collationTypes: [String]?
    // Overnight T25.
    /// For numbers/spellout: the styles whose rule sets ship ("cardinal", "ordinal/feminine", "cardinal/-/genitive";
    /// "*": all). nil means all.
    public var spelloutStyles: [String]?
    // Decision 168.
    /// For collation: "implicithan", ICU4C's other root; nil, the default root.
    public var collationRoot: String?
    /// For transliteration: the identifiers of the transliterators to ship ("Greek-Latin"). nil means all.
    public var transliterators: [String]?
    // Decision 144.
    /// For the kind unicodeset/patterns: the app's literal patterns, whose sets the cut resolves.
    public var patterns: [String]?
    public init(locales: [String]? = nil, calendars: [String]? = nil, numberingSystems: [String]? = nil, zones: [String]? = nil, currencies: [String]? = nil,
                units: [String]? = nil, converters: [String]? = nil, regions: [String]? = nil) {
        self.regions = regions
        self.currencies = currencies
        self.converters = converters
        self.units = units
        self.locales = locales
        self.calendars = calendars
        self.numberingSystems = numberingSystems
        self.zones = zones
    }
}

/// The list of locales and the tables that share it.
public struct DataSet: Sendable {
    public var locales: LocaleList
    public var tables: [String: Table]

    public init(locales: LocaleList, tables: [String: Table] = [:]) {
        self.locales = locales
        self.tables = tables
    }

    /// The kinds in the order of their codes: the order of the tables in a pack file.
    public var kinds: [String] { tables.keys.sorted { Registry.kindCodes[$0]! < Registry.kindCodes[$1]! } }

    /// What the library reports for a locale identifier.
    public func isComplete(_ kind: String, _ identifier: String) -> Bool {
        let start = locales.start(identifier)
        return start == identifier && !(tables[kind]?.partial.contains(start) ?? true)
    }

    /// The region in a locale identifier: "GB" of "en-GB", "419" of "es-419". nil when it has none.
    public static func region(ofIdentifier identifier: String) -> String? {
        for part in identifier.split(separator: "-").dropFirst() {
            if (part.count == 2 && part.allSatisfy { $0.isLetter }) || (part.count == 3 && part.allSatisfy { $0.isNumber }) {
                return part.uppercased()
            }
        }
        return nil
    }

    /// The zones that the generic names of these zones need the rules of. The generic name of a zone
    /// is the name of its metazone ("Pacific Time") when the zone has the same offset as the zone that
    /// the metazone has for the region of the locale. So the rules of that zone must be there.
    /// `locales`: the locales that the names are for, or nil for all.
    public func referenceZones(_ zones: [String], locales asked: [String]?) -> [String] {
        guard let names = tables["zones/names"] else { return [] }
        let index = Dictionary(uniqueKeysWithValues: names.strings.enumerated().map { ($1, $0) })
        let root = names.entries["und"] ?? [:]
        func text(_ set: Int, _ name: String) -> String? {
            index[name].flatMap { root[set << 16 | $0] }.map { String(decoding: $0, as: UTF8.self) }
        }
        var regions: Set<String>?
        if let asked {
            regions = ["001"]
            for locale in asked {
                var region = DataSet.region(ofIdentifier: locale)
                for step in locales.chain(locales.start(locale)) where region == nil {
                    region = names.entries[step]?[8].map { String(decoding: $0, as: UTF8.self) }
                }
                regions!.insert(region ?? "001")
            }
        }
        var found: Set<String> = []
        for asked in zones where index[asked] != nil {
            let zone = text(15, asked) ?? asked
            for period in (text(14, zone) ?? "").split(separator: ";") {
                let metazone = "+" + (period.split(separator: ",", omittingEmptySubsequences: false).first ?? "")
                var byRegion: [String: String] = [:]
                for pair in (text(17, metazone) ?? "").split(separator: ";") {
                    let parts = pair.split(separator: "=", maxSplits: 1)
                    if parts.count == 2 { byRegion[String(parts[0])] = String(parts[1]) }
                }
                let wanted = regions.map { Set($0.map { byRegion[$0] != nil ? $0 : "001" }) } ?? Set(byRegion.keys)
                for region in wanted {
                    if let reference = byRegion[region], reference != zone { found.insert(reference) }
                }
            }
        }
        return found.sorted()
    }

    /// The data set with only what the requests ask for, and the number of helper records.
    ///
    /// The list of the result has the locales that a table keeps, and helper records. A helper
    /// record is a locale that no table keeps. It is in the list for one of 2 reasons.
    /// The right parent: es-AR has the parent es-419. With es-419 in the list and es-AR not, a
    /// lookup of es-AR by its identifier alone would start at es. The record sends it to es-419.
    /// Complete: de-DE has no entries of its own. With de in a table, the data of de-DE in that
    /// table is complete, and the record lets the lookup say so. A locale that has nothing but
    /// the entries of root gets no record.
    ///
    /// Each table then has one bit for each locale of the list: the data of the locale in this
    /// kind is not complete. A lookup of a locale that is not in the list is never complete.
    public func cut(_ requests: [String: CutRequest], helpers: Bool = true) -> (data: DataSet, helpers: Int) {
        var byKey: [String: Table] = [:]
        var kept: [String: Set<String>] = [:]
        for (kind, request) in requests {
            guard var table = tables[kind] else { continue }
            if let calendars = request.calendars, Registry.calendarKinds.contains(kind) { table = table.cutCalendars(calendars) }
            if var zones = request.zones, Registry.zoneKinds.contains(kind) {
                if kind == "zones/rules", let names = requests["zones/names"] { zones += referenceZones(zones, locales: names.locales) }
                table = table.cutZones(zones, recent: kind == "zones/rules" ? request.recentZones : nil)
            }
            if request.collationRoot == "implicithan", kind == "collation" {
                // As the Python cut (a KeyError): never the default root in its place (`Tool.cut` checks first).
                guard let root = tables["collation/implicithan"]?.entries["und"]?[0] else { preconditionFailure("the pack has no root implicithan") }
                table = table.withCollationRoot(root)
            }
            if let styles = request.spelloutStyles, kind == "numbers/spellout" { table = table.cutSpellout(styles) }
            if let types = request.collationTypes, kind == "collation/types" { table = table.cutCollationTypes(types) }
            if let ids = request.transliterators, kind == "transliteration" { table = table.cutTransliteration(ids) }
            if let patterns = request.patterns, kind == Registry.patternKind, let resolved = try? resolvedPatterns(patterns) { table = resolved }
            if let regions = request.regions, Registry.regionKinds.contains(kind) { table = table.cutRegions(regions) }
            if Registry.regionKinds.contains(kind), request.likelySubtags == false { table = table.withoutLikelyRegions() }
            if let currencies = request.currencies, Registry.currencyKinds.contains(kind) { table = table.cutCurrencies(currencies) }
            if let converters = request.converters, Registry.converterKinds.contains(kind) {
                table = table.cutConverters(converters, aliases: tables["converters/names"]?.entries["und"]?[0])
            }
            // The names of the converters that ship, and of those that need no table (UTF-8, ISO-2022, ...: a name reaches
            // them whatever the app ships), when the app ships only some converters (overnight T15, decision 213); not
            // the names of ICU4C's converters whose tables the data does not have (no app can open them).
            if kind == "converters/names", let converters = requests["converters"]?.converters, let full = tables["converters"],
               let aliases = table.entries["und"]?[0] {
                let shipped = Set(full.cutConverters(converters, aliases: aliases).entries.values.flatMap(\.keys))
                table.entries["und"]![0] = Registry.cutAliasTable(aliases) { name in
                    shipped.contains(Registry.converterNumber(String(name.split(separator: ",", maxSplits: 1)[0])))
                        || converterForByteOrder(name) != nil || Converter.algorithmic(named: name) != nil || StatefulConverterNames.isStateful(name)
                }
            }
            if let units = request.units, Registry.unitKinds.contains(kind) { table = table.cutUnits(units, conversion: requests["units/conversion"] != nil) }
            if let asked = request.locales, Registry.currencyKinds.contains(kind) {
                // The currency of a region ships for the regions of the locales that are asked for.
                table = table.cutCurrencyRegions(Set(asked.compactMap { DataSet.region(ofIdentifier: $0) }))
            }
            byKey[kind] = table
            if let asked = request.locales {
                var keep: Set<String> = ["und"]
                for locale in asked { keep.formUnion(locales.chain(locales.start(locale))) }
                kept[kind] = keep
            } else {
                kept[kind] = Set(locales.parentOf.keys)
            }
        }
        // The digits of a numbering system ship when a kept locale has the system as its default,
        // or a kept pattern names it (the months of Hawaiian in roman numerals), or the request names it.
        if let numbers = byKey["numbers"], requests["numbers"]?.locales != nil {
            var used = Set(requests["numbers"]?.numberingSystems ?? [])
            for locale in kept["numbers"]! {
                if let name = numbers.entries[locale]?[0] { used.insert(String(decoding: name, as: UTF8.self)) }
            }
            if let patterns = byKey["dates/patterns"] {
                for locale in kept["dates/patterns"]! {
                    for text in (patterns.entries[locale] ?? [:]).values {
                        guard let mark = text.firstIndex(of: 0x1F) else { continue }
                        for part in String(decoding: text[(mark + 1)...], as: UTF8.self).split(separator: ";") {
                            used.insert(String(part.split(separator: "=").last ?? ""))
                        }
                    }
                }
            }
            let codes = Set(used.filter { $0 != "latn" }.compactMap { Registry.numberingSystems[$0] })
            let latin = Registry.numberingSystems["latn"]!
            var smaller = Table(kind: "numbers")
            for (locale, own) in numbers.entries {
                // The symbols of "latn" always stay: every system falls back to them. Its digits need no data.
                let left = own.filter { $0.key >> 24 == 0 || codes.contains($0.key >> 24) || ($0.key >> 24 == latin && $0.key >> 16 & 255 != 1) }
                if !left.isEmpty { smaller.entries[locale] = left }
            }
            byKey["numbers"] = smaller
        }
        let core = kept.values.reduce(into: Set(["und"])) { $0.formUnion($1) }
        var members = LocaleList()
        for locale in core { members.add(locale, parent: locales.parent(of: locale)) }

        func firstCore(_ chain: [String]) -> String { chain.first { core.contains($0) }! }
        func dashes(_ text: String) -> Int { text.utf8.reduce(0) { $0 + ($1 == 45 ? 1 : 0) } }

        var count = 0
        let rest = locales.parentOf.keys.filter { !core.contains($0) }
            .sorted { dashes($0) != dashes($1) ? dashes($0) < dashes($1) : byBytes($0, $1) }
        for locale in rest where helpers {
            let chain = locales.chain(locale)
            let start = members.start(locale)
            let wrongStart = firstCore(locales.chain(start)) != firstCore(chain)
            var complete = false
            for (kind, table) in byKey {
                let named = chain.filter { $0 != "und" && table.entries[$0] != nil }
                if !named.isEmpty, named.allSatisfy({ kept[kind]!.contains($0) }) { complete = true }
            }
            if wrongStart || complete {
                // The parent of a helper record: its first parent that the list has.
                members.add(locale, parent: chain.dropFirst().first { members.contains($0) })
                count += 1
            }
        }

        var result = DataSet(locales: members)
        for (kind, table) in byKey {
            var smaller = Table(kind: kind)
            smaller.calendars = table.calendars
            smaller.fallbacks = table.fallbacks
            smaller.strings = table.strings
            smaller.entries = table.entries.filter { kept[kind]!.contains($0.key) }
            for locale in members.parentOf.keys {
                if locales.chain(locale).contains(where: { table.entries[$0] != nil && !kept[kind]!.contains($0) }) {
                    smaller.partial.insert(locale)
                }
            }
            result.tables[kind] = smaller
        }
        return (result, count)
    }

    /// A pack file: magic, format, the list, then the tables, each with its length.
    public func bytes() throws -> [UInt8] {
        var out = ByteWriter()
        let list = locales.bytes()
        out.append(Array("I4SP".utf8))
        out.u32(Registry.format)
        out.u32(list.count)
        out.append(list)
        out.u32(tables.count)
        for kind in kinds {
            let table = try tables[kind]!.bytes(locales)
            out.u32(table.count)
            out.append(table)
        }
        return out.bytes
    }

    public init(bytes: [UInt8]) throws {
        let data = ByteReader(bytes: bytes)
        guard bytes.count >= 16, Array(bytes[0..<4]) == Array("I4SP".utf8), data.u32(4) == Registry.format else {
            throw FormatError("not a pack of format \(Registry.format)")
        }
        let length = data.u32(8)
        locales = try LocaleList(bytes: data.slice(12, length))
        tables = [:]
        var at = 12 + length
        let count = data.u32(at)
        at += 4
        for _ in 0..<count {
            let length = data.u32(at)
            let table = try Table(bytes: data.slice(at + 4, length), locales: locales)
            tables[table.kind] = table
            at += 4 + length
        }
    }
}
