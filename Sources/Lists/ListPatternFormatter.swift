// Lists of items in a locale: "a, b, and c", "a, b, or c", "3 feet, 7 inches" (the kind "lists", DataBuild/kind_lists.py).
// As ICU4C's ListFormatter (i18n/listformatter.cpp), and ICU4X's ListFormatter: 3 types (and, or, unit) in 3 widths.
// A module of its own (decision 124). Reviewed with the user on 2026-11-23: the name ListPatternFormatter, a sequence of
// items, and the place of each item in the text (decision 167).

import CData
import Core

extension ListFormat: @unchecked @retroactive Sendable {}

// Decisions 116 and 167 (the name).
/// Writes a list of items: "a, b, and c" in English, "a, b y c" in Spanish. ICU4X's ListFormatter, named after CLDR's
/// listPatterns as DatePatternFormatter is (Foundation has a ListFormatter).
public struct ListPatternFormatter: Sendable {
    /// What the list says of its items.
    public enum ListType: Sendable, Hashable {
        /// All of them: "a, b, and c".
        case and
        /// One of them: "a, b, or c".
        case or
        /// The parts of one amount: "3 feet, 7 inches".
        case unit
    }

    /// How long the words between the items are.
    public enum Width: Sendable, Hashable {
        /// "a, b, and c".
        case wide
        /// "a, b, & c".
        case short
        /// "a, b, c".
        case narrow
    }

    /// The patterns, in a final class: a copy of the formatter is one reference (the rule on types in CLAUDE.md).
    @usableFromInline let patterns: ListPatterns

    /// The locale that the caller asked for, in canonical form.
    package var requestedLocale: String { patterns.requestedLocale }
    /// True when the data has all that the full data has for the locale.
    package var isComplete: Bool { patterns.isComplete }

    /// The text of the list. No items: an empty text; 1 item: the item.
    public func format(_ items: [String]) -> String {
        guard var text = items.first else { return "" }
        for i in items.indices.dropFirst() {
            let joining = pattern(joining: i, of: items)
            if !ListPatternFormatter.appendJoined(&text, joining, items[i]) { text = icuSimpleFormat(joining, [text, items[i]]) }
        }
        return text
    }

    /// A pattern that starts with "{0}", has "{1}" once and no other "{" or quote ("{0}, {1}", as most): the text so far
    /// extended in place with the rest of the pattern and the item (S2, 2026-11-24: each join made a new text and an
    /// array of the two). False for any other pattern, which `icuSimpleFormat` writes.
    static func appendJoined(_ text: inout String, _ pattern: String, _ item: String) -> Bool {
        // The UTF-8 offset of "{1}", when the pattern is such a pattern.
        let place = pattern.utf8.withContiguousStorageIfAvailable { b -> Int? in
            guard b.count >= 6, b[0] == UInt8(ascii: "{"), b[1] == UInt8(ascii: "0"), b[2] == UInt8(ascii: "}") else { return nil }
            var found: Int? = nil
            for k in 3..<b.count {
                if b[k] == UInt8(ascii: "'") { return nil }
                if b[k] == UInt8(ascii: "{") {
                    guard found == nil, k + 2 < b.count, b[k + 1] == UInt8(ascii: "1"), b[k + 2] == UInt8(ascii: "}") else { return nil }
                    found = k
                }
            }
            return found
        } ?? nil
        guard let place else { return false }
        let start = pattern.utf8.startIndex
        text += pattern[pattern.utf8.index(start, offsetBy: 3)..<pattern.utf8.index(start, offsetBy: place)]
        text += item
        text += pattern[pattern.utf8.index(start, offsetBy: place + 3)...]
        return true
    }

    /// The pattern that joins the text so far ({0}) and the item at `i` ({1}), as ICU4C's ListFormatter: "two" for 2
    /// items, else "start" for the second, "end" for the last, "middle" between.
    @usableFromInline
    func pattern(joining i: Int, of items: [String]) -> String {
        if items.count == 2 { return patterns.two(before: items[1]) }
        return i == 1 ? patterns.start : i == items.count - 1 ? patterns.end(before: items[i]) : patterns.middle
    }

    // Decision 167.
    /// The text of the list and the place of each item in it, one range for each item in the order of the items (ICU4C's
    /// FormattedList with its element fields; the rest of the text is the literal words between them). An empty item has
    /// an empty range, where ICU4C's FormattedList has no field. Emitted into the app that calls it, so that an app that
    /// only formats does not keep its code.
    @_alwaysEmitIntoClient
    public func formatToParts(_ items: [String]) -> (text: String, items: [Range<String.Index>]) {
        guard var text = items.first else { return ("", []) }
        var offsets = [0..<text.utf8.count]
        for i in items.indices.dropFirst() { ListPatternFormatter.join(pattern(joining: i, of: items), &text, &offsets, items[i]) }
        let utf8 = text.utf8
        return (text, offsets.map { utf8.index(utf8.startIndex, offsetBy: $0.lowerBound)..<utf8.index(utf8.startIndex, offsetBy: $0.upperBound) })
    }

