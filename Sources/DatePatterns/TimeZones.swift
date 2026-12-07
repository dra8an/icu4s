// Time zones: the kind "zones/rules". The offset of a zone from UTC at a point in time.
// The layout of a zone is in DataBuild/kind_zone_rules.py. The rules are those of ICU4C
// (its classes OlsonTimeZone and SimpleTimeZone), so the offsets are the same.

import CData
import Core

extension TimeZones: @unchecked @retroactive Sendable {}
extension TimeZoneIdentifier: @unchecked @retroactive Sendable {}

/// A time zone, for example "Europe/Berlin".
public struct TimeZoneRules: Sendable {
    /// What a zone is made of, read once: a final class, so that the struct is one reference (the project's copy rule:
    /// overnight T17 found per-type copy code for the structs that held a zone).
    final class Storage: Sendable {
        let identifier: String, rulesIdentifier: String, bytes: Bytes, at: Int, rules: TableReader, names: TableReader
        init(identifier: String, rulesIdentifier: String, bytes: Bytes, at: Int, rules: TableReader, names: TableReader) {
            (self.identifier, self.rulesIdentifier, self.bytes, self.at) = (identifier, rulesIdentifier, bytes, at)
            (self.rules, self.names) = (rules, names)
        }
    }
    let storage: Storage

    init(identifier: String, rulesIdentifier: String, bytes: Bytes, at: Int, rules: TableReader, names: TableReader) {
        storage = Storage(identifier: identifier, rulesIdentifier: rulesIdentifier, bytes: bytes, at: at, rules: rules, names: names)
    }

    /// The identifier that the caller asked for.
    public var identifier: String { storage.identifier }
    /// The identifier of the zone that has the rules, when the identifier is an alias: "Europe/Busingen" has the rules of "Europe/Zurich".
    public var rulesIdentifier: String { storage.rulesIdentifier }

    var bytes: Bytes { storage.bytes }
    /// The offset of the zone in the table.
    var at: Int { storage.at }
    /// The table of the rules (the kind zones/rules): the generic name of a zone needs the rules of another zone.
    package var rules: TableReader { storage.rules }
    /// The table of the names of zones (the kind zones/names), for the product TimeZoneNames (empty in an app that does not
    /// link it: the data tool cuts it).
    package var names: TableReader { storage.names }

    /// A zone of the table of rules by its identifier.
    package static func find(_ identifier: String, rules table: TableReader, names namesTable: TableReader) -> TimeZoneRules? {
        guard table.section != 0, let root = table.locales.locale("und".utf8) else { return nil }
        let names = StringList(bytes: table.bytes, at: table.section)
        guard var index = names.index(of: identifier) else { return nil }
        // An alias has the index of its zone as text.
        if let alias = table.reference(locale: root, key: 1 << 16 | index) {
            guard let target = Int(table.string(alias)) else { return nil }
            index = target
        }
        guard let reference = table.reference(locale: root, key: index) else { return nil }
        return TimeZoneRules(identifier: identifier, rulesIdentifier: String(decoding: names.string(index), as: UTF8.self),
                           bytes: table.bytes, at: table.value(reference).at, rules: table, names: namesTable)
    }

    private var typeCount: Int { bytes.u8(at + 1) }
    private var before: Int { bytes.u16(at + 2) }
    private var middle: Int { bytes.u16(at + 4) }
    private var after: Int { bytes.u16(at + 6) }
    private var hasFinalRule: Bool { bytes.u8(at + 8) == 1 }
    private var types: Int { at + 12 }
    private var transitions: Int { types + 8 * typeCount }
    private var transitionCount: Int { before + middle + after }
    private var typeMap: Int { transitions + 8 * before + 4 * middle + 8 * after }
    /// After the types of the transitions, at the next multiple of 4 from the start of the zone.
    private var finalRule: Int { at + (typeMap - at + transitionCount + 3) / 4 * 4 }

    private func signed32(_ offset: Int) -> Int { Int(Int32(truncatingIfNeeded: bytes.u32(offset))) }
    private func signed64(_ offset: Int) -> Int { Int(Int64(bitPattern: UInt64(bytes.u32(offset)) | UInt64(bytes.u32(offset + 4)) << 32)) }

    /// The time of a transition, in seconds from 1970.
    private func transition(_ index: Int) -> Int {
        if index < before { return signed64(transitions + 8 * index) }
        if index < before + middle { return signed32(transitions + 8 * before + 4 * (index - before)) }
        return signed64(transitions + 8 * before + 4 * middle + 8 * (index - before - middle))
    }

