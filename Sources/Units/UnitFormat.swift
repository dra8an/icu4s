// Numbers with a unit of measure: "5 meters", "5 m", "5m".
// The patterns of a unit are data of the kind units (DataBuild/kind_units.py); the number is written by Numbers.
// The rules are those of ICU4C (i18n/number_longnames.cpp).

import CData
import CompactNumbers
import Core
import Numbers
import NumberSkeletons
import NumberingSystems

/// The unit data of a locale.
package struct UnitData {
    let table: TableReader
    let start: Int?

    static let name = 6, per = 7, gender = 8, identifier = 9, sameAs = 10, simple = 11, oldName = 12

    package init(table: TableReader, locale: String) {
        self.table = table
        start = LocaleStart(table: table, kind: "units", identifier: locale).start
    }

    /// The root's data (what unit identifiers are read with): found directly, as `init(table:locale: "und")` finds it
    /// (S2, 2026-11-28: the locale's canonical form and its lookup were a fifth of the time of an identifier). When the
    /// data tool records what an app uses, through `LocaleStart`, which writes it.
    package init(rootOf table: TableReader) {
        self.table = table
        start = Recorder.isOn ? LocaleStart(table: table, kind: "units", identifier: "und").start : table.locales.locale("und".utf8)
    }

    /// The number of a unit in a key, from its letters ("meter"): as unit_number() of the data build.
    static func number(_ name: String) -> Int { fold(TableReader.fnv1a(name)) }

    /// `number` of the UTF-8 of a name (a small String: CLDR's unit names have at most 15 bytes, which need no memory).
    static func number(bytes: ArraySlice<UInt8>) -> Int { number(String(decoding: bytes, as: UTF8.self)) }

    private static func fold(_ value: UInt32) -> Int { 64 + Int((value ^ (value >> 16)) & 0xFFFF) % 65472 }

    /// The numbers of a simple unit's value, "<quantity> <index> <name>", when its name is `name` (read as bytes: S2,
    /// 2026-11-28, a split of the value into Substrings was a quarter of the time of an identifier).
    static func simpleFields(_ value: String, name: ArraySlice<UInt8>) -> (quantity: Int, index: Int)? {
        var rest = value.utf8[...]
        func number() -> Int? {
            var n = 0, digits = 0
            while let b = rest.first, b != 0x20 {
                guard b >= 0x30, b <= 0x39, digits < 9 else { return nil }
                (n, digits) = (n * 10 + Int(b - 0x30), digits + 1)
                rest = rest.dropFirst()
            }
            guard digits > 0, rest.first == 0x20 else { return nil }
            rest = rest.dropFirst()
            return n
        }
        guard let quantity = number(), let index = number(), rest.elementsEqual(name) else { return nil }
        return (quantity, index)
    }

    /// The replacement in an old name's value, "<old name> <replacement>", when the old name is `name`.
    static func oldNameReplacement(_ value: String, name: ArraySlice<UInt8>) -> String? {
        let utf8 = value.utf8
        guard let space = utf8.firstIndex(of: 0x20), utf8[..<space].elementsEqual(name) else { return nil }
        let rest = utf8[utf8.index(after: space)...]
        guard !rest.isEmpty, !rest.contains(0x20) else { return nil }
        return String(Substring(rest))
    }

    static func key(_ unit: Int, _ width: Int, _ form: Int, case aCase: Int = 0, gender: Int = 0) -> Int {
        unit << 16 | width << 14 | aCase << 9 | gender << 6 | form
    }

    func text(_ key: Int) -> String? {
        table.find(from: start, key: key).map { table.string($0.reference) }
    }

    /// The number of a unit that the data has: "meter", or with its category: "length-meter". nil for another text.
    func unit(_ identifier: String) -> Int? {
        var name = Substring(identifier)
        while true {
            let number = UnitData.number(String(name))
            // The data has the full name of each unit: is it this one?
            if let full = text(UnitData.key(number, 1, UnitData.identifier)) {
                // The text without a category is the unit; the text with a category is the full name.
                let found = name.count == identifier.count ? full.split(separator: "-", maxSplits: 1).last.map { $0 == name } == true : full == identifier
                if found { return number }
            }
            // With a category: once more without it.
            guard name.count == identifier.count, let dash = name.firstIndex(of: "-") else { return nil }
            name = name[name.index(after: dash)...]
        }
    }

    /// A unit without its category: "meter" for "length-meter". A text that is no unit of the data stays as it is.
    func name(_ identifier: String) -> String {
        guard let number = known(identifier).number, let full = text(UnitData.key(number, 1, UnitData.identifier)) else { return identifier }
        return full.split(separator: "-", maxSplits: 1).last.map(String.init) ?? identifier
    }

    /// One text of a unit: a pattern for a plural form, its name, its "per" pattern. As ICU4C reads it: in the width,
    /// then in the short width, then of the unit that root says it is the same as.
    func form(_ unit: Int, width: Int, _ form: Int) -> String? {
        if let found = text(UnitData.key(unit, width, form)) { return found }
        if width != 1, let found = text(UnitData.key(unit, 1, form)) { return found }
        if let same = text(UnitData.key(unit, 1, UnitData.sameAs)), let other = self.unit(same) {
            return text(UnitData.key(other, 1, form))
        }
        return nil
    }

    /// The unit of CLDR for an identifier: by its name ("meter", "length-meter"), or by the one form of the
    /// identifier ("metric-ton" and "mass-metric-ton" are "tonne"). `compound`: the unit as it was read, when the
    /// identifier is a unit but no unit of CLDR.
    func known(_ identifier: String) -> (number: Int?, compound: MeasureUnitImpl?) {
        // ICU4C writes a unit for the age of a person ("year-person") with the patterns of the plain unit.
        func plain(_ name: String) -> Int? { unit(name.hasSuffix("-person") ? String(name.dropLast(7)) : name) }
        if let number = plain(identifier) { return (number, nil) }
        if let parsed = MeasureUnitImpl(identifier, data: self) {
            guard !parsed.isMixed, let normal = parsed.serialized() else { return (nil, nil) }
            if let number = plain(normal) { return (number, nil) }
            return (nil, parsed)
        }
        // With a category: the rest is an identifier of a unit of this category.
        if let dash = identifier.firstIndex(of: "-"), let normal = MeasureUnitImpl(String(identifier[identifier.index(after: dash)...]), data: self)?.serialized(),
           let number = plain(normal), text(UnitData.key(number, 1, UnitData.identifier)) == identifier[..<dash] + "-" + normal {
            return (number, nil)
        }
        return (nil, nil)
    }

    /// The patterns of a unit for the 6 plural forms: of a unit of CLDR, or made for a compound unit.
    /// nil for a unit that the data does not have.
    func patterns(of identifier: String, width: Int, locale: String) -> [String?]? {
        let (number, compound) = known(identifier)
        if let number {
            let patterns = (0..<6).map { form(number, width: width, $0) }
            return patterns[5] == nil ? nil : patterns
        }
        return compound.flatMap { patterns(ofCompound: $0, width: width, locale: locale) }
    }
}