    /// Applies a pattern of 2 places: the text so far for {0}, an item for {1}; the UTF-8 offsets of the items follow
    /// the text.
    @_alwaysEmitIntoClient
    static func join(_ pattern: String, _ text: inout String, _ offsets: inout [Range<Int>], _ item: String) {
        // The pattern's literal pieces, by formatting it with 2 noncharacters (which no pattern has; Swift's string
        // literals refuse noncharacters, so they are made from their values).
        let first = Unicode.Scalar(UInt32(0xFDD0))!, second = Unicode.Scalar(UInt32(0xFDD1))!
        let scalars = Array(icuSimpleFormat(pattern, [String(first), String(second)]).unicodeScalars)
        // The pattern's pieces and its places in their order: at {0} the text so far, whose items move by what comes
        // before it; at {1} the item. A place the pattern does not have gives empty ranges, so that there is always one
        // range for each item (code review, 2026-11-29: with {1} before {0} the new item's range moved with the others,
        // and a pattern without a place lost ranges).
        let places = scalars.indices.filter { scalars[$0] == first || scalars[$0] == second }
        var result = ""
        var pieceStart = 0, sawText = false, sawItem = false
        var itemRange = 0..<0
        func append(_ range: Range<Int>) { result += String(String.UnicodeScalarView(scalars[range])) }
        for place in places {
            append(pieceStart..<place)
            // A place written twice is the text twice, as `format` writes it; the ranges are of the first.
            if scalars[place] == first {
                if !sawText {
                    let shift = result.utf8.count
                    offsets = offsets.map { ($0.lowerBound + shift)..<($0.upperBound + shift) }
                    sawText = true
                }
                result += text
            } else {
                if !sawItem {
                    itemRange = result.utf8.count..<(result.utf8.count + item.utf8.count)
                    sawItem = true
                }
                result += item
            }
            pieceStart = place + 1
        }
        append(pieceStart..<scalars.count)
        if !sawText { offsets = offsets.map { _ in 0..<0 } }
        offsets.append(itemRange)
        text = result
    }

    /// The text of a list of any sequence of items (a set, a slice, a lazy map): emitted into the app, as the array form.
    @_alwaysEmitIntoClient
    public func format(_ items: some Sequence<String>) -> String { format(Array(items)) }

    /// The text of a list of any sequence of items, with the range of each item in it; see `formatToParts(_:)`.
    @_alwaysEmitIntoClient
    public func formatToParts(_ items: some Sequence<String>) -> (text: String, items: [Range<String.Index>]) { formatToParts(Array(items)) }
}

/// The 4 patterns of a style in a locale, and the rule of the language that changes the word before some items
/// (ContextualHandler of ICU4C).
@usableFromInline
final class ListPatterns: Sendable {
    let requestedLocale: String
    let isComplete: Bool
    let start: String
    let middle: String
    let twoPattern: String
    let endPattern: String
    /// The rule, and the patterns that it gives when it applies (nil: the pattern stays).
    let rule: ListRule
    let ruleTwo: String?
    let ruleEnd: String?

    init(requestedLocale: String, isComplete: Bool, language: Substring, start: String, middle: String, end: String, two: String) {
        (self.requestedLocale, self.isComplete, self.start, self.middle, twoPattern, endPattern) = (requestedLocale, isComplete, start, middle, two, end)
        // createPatternHandler of ICU4C: Spanish "y" and "o", Hebrew "ו", when the locale's pattern is that word.
        var rule = ListRule.none, ruleTwo: String?, ruleEnd: String?
        func change(_ from: String, _ to: String, _ wanted: ListRule) -> Bool {
            guard two == from || end == from else { return false }
            (rule, ruleTwo, ruleEnd) = (wanted, two == from ? to : nil, end == from ? to : nil)
            return true
        }
        if language == "es" {
            if !change("{0} y {1}", "{0} e {1}", .spanishE) { _ = change("{0} o {1}", "{0} u {1}", .spanishU) }
        } else if language == "he" || language == "iw" {
            _ = change("{0} \u{05D5}{1}", "{0} \u{05D5}-{1}", .hebrewVavDash)
        }
        (self.rule, self.ruleTwo, self.ruleEnd) = (rule, ruleTwo, ruleEnd)
    }

    func two(before item: String) -> String {
        if let ruleTwo, rule.applies(to: item) { return ruleTwo }
        return twoPattern
    }

    func end(before item: String) -> String {
        if let ruleEnd, rule.applies(to: item) { return ruleEnd }
        return endPattern
    }
}

