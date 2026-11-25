// The components that had no rows (S2, 2026-11-24): number ranges, UnicodeSets (a pattern made, and membership), the
// names of languages, scripts and regions (DisplayNames), collation search, and the relative date styles. The same
// work as ICU4C/bench.cpp's rows of the same names.

import Foundation
import Core
import Numbers
import NumberRanges
import UnicodeSets
import DisplayNames
import Collation
import CollationSearch
import RelativeDateStyles
import DatePatterns
import NumberSkeletons
import RuleNumbers
import MeasureUnits

func numberRangeRows() {
    let values = benchNumbers.map { DecimalNumber($0)! }
    for locale in ["en", "de", "ar", "ja"] {
        let decimal = DecimalFormatter(locale: locale)
        measure("number.range.\(locale)", items: values.count - 1) {
            var hash = OutputHash()
            for i in 0..<(values.count - 1) { hash.add(decimal.formatRange(values[i], values[i + 1])) }
            return hash.value
        }
    }
}

/// The patterns of the UnicodeSet rows.
let setPatterns = ["[[:Greek:]&[:Lu:]]", "[\\p{L}-[a-z]]", "[[:Han:][:Hiragana:][:Katakana:]]", "[a-zα-ω\\u0400-\\u04FF]", "[^[:Cc:][:Zs:]]"]

func unicodeSetRows(_ folder: String) {
    measure("unicodeset.parse", items: setPatterns.count) {
        var hash = OutputHash()
        for pattern in setPatterns { hash.add((try? UnicodeSet(pattern: pattern))?.count ?? -1) }
        return hash.value
    }
    let letters = try! UnicodeSet(pattern: "[[:L:]-[:Latin:]]")
    for locale in ["en", "ru", "ja"] {
        let lines = corpus(folder, locale)
        measure("unicodeset.contains.\(locale)", items: lines.count) {
            var hash = OutputHash()
            for line in lines {
                var count = 0
                for scalar in line.unicodeScalars where letters.contains(scalar) { count += 1 }
                hash.add(count)
            }
            return hash.value
        }
    }
}

/// The codes whose names are written (a code without a name: the code, as ICU4C's default substitution).
let languageCodes = ["en", "de", "fr", "ja", "zh", "ar", "ru", "pt", "es", "hi", "sw", "yue", "nds", "gsw", "haw", "tlh"]
let regionCodes = ["US", "DE", "JP", "FR", "BR", "IN", "CN", "RU", "EG", "419", "001", "150", "GB", "TW", "HK", "ZA"]
let scriptCodes = ["Latn", "Cyrl", "Arab", "Hans", "Hant", "Jpan", "Deva", "Grek", "Hebr", "Thai", "Kore", "Ethi"]

func codeNameRows() {
    for locale in ["en", "de", "ja", "ar"] {
        let languages = CodeNames(languages: DisplayNameOptions(), locale: locale)
        let regions = CodeNames(regions: DisplayNameOptions(), locale: locale)
        let scripts = CodeNames(scripts: DisplayNameOptions(), locale: locale)
        measure("names.codes.\(locale)", items: languageCodes.count + regionCodes.count + scriptCodes.count) {
            var hash = OutputHash()
            for code in languageCodes { hash.add(languages.name(for: code) ?? code) }
            for code in regionCodes { hash.add(regions.name(for: code) ?? code) }
            for code in scriptCodes { hash.add(scripts.name(for: code) ?? code) }
            return hash.value
        }
    }
}

/// The text searched for in each line of a corpus: its third and fourth characters' scalars from the next line, so that
/// most searches find nothing and some find a match (the same choice in bench.cpp).
func searchPatterns(_ lines: [String]) -> [String] {
    lines.indices.map { i in
        let next = Array(lines[(i + 1) % lines.count].unicodeScalars)
        return next.count >= 4 ? String(String.UnicodeScalarView(next[2..<4])) : "a"
    }
}