    private func type(_ index: Int) -> (standard: Int, daylight: Int) {
        (signed32(types + 8 * index), signed32(types + 8 * index + 4))
    }

    // Decision 115.
    /// When the app's data has only the zone's recent rules (a zone that the app takes at run time, beside those of its
    /// regions), the first instant that they cover: 1 January of a year, 00:00 UTC. nil: the data has all the
    /// zone's history. Before that instant the zone has the rules that were in force at it, which may be wrong.
    public var rulesStartSecondsSince1970: Double? {
        guard bytes.u8(at + 9) == 1 else { return nil }
        let y = bytes.u16(at + 10) - 1
        return Double((365 * y + y / 4 - y / 100 + y / 400 - 719_162) * 86_400)
    }

    /// Whether the data has the zone's rules at a point in time (see `rulesStartSecondsSince1970`).
    public func hasRules(atSecondsSince1970 seconds: Double) -> Bool {
        rulesStartSecondsSince1970.map { seconds >= $0 } ?? true
    }

    /// The offset from UTC at a point in time, in seconds: the standard offset of the zone, and the daylight saving.
    public func offset(atSecondsSince1970 seconds: Double) -> (standard: Int, daylight: Int) {
        let time = Int(seconds.rounded(.down))
        if hasFinalRule {
            let year = signed32(finalRule + 4)
            if time >= GregorianCalendar.daysFromCivil(year, 1, 1) * 86_400 { return finalOffset(time) }
        }
        // The last transition at or before the time. Before the first one: the first type.
        var low = 0, high = transitionCount - 1, found = -1
        while low <= high {
            let index = (low + high) / 2
            if transition(index) <= time { found = index; low = index + 1 } else { high = index - 1 }
        }
        return type(found < 0 ? 0 : bytes.u8(typeMap + found))
    }

    /// The offset from UTC at a time of the clock of the zone, in seconds from 1970 as if the clock showed UTC.
    /// As ICU4C does it (getOffset with a local time): a time that the clock never shows is taken with the
    /// offset before the change, a time that the clock shows twice with the offset after the change.
    package func offset(atLocalSeconds wall: Int) -> (standard: Int, daylight: Int) {
        if hasFinalRule {
            let year = signed32(finalRule + 4)
            if wall >= GregorianCalendar.daysFromCivil(year, 1, 1) * 86_400 {
                let raw = signed32(finalRule)
                let first = finalOffset(wall - raw)
                return first.daylight == 0 ? first : finalOffset(wall - raw - first.daylight)
            }
        }
        var index = transitionCount - 1
        while index >= 0 {
            var time = transition(index)
            if wall >= time - 86_400 {
                let after = type(bytes.u8(typeMap + index))
                time += after.standard + after.daylight
            }
            if wall >= time { break }
            index -= 1
        }
        return type(index < 0 ? 0 : bytes.u8(typeMap + index))
    }

    /// The last change of the offset at or before a time, not more than `days` days before it:
    /// the time of the change, and the daylight saving before it. nil when the offset did not change.
    /// The search is by days: 2 changes in one day count as one.
    package func previousChange(atOrBefore time: Int, days: Int) -> (time: Int, daylightBefore: Int)? {
        // No change possible in the days searched: no search (S2, 2026-11-25: a zone without daylight saving looked up
        // its offset on each of the days).
        guard mayChange(after: time - days * 86_400, upTo: time) else { return nil }
        var later = time, laterOffset = offset(atSecondsSince1970: Double(time))
        let step = dayStep(from: time - days * 86_400)
        var left = days
        while left > 0 {
            let earlier = later - min(step, left) * 86_400
            let earlierOffset = offset(atSecondsSince1970: Double(earlier))
            if earlierOffset != laterOffset {
                let change = firstSecond(after: earlier, upTo: later, with: laterOffset)
                return (change, offset(atSecondsSince1970: Double(change - 1)).daylight)
            }
            (later, laterOffset, left) = (earlier, earlierOffset, left - step)
        }
        return nil
    }

    /// The first change of the offset after a time, not more than `days` days after it:
    /// the time of the change, and the daylight saving after it.
    package func nextChange(after time: Int, days: Int) -> (time: Int, daylightAfter: Int)? {
        guard mayChange(after: time, upTo: time + days * 86_400) else { return nil }
        var earlier = time, earlierOffset = offset(atSecondsSince1970: Double(time))
        let step = dayStep(from: time)
        var left = days
        while left > 0 {
            let later = earlier + min(step, left) * 86_400
            let laterOffset = offset(atSecondsSince1970: Double(later))
            if earlierOffset != laterOffset {
                let change = firstSecond(after: earlier, upTo: later, with: laterOffset)
                return (change, offset(atSecondsSince1970: Double(change)).daylight)
            }
            (earlier, earlierOffset, left) = (later, laterOffset, left - step)
        }
        return nil
    }