/// The rules of ICU4C that change the word before an item.
enum ListRule: Sendable {
    case none
    /// Spanish "y" is "e" before a word that starts with "i", or with "hi" but not "hia" or "hie" (shouldChangeToE).
    case spanishE
    /// Spanish "o" is "u" before a word that starts with "o", "ho" or "8", and before "11" alone or with a space after it
    /// (shouldChangeToU).
    case spanishU
    /// Hebrew "ו" takes a hyphen before an item that does not start with a letter of the script Hebrew (shouldChangeToVavDash).
    case hebrewVavDash

    func applies(to item: String) -> Bool {
        // ICU4C reads the code units of UTF-16.
        let units = Array(item.utf16.prefix(3))
        func at(_ index: Int, _ letters: Character...) -> Bool {
            index < units.count && letters.contains { $0.utf16.first == units[index] }
        }
        switch self {
        case .none:
            return false
        case .spanishE:
            if at(0, "h", "H") && at(1, "i", "I") && (units.count == 2 || !at(2, "a", "A", "e", "E")) { return true }
            return at(0, "i", "I")
        case .spanishU:
            if at(0, "o", "O", "8") { return true }
            if at(0, "h", "H") && at(1, "o", "O") { return true }
            return at(0, "1") && at(1, "1") && (units.count == 2 || at(2, " "))
        case .hebrewVavDash:
            guard let first = item.unicodeScalars.first else { return false }
            return !hebrewScriptRanges.contains { $0.contains(first.value) }
        }
    }
}

extension ListFormat {
    // The functions with `in locale:` take a locale that the code names; with `inLocaleIdentifier:`, one that is known
    // only at run time (the data tool reads which of them the app calls).

    /// A formatter of lists.
    public func formatter(_ type: ListPatternFormatter.ListType = .and, width: ListPatternFormatter.Width = .wide, in locale: LocaleIdentifier) -> ListPatternFormatter {
        resolve(type, width, String(cString: locale.identifier))
    }

    /// A list formatter in a locale that is known only at run time (an identifier such as "de-AT").
    public func formatter(_ type: ListPatternFormatter.ListType = .and, width: ListPatternFormatter.Width = .wide, inLocaleIdentifier identifier: String) -> ListPatternFormatter {
        resolve(type, width, identifier)
    }

    func resolve(_ type: ListPatternFormatter.ListType, _ width: ListPatternFormatter.Width, _ locale: String) -> ListPatternFormatter {
        let table = TableReader(table: self.table, locales: self.locales, kind: 20, name: "lists")
        let place = LocaleStart(table: table, kind: "lists", identifier: locale)
        // The style (DataBuild/tables.py LIST_STYLES): standard, or, unit, each in 3 widths.
        var style = (type == .and ? 0 : type == .or ? 3 : 6) + (width == .wide ? 0 : width == .short ? 1 : 2)
        // Each part from the first locale of the chain that has it; the missing parts from the style of root's alias,
        // again from the first locale (ListFormatter::loadListFormatInternal of ICU4C).
        var parts = [String?](repeating: nil, count: 4)
        for _ in 0..<9 {
            for part in 0..<4 where parts[part] == nil {
                parts[part] = table.find(from: place.start, key: style << 4 | part).map { table.string($0.reference) }
            }
            guard parts.contains(where: { $0 == nil }),
                  let alias = table.find(from: place.start, key: style << 4 | 15).map({ table.string($0.reference) }),
                  let next = listStyles.firstIndex(of: alias) else { break }
            style = next
        }
        let language = place.requested.prefix { $0 != "-" && $0 != "_" }
        return ListPatternFormatter(patterns: ListPatterns(requestedLocale: place.requested, isComplete: place.isComplete, language: language,
                                                    start: parts[0] ?? "{0}, {1}", middle: parts[1] ?? "{0}, {1}",
                                                    end: parts[2] ?? "{0}, {1}", two: parts[3] ?? "{0}, {1}"))
    }
}

/// The styles of the data, in the order of their numbers (DataBuild/tables.py LIST_STYLES).
let listStyles = ["standard", "standard-short", "standard-narrow", "or", "or-short", "or-narrow", "unit", "unit-short", "unit-narrow"]

extension ListPatternFormatter {
    // One form of each initializer (decision 112): a locale that the code names (.de), or a string known at run time.

    /// A list formatter in a locale that the code names (`.de`): "a, b und c".
    @_alwaysEmitIntoClient
    public init(_ type: ListType = .and, width: Width = .wide, locale: LocaleIdentifier) {
        self = ListFormat.table.formatter(type, width: width, in: locale)
    }

    /// A list formatter in a locale that is known only at run time (an identifier such as "de-AT").
    @_alwaysEmitIntoClient
    public init(_ type: ListType = .and, width: Width = .wide, locale: String) {
        self = ListFormat.table.formatter(type, width: width, inLocaleIdentifier: locale)
    }
}