extension NumberOptions.CurrencyWidth {
    /// The width of the unit patterns: 0 long, 1 short, 2 narrow. As ICU4C: every width but short and narrow is long.
    var unitWidth: Int { self == .narrow ? 2 : self == .short ? 1 : 0 }
}

/// A formatter of numbers with a unit: the number formatter, with the patterns of the unit.
func unitFormatter(_ unit: String?, _ given: NumberOptions, _ locale: String, numbers: UnsafePointer<UInt8>, units: UnsafePointer<UInt8>,
                   plurals: UnsafePointer<UInt8>, compact: UnsafePointer<UInt8>?, locales: UnsafePointer<UInt8>) -> NumberOptionsFormatter {
    var options = given
    if let unit { options.unit = .measure(unit) }
    // The units "percent" and "permille" are the percentage and the per mille of the number formatter (as in ICU4C):
    // with the sign of the locale in the short and the narrow width, with the patterns of the unit else.
    if options.perUnit == nil, case .measure(let name) = options.unit, ["percent", "permille", "concentr-percent", "concentr-permille"].contains(name) {
        options.unit = name.hasSuffix("percent") ? .percent : .permille
    }
    var formatter = NumberOptionsFormatter(numbers: NumbersTable(table: TableReader(table: numbers, locales: locales, kind: 3, name: "numbers")),
                                       locale: locale, options: options,
                                       compact: compact.map { compactPatterns(TableReader(table: $0, locales: locales, kind: 8, name: "numbers/compact"), locale: locale) },
                                       plurals: TableReader(table: plurals, locales: locales, kind: 7, name: "plurals"))
    guard options.isUnitOfMeasure else { return formatter }
    var name: String
    switch options.unit {
    case .measure(let given): name = given
    case .percent: name = "percent"
    case .permille: name = "permille"
    case .none, .currency: return formatter
    }
    let data = UnitData(table: TableReader(table: units, locales: locales, kind: 10, name: "units"), locale: locale)
    // A unit divided by a unit: "meter" and "second" are "meter-per-second" (without the categories).
    if let per = options.perUnit {
        let upper = data.name(name), lower = data.name(per)
        name = upper + "-per-" + lower
        if let a = MeasureUnitImpl(upper, data: data), let b = MeasureUnitImpl(lower, data: data), let both = a.divided(by: b)?.serialized() { name = both }
    }
    formatter.missing.removeAll { $0 == "units" }
    if let patterns = data.patterns(of: name, width: options.currencyWidth.unitWidth, locale: locale) {
        // Each form without a pattern takes the pattern of "other", here once (S2, 2026-11-24: for every number).
        formatter.unitPatterns = (0..<6).map { patterns[$0] ?? patterns[5] }
    } else {
        formatter.missing.append("the unit \(name)")
    }
    return formatter
}