func collationSearchRows(_ folder: String) {
    for locale in ["en", "de", "ru"] {
        let lines = corpus(folder, locale)
        let patterns = searchPatterns(lines)
        let collator = Collator(locale: locale, options: Collator.Options(strength: .primary))
        measure("collation.search.\(locale)", items: lines.count) {
            var hash = OutputHash()
            for (line, pattern) in zip(lines, patterns) { hash.add(collator.firstRange(of: pattern, in: line).map { String(line[$0]) } ?? "-") }
            return hash.value
        }
    }
}

func relativeDateStyleRows() {
    // Today at noon (UTC), and 3 days before and after: ICU4C's relative styles compare with the real today.
    let noon = (Date().timeIntervalSince1970 / 86_400).rounded(.down) * 86_400 + 43_200
    let moments = (-3...3).map { noon + Double($0) * 86_400 }
    let zone = TimeZoneRules(.gmt)
    for locale in ["en", "de", "ja"] {
        let formatter = RelativeDateStyleFormatter(date: .long, time: .short, among: [.gregorian], locale: locale)!
        measure("date.relative.\(locale)", items: moments.count) {
            var hash = OutputHash()
            for moment in moments { hash.add(formatter.format(secondsSince1970: moment, in: zone, now: Date().timeIntervalSince1970)) }
            return hash.value
        }
    }
}

/// Numbers written by rules (RuleNumbers, ICU4C's RuleBasedNumberFormat in NumberFormat): the decimal style of a locale
/// whose numbering system has no digits. (Not hebr or roman: the library writes those by hand for dates, not in a
/// number style; known-differences.md.)
func ruleNumberRows() {
    for (name, locale) in [("zh-hant", "zh-u-nu-hant"), ("en-armn", "en-u-nu-armn"), ("ja-jpan", "ja-u-nu-jpan")] {
        let formatter = NumberOptionsFormatter(style: .decimal, locale: locale)
        measure("number.rule.\(name)", items: benchNumbers.count) {
            var hash = OutputHash()
            for value in benchNumbers { hash.add(formatter.format(decimal: value) ?? "-") }
            return hash.value
        }
    }
}

/// Unit identifiers read and written in their canonical form (MeasureUnits, ICU4C's MeasureUnit::forIdentifier and
/// getIdentifier).
let unitIdentifiers = ["meter", "kilometer-per-hour", "square-meter", "meter-per-square-second", "meter-kilogram-per-square-second", "cubic-centimeter", "liter-per-100-kilometer", "milligram-ofglucose-per-deciliter", "pound-force-foot", "kilowatt-hour-per-100-kilometer", "per-second", "megabyte", "square-kilometer-per-hour", "joule-per-kelvin", "mile-per-gallon-imperial", "nanosecond"]

func unitIdentifierRows() {
    measure("units.identifier", items: unitIdentifiers.count) {
        var hash = OutputHash()
        for identifier in unitIdentifiers { hash.add(MeasureUnit(identifier: identifier)?.identifier ?? "-") }
        return hash.value
    }
}

/// The names of time zones in a pattern (S2, 2026-11-25): the specific short and long names (z, zzzz), the generic long
/// name (vvvv) and the generic location (VVVV), in 8 zones with a formatter each, 125 moments each. The same work as
/// ICU4C/bench.cpp's rows of the same names.
let zoneRowZones = ["Europe/Berlin", "America/New_York", "America/Los_Angeles", "Asia/Kolkata", "Australia/Sydney", "America/Sao_Paulo",
                    "Africa/Cairo", "America/Indiana/Knox"]

func zoneNameRows() {
    let zones = zoneRowZones.map { TimeZoneRules(identifier: $0)! }
    for (name, pattern) in [("short", "z"), ("long", "zzzz"), ("generic", "vvvv"), ("location", "VVVV")] {
        for locale in ["en", "de", "ja"] {
            let formatter = DatePatternFormatter(pattern: pattern, calendar: .gregorian, locale: locale)
            measure("date.zone.\(name).\(locale)", items: zones.count * 125) {
                var hash = OutputHash()
                for zone in zones { for moment in benchMoments.prefix(125) { hash.add(formatter.format(secondsSince1970: moment, in: zone)) } }
                return hash.value
            }
        }
    }
}