    /// The days of one step of the searches above: 7 when all of the search is under the final rules, whose changes are
    /// months apart (one change in a week at most, so the first second of the week's change is found as of a day's),
    /// else 1 (the table's transitions can be days apart). T1 of OVERNIGHT.md, decision 190: generic names faster.
    private func dayStep(from start: Int) -> Int {
        hasFinalRule && start >= GregorianCalendar.daysFromCivil(signed32(finalRule + 4), 1, 1) * 86_400 ? 7 : 1
    }

    /// Whether the offset can change after `from` up to `to`: a transition of the table in that time, or the final
    /// rules there (a zone has final rules only with daylight saving, which changes twice a year). False means the
    /// offset is the same all through it.
    private func mayChange(after from: Int, upTo to: Int) -> Bool {
        if hasFinalRule, to >= GregorianCalendar.daysFromCivil(signed32(finalRule + 4), 1, 1) * 86_400 { return true }
        // The first transition after `from`.
        var low = 0, high = transitionCount - 1, first = transitionCount
        while low <= high {
            let index = (low + high) / 2
            if transition(index) > from { first = index; high = index - 1 } else { low = index + 1 }
        }
        return first < transitionCount && transition(first) <= to
    }

    /// The first second after `low` with the offset that `high` has.
    private func firstSecond(after low: Int, upTo high: Int, with wanted: (standard: Int, daylight: Int)) -> Int {
        var low = low, high = high
        while high - low > 1 {
            let middle = (low + high) / 2
            if offset(atSecondsSince1970: Double(middle)) == wanted { high = middle } else { low = middle }
        }
        return high
    }

    /// The whole offset from UTC at a point in time, in seconds.
    public func totalOffset(atSecondsSince1970 seconds: Double) -> Int {
        let offset = offset(atSecondsSince1970: seconds)
        return offset.standard + offset.daylight
    }

    /// One end of the final rule: a day of a month by a rule, and a time of day.
    private struct RuleEnd {
        var month: Int, day: Int, weekday: Int, time: Int, timeMode: Int
        /// 0 an exact day; 1 the n-th weekday of the month (from the end when the day is below 0);
        /// 2 the first weekday on or after the day; 3 the last weekday on or before the day.
        var mode: Int

        init(month: Int, day: Int, weekday: Int, time: Int, timeMode: Int) {
            self.month = month; self.time = time; self.timeMode = timeMode
            if weekday == 0 {
                (self.mode, self.day, self.weekday) = (0, day, 0)
            } else if weekday > 0 {
                (self.mode, self.day, self.weekday) = (1, day, weekday)
            } else if day > 0 {
                (self.mode, self.day, self.weekday) = (2, day, -weekday)
            } else {
                (self.mode, self.day, self.weekday) = (3, -day, -weekday)
            }
        }

        /// Compares a time with the rule: below 0 before it, 0 at it, above 0 after it. The month is from 0,
        /// the day of the week from 1 (Sunday), the time in seconds of the day; `delta` is added to the time first.
        func compare(month: Int, monthLength: Int, previousMonthLength: Int, day: Int, weekday: Int, seconds: Int, delta: Int) -> Int {
            var month = month, day = day, weekday = weekday, seconds = seconds + delta
            while seconds >= 86_400 {
                seconds -= 86_400
                day += 1
                weekday = 1 + weekday % 7
                if day > monthLength { day = 1; month += 1 }
            }
            while seconds < 0 {
                seconds += 86_400
                day -= 1
                weekday = 1 + (weekday + 5) % 7
                if day < 1 { day = previousMonthLength; month -= 1 }
            }
            if month != self.month { return month < self.month ? -1 : 1 }
            let ruleDay = min(self.day, monthLength)
            let dayOfRule: Int
            switch mode {
            case 0: dayOfRule = ruleDay
            case 1:
                if ruleDay > 0 {
                    dayOfRule = 1 + (ruleDay - 1) * 7 + (7 + self.weekday - (weekday - day + 1)) % 7
                } else {
                    dayOfRule = monthLength + (ruleDay + 1) * 7 - (7 + (weekday + monthLength - day) - self.weekday) % 7
                }
            case 2: dayOfRule = ruleDay + (49 + self.weekday - ruleDay - weekday + day) % 7
            default: dayOfRule = ruleDay - (49 - self.weekday + ruleDay + weekday - day) % 7
            }
            if day != dayOfRule { return day < dayOfRule ? -1 : 1 }
            return seconds < time ? -1 : seconds > time ? 1 : 0
        }
    }