extension UnitFormat {
    // A unit is a value that the code names (`.meter`): the tool sees it and ships the patterns of this unit.
    // The functions with `unitIdentifier:` take the unit at run time ("meter", "kilometer-per-hour", or with its
    // category: "length-meter"); then the configuration of the app lists the units to ship.
    // The width of the unit is the setting `currencyWidth`: `.short` "5 m" (the default), `.narrow` "5m", `.fullName` "5 meters".

    /// A formatter of numbers with a unit that the code names, in a locale that the code names.
    @usableFromInline
    package func formatter(unit: UnitIdentifier, _ options: NumberOptions = NumberOptions(), in locale: LocaleIdentifier) -> NumberOptionsFormatter {
        resolve(String(cString: unit.identifier), options, String(cString: locale.identifier))
    }

    /// A formatter of numbers with a unit that the code names, in a locale that is known only at run time.
    @usableFromInline
    package func formatter(unit: UnitIdentifier, _ options: NumberOptions = NumberOptions(), inLocaleIdentifier identifier: String) -> NumberOptionsFormatter {
        resolve(String(cString: unit.identifier), options, identifier)
    }

    /// A formatter of numbers with a unit that is known only at run time. `unitIdentifier`: nil when the settings already have a unit.
    @usableFromInline
    package func formatter(unitIdentifier: String?, _ options: NumberOptions = NumberOptions(), in locale: LocaleIdentifier) -> NumberOptionsFormatter {
        resolve(unitIdentifier, options, String(cString: locale.identifier))
    }

    /// A formatter of numbers with a unit and a locale that are known only at run time.
    @usableFromInline
    package func formatter(unitIdentifier: String?, _ options: NumberOptions = NumberOptions(), inLocaleIdentifier identifier: String) -> NumberOptionsFormatter {
        resolve(unitIdentifier, options, identifier)
    }

