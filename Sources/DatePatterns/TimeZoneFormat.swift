// How a date pattern writes a time zone. The offsets in digits (Z, X, x) are here; the names of zones (z, v, O, V, the
// long GMT of Z) are the product TimeZoneNames (overnight T17), reached through a hook of the app's data; without it, a
// zone is written as its offset in root's words ("GMT+01:00"). The rules are those of the class TimeZoneFormat of ICU4C.

import CData
import Core
import NumberingSystems

/// The offsets of ISO 8601, which need no data.
package enum ZoneOffsets {
    /// An offset from UTC in the form of ISO 8601: "+0100", "+01:00", "Z". The digits are those of ASCII.
    /// `short`: a whole hour has no minutes. `seconds`: an offset with seconds shows them.
    package static func iso8601(_ offset: Int, extended: Bool, zulu: Bool, short: Bool, seconds withSeconds: Bool) -> String {
        let value = abs(offset)
        // ICU4C writes no offset of 24 hours or more; the field is empty.
        guard value < 86_400 else { return "" }
        if zulu && (value == 0 || (!withSeconds && value < 60)) { return "Z" }
        let fields = [value / 3600, value / 60 % 60, value % 60]
        var last = withSeconds ? 2 : 1
        while last > (short ? 0 : 1) && fields[last] == 0 { last -= 1 }
        let negative = offset < 0 && fields[...last].contains { $0 != 0 }
        var out = negative ? "-" : "+"
        for index in 0...last {
            if index > 0 && extended { out += ":" }
            out += Digits.latin.text(fields[index], minimum: 2)
        }
        return out
    }
}

/// The names of zones: the product TimeZoneNames implements it (overnight T17), DatePatterns calls it through the hook of
/// the app's data (an object of Swift, unretained, as UnicodeSets' property evaluator).
package protocol ZoneNameWriter: AnyObject, Sendable {
    /// The text of a zone field of a pattern, for a date in a zone.
    func text(_ letter: UInt8, _ count: Int, _ context: ZoneContext, zone: TimeZoneRules, locale: String, digits: Digits) -> String
}

/// The writer of zone names of the app's data, read once: nil when the app does not link TimeZoneNames.
package let zoneNameWriter: (any ZoneNameWriter)? = icu4s_zone_names_hook().map {
    Unmanaged<AnyObject>.fromOpaque($0).takeUnretainedValue() as? any ZoneNameWriter
} ?? nil


/// What a formatter knows of the time of a date: the point in time and its offset. Plain numbers (the project's copy rule:
/// with the zone in it, it had copy code of its own, overnight T17); the zone, when the caller gave one, is a parameter.
package struct ZoneContext: Sendable {
    package let seconds: Double
    /// The whole offset from UTC, and the part of it that is daylight saving, in seconds.
    package let offset: Int
    package let daylight: Int

    package init(seconds: Double, offset: Int, daylight: Int) {
        (self.seconds, self.offset, self.daylight) = (seconds, offset, daylight)
    }
}

extension DatePatternFormatter {
    /// The text of a time zone field: the offsets in digits here, the names through the product TimeZoneNames (a form
    /// of a name without it: the offset in root's words, as ICU4C writes a zone that has no name).
    func zoneText(_ letter: UInt8, _ count: Int, _ context: ZoneContext, _ zone: TimeZoneRules?) -> String {
        switch letter {
        case UInt8(ascii: "X"), UInt8(ascii: "x"):
            let zulu = letter == UInt8(ascii: "X")
            switch count {
            case 1: return ZoneOffsets.iso8601(context.offset, extended: false, zulu: zulu, short: true, seconds: false)
            case 2: return ZoneOffsets.iso8601(context.offset, extended: false, zulu: zulu, short: false, seconds: false)
            case 3: return ZoneOffsets.iso8601(context.offset, extended: true, zulu: zulu, short: false, seconds: false)
            case 4: return ZoneOffsets.iso8601(context.offset, extended: false, zulu: zulu, short: false, seconds: true)
            case 5: return ZoneOffsets.iso8601(context.offset, extended: true, zulu: zulu, short: false, seconds: true)
            default: return ""   // 6 letters or more: nothing, as in ICU4C
            }
        case UInt8(ascii: "Z") where count < 4:
            return ZoneOffsets.iso8601(context.offset, extended: false, zulu: false, short: false, seconds: true)
        case UInt8(ascii: "Z") where count == 5:
            return ZoneOffsets.iso8601(context.offset, extended: true, zulu: true, short: false, seconds: true)
        default:
            break
        }
        if let zone, let writer = zoneNameWriter {
            return writer.text(letter, count, context, zone: zone, locale: requestedLocale, digits: digits)
        }
        // No names (no zone, or the app does not link TimeZoneNames): the offset in root's words.
        func gmt(short: Bool) -> String {
            // No offset of 24 hours or more, as in ICU4C.
            let value = abs(context.offset)
            guard value < 86_400 else { return "" }
            var text = (context.offset < 0 ? "-" : "+") + digits.text(value / 3600, minimum: short ? 1 : 2)
            if !short || value % 3600 != 0 { text += ":" + digits.text(value / 60 % 60, minimum: 2) }
            if value % 60 != 0 { text += ":" + digits.text(value % 60, minimum: 2) }
            return "GMT" + text
        }
        switch letter {   // on the byte (S2, 2026-11-24: a Character compares grapheme clusters)
        case UInt8(ascii: "z"): return gmt(short: count < 4)
        case UInt8(ascii: "v"), UInt8(ascii: "O"): return count == 1 || count == 4 ? gmt(short: count == 1) : ""
        case UInt8(ascii: "Z"): return gmt(short: false)   // 4, and 6 or more (as ICU4C): the long GMT form
        case UInt8(ascii: "V"):
            guard count <= 4 else { return "" }   // 5 letters or more: nothing, as in ICU4C
            // VV is the zone's identifier, which needs no names.
            if count == 2, let zone { return zone.identifier }
            return gmt(short: false)
        default: return ""
        }
    }
}