    /// The offset by the final rule of the zone: a rule for daylight saving that repeats each year.
    private func finalOffset(_ time: Int) -> (standard: Int, daylight: Int) {
        let rule = finalRule
        let raw = signed32(rule)
        func number(_ index: Int) -> Int { signed32(rule + 8 + 4 * index) }
        let start = RuleEnd(month: number(0), day: number(1), weekday: number(2), time: number(3), timeMode: number(4))
        let end = RuleEnd(month: number(5), day: number(6), weekday: number(7), time: number(8), timeMode: number(9))
        let saving = number(10)
        // The fields of the time in the standard time of the zone, in the Gregorian calendar.
        let local = time + raw
        let days = GregorianCalendar.floorDivide(local, 86_400)
        let (year, month, day) = GregorianCalendar.gregorianDate(days.quotient)
        let weekday = GregorianCalendar.floorDivide(days.quotient + 4, 7).remainder + 1
        func length(_ month: Int) -> Int {   // the month is from 1; 0 is the December before
            let month = month == 0 ? 12 : month
            return month == 2 ? (GregorianCalendar.isLeap(year, julian: false) ? 29 : 28) : [4, 6, 9, 11].contains(month) ? 30 : 31
        }
        func compare(_ end: RuleEnd, _ delta: Int) -> Int {
            end.compare(month: month - 1, monthLength: length(month), previousMonthLength: length(month - 1), day: day, weekday: weekday,
                        seconds: days.remainder, delta: delta)
        }
        // Time modes: 0 the wall clock, 1 the standard time, 2 UTC.
        let southern = start.month > end.month
        let afterStart = compare(start, start.timeMode == 2 ? -raw : 0) >= 0
        var beforeEnd = false
        if southern != afterStart {
            beforeEnd = compare(end, end.timeMode == 0 ? saving : end.timeMode == 2 ? -raw : 0) < 0
        }
        let daylight = (!southern && afterStart && beforeEnd) || (southern && (afterStart || beforeEnd))
        return (raw, daylight ? saving : 0)
    }
}

extension TimeZones {
    // The 2 public functions both call `resolve`, which is internal, so the object files of an app show
    // which of them the app uses: a zone that is known only at run time needs a list of the zones to ship.

    /// A time zone that the code names, for example `.europe_berlin`.
    @usableFromInline
    package func zone(_ identifier: TimeZoneIdentifier) -> TimeZoneRules {
        let name = String(cString: identifier.identifier)
        guard let zone = resolve(name) else {
            // The app linked the anchor of the zone, so its data target says that it has the zone.
            preconditionFailure("the data tables of the time zones do not have the zone \(name)")
        }
        return zone
    }

    /// A time zone by its identifier, known only at run time. nil when the data does not have the zone.
    @usableFromInline
    package func zone(identifier: String) -> TimeZoneRules? {
        resolve(identifier)
    }

    func resolve(_ identifier: String) -> TimeZoneRules? {
        let table = TableReader(table: self.rules, locales: self.locales, kind: 5, name: "zones/rules")
        guard let zone = TimeZoneRules.find(identifier, rules: table,
                                          names: TableReader(table: self.names, locales: self.locales, kind: 6, name: "zones/names")) else { return nil }
        if Recorder.isOn { Recorder.write("key\tzones/rules\tzone\t\(identifier)") }
        return zone
    }

    /// The identifiers of the zones that the data has, aliases too.
    public var identifiers: [String] {
        let table = TableReader(table: self.rules, locales: self.locales, kind: 5, name: "zones/rules")
        guard table.section != 0 else { return [] }
        let names = StringList(bytes: table.bytes, at: table.section)
        return (0..<names.count).map { String(decoding: names.string($0), as: UTF8.self) }
    }
}

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension TimeZoneRules {
    /// A time zone that the code names, for example `.europe_berlin`.
    @_alwaysEmitIntoClient
    public init(_ identifier: TimeZoneIdentifier) {
        self = TimeZones.table.zone(identifier)
    }

    /// A time zone by its identifier, known only at run time. nil when the data does not have the zone.
    @_alwaysEmitIntoClient
    public init?(identifier: String) {
        guard let made = TimeZones.table.zone(identifier: identifier) else { return nil }
        self = made
    }
}