    /// Several measures in one text, as MeasureFormat::formatMeasures of ICU4C: "4 hours, 23 minutes, 16 seconds".
    /// Each measure but the last is a whole number, rounded down; the last has the settings `options`. The width is
    /// `options.currencyWidth`, also for the list patterns of units that join them. nil when the data has a unit
    /// or the list patterns not.
    public func format(measures: [(value: Double, unitIdentifier: String)], _ options: NumberOptions = NumberOptions(),
                       inLocaleIdentifier identifier: String) -> String? {
        var texts: [String] = []
        // ICU4C's MeasureFormat formats with a DecimalFormat, which groups as the locale's pattern does, with a
        // minimum of 1 ("1.234,5" in es, whose locale data asks for 2; no groups in en-US-posix).
        var base = options
        base.groupingAsDecimalFormat = true
        for (index, measure) in measures.enumerated() {
            var settings = base
            if index < measures.count - 1 {
                // ICU4C's integer format: no fraction digits, rounded toward zero.
                settings = NumberOptions()
                settings.currencyWidth = options.currencyWidth
                settings.grouping = base.grouping
                settings.groupingAsDecimalFormat = true
                settings.precision = .fraction(min: 0, max: 0)
                settings.roundingMode = .down
            }
            let formatter = resolve(measure.unitIdentifier, settings, identifier)
            guard formatter.missing.isEmpty else { return nil }
            texts.append(formatter.format(measure.value))
        }
        if texts.count <= 1 { return texts.first ?? "" }
        let data = UnitData(table: TableReader(table: self.units, locales: self.locales, kind: 10, name: "units"), locale: identifier)
        guard let list = (0..<4).map({ data.listPattern(width: options.currencyWidth.unitWidth, part: $0) }) as? [String] else { return nil }
        return MixedUnitPatterns.joined(texts, list: list)
    }

    /// Several measures with MeasureFormat's numeric width (UMEASFMT_WIDTH_NUMERIC of ICU4C): hours, minutes and seconds
    /// (in this order, none negative, at least 2 of them) with the locale's pattern of a duration ("3:05:47", "4:20");
    /// any other measures as `format(measures:)` in the narrow width. The hours and the minutes before the last of them
    /// are whole numbers, rounded toward zero; `options` give the format of the numbers. nil when the data has a unit,
    /// the list patterns or the pattern of the duration not.
    public func formatNumeric(measures: [(value: Double, unitIdentifier: String)], _ options: NumberOptions = NumberOptions(),
                              inLocaleIdentifier identifier: String) -> String? {
        var narrow = options
        narrow.currencyWidth = .narrow
        // toHMS of ICU4C: the place of each measure, in the order hour, minute, second.
        var values = [0.0, 0.0, 0.0], bits = 0
        for measure in measures {
            let unit = measure.unitIdentifier.hasPrefix("duration-") ? String(measure.unitIdentifier.dropFirst(9)) : measure.unitIdentifier
            guard let place = ["hour", "minute", "second"].firstIndex(of: unit), bits < 1 << place, measure.value >= 0 else { bits = 0; break }
            values[place] = measure.value
            bits |= 1 << place
        }
        guard measures.count > 1, [3, 5, 6, 7].contains(bits) else { return format(measures: measures, narrow, inLocaleIdentifier: identifier) }
        // The pattern: hours and minutes, minutes and seconds, or all 3 (also for hours and seconds, with 0 minutes).
        let form = bits == 3 ? 0 : bits == 6 ? 1 : 2
        let data = UnitData(table: TableReader(table: self.units, locales: self.locales, kind: 10, name: "units"), locale: identifier)
        guard let stored = data.text(UnitData.key(40, 0, form)) else { return nil }
        let pattern = Array(stored.replacing("h", with: "H").utf16)
        if bits != 6 { values[0] = values[0].rounded(.towardZero) }
        if bits & 4 != 0, bits != 6 { values[1] = values[1].rounded(.towardZero) }
        if bits == 6 { values[1] = values[1].rounded(.towardZero) }
        var base = options
        base.groupingAsDecimalFormat = true
        var padded = base
        padded.minIntegerDigits = 2
        padded.maxIntegerDigits = nil
        let plain = resolve(nil, base, identifier), twoDigits = resolve(nil, padded, identifier)
        var out: [UInt16] = [], quoted = false, i = 0
        while i < pattern.count {
            let unit = pattern[i]
            let place = [UInt16(UInt8(ascii: "H")): 0, UInt16(UInt8(ascii: "m")): 1, UInt16(UInt8(ascii: "s")): 2][unit]
            if let place, !quoted {
                if i + 1 < pattern.count && pattern[i + 1] == unit {
                    out += twoDigits.format(values[place]).utf16
                    i += 1
                } else {
                    out += plain.format(values[place]).utf16
                }
            } else if unit == UInt16(UInt8(ascii: "'")) {
                if i + 1 < pattern.count && pattern[i + 1] == unit {
                    out.append(unit)
                    i += 1
                } else {
                    quoted.toggle()
                }
            } else {
                out.append(unit)
            }
            i += 1
        }
        return String(decoding: out, as: UTF16.self)
    }

    /// The name of a unit: "meters", "m". nil for a unit that the data does not have.
    public func displayName(ofUnitIdentifier unit: String, width: NumberOptions.CurrencyWidth = .short, inLocaleIdentifier identifier: String) -> String? {
        let data = UnitData(table: TableReader(table: self.units, locales: self.locales, kind: 10, name: "units"), locale: identifier)
        // A unit of CLDR, also by an old name ("metric-ton"). A compound unit has no name.
        return data.known(unit).number.flatMap { data.form($0, width: width.unitWidth, UnitData.name) }
    }

    func resolve(_ unit: String?, _ options: NumberOptions, _ locale: String) -> NumberOptionsFormatter {
        unitFormatter(unit, options, locale, numbers: self.numbers, units: self.units, plurals: self.plurals, compact: nil, locales: self.locales)
    }
}

extension CompactUnitFormat {
    /// A formatter of numbers in compact notation with a unit that the code names ("5K meters").
    @usableFromInline
    package func formatter(unit: UnitIdentifier, _ options: NumberOptions = NumberOptions(), in locale: LocaleIdentifier) -> NumberOptionsFormatter {
        resolve(String(cString: unit.identifier), options, String(cString: locale.identifier))
    }

    /// A formatter of numbers in compact notation with a unit that is known only at run time. `unitIdentifier`: nil
    /// when the settings already have a unit.
    @usableFromInline
    package func formatter(unitIdentifier: String?, _ options: NumberOptions = NumberOptions(), inLocaleIdentifier identifier: String) -> NumberOptionsFormatter {
        resolve(unitIdentifier, options, identifier)
    }

    func resolve(_ unit: String?, _ given: NumberOptions, _ locale: String) -> NumberOptionsFormatter {
        var options = given
        if case .compact = options.notation {} else { options.notation = .compact(long: false) }
        return unitFormatter(unit, options, locale, numbers: self.numbers, units: self.units, plurals: self.plurals, compact: self.compact, locales: self.locales)
    }
}

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension NumberOptionsFormatter {
    /// A formatter of numbers with a unit that the code names, in a locale that the code names.
    @_alwaysEmitIntoClient
    public init(unit: UnitIdentifier, _ options: NumberOptions = NumberOptions(), locale: LocaleIdentifier) {
        self = UnitFormat.tables.formatter(unit: unit, options, in: locale)
    }

    /// A formatter of numbers with a unit that the code names, in a locale that is known only at run time.
    @_alwaysEmitIntoClient
    public init(unit: UnitIdentifier, _ options: NumberOptions = NumberOptions(), locale: String) {
        self = UnitFormat.tables.formatter(unit: unit, options, inLocaleIdentifier: locale)
    }

    /// A formatter of numbers with a unit that is known only at run time. `unitIdentifier`: nil when the settings already have a unit.
    @_alwaysEmitIntoClient
    public init(unitIdentifier: String?, _ options: NumberOptions = NumberOptions(), locale: LocaleIdentifier) {
        self = UnitFormat.tables.formatter(unitIdentifier: unitIdentifier, options, in: locale)
    }

    /// A formatter of numbers with a unit and a locale that are known only at run time.
    @_alwaysEmitIntoClient
    public init(unitIdentifier: String?, _ options: NumberOptions = NumberOptions(), locale: String) {
        self = UnitFormat.tables.formatter(unitIdentifier: unitIdentifier, options, inLocaleIdentifier: locale)
    }
}

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension NumberOptionsFormatter {
    /// A formatter of numbers in compact notation with a unit that the code names ("5K meters").
    @_alwaysEmitIntoClient
    public init(unit: UnitIdentifier, compact options: NumberOptions, locale: LocaleIdentifier) {
        self = CompactUnitFormat.tables.formatter(unit: unit, options, in: locale)
    }

    /// A formatter of numbers in compact notation with a unit that is known only at run time. `unitIdentifier`: nil
    /// when the settings already have a unit.
    @_alwaysEmitIntoClient
    public init(unitIdentifier: String?, compact options: NumberOptions, locale: String) {
        self = CompactUnitFormat.tables.formatter(unitIdentifier: unitIdentifier, options, inLocaleIdentifier: locale)
    }
}
