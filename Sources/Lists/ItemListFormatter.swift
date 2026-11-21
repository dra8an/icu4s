// Lists of items in a locale: "a, b, and c", "a, b, or c", "3 feet, 7 inches" (the kind "lists", DataBuild/kind_lists.py).
// As ICU4C's ListFormatter (i18n/listformatter.cpp), and ICU4X's ListFormatter: 3 types (and, or, unit) in 3 widths.
// A module of its own (decision 124). The public API is a draft for the user's review (Docs: "New components 2026-11-20").

import CData
import Core

extension ListFormat: @unchecked @retroactive Sendable {}

/// Writes a list of items: "a, b, and c" in English, "a, b y c" in Spanish. ICU4X's ListFormatter (named for what it does: Foundation has a ListFormatter, decision 116).
public struct ItemListFormatter: Sendable {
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
    let patterns: ListPatterns

    /// The locale that the caller asked for, in canonical form.
    public var requestedLocale: String { patterns.requestedLocale }
    /// True when the data has all that the full data has for the locale.
    public var isComplete: Bool { patterns.isComplete }

    /// The text of the list. No items: an empty text; 1 item: the item.
    public func format(_ items: [String]) -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        case 2: return icuSimpleFormat(patterns.two(before: items[1]), [items[0], items[1]])
        default:
            var text = icuSimpleFormat(patterns.start, [items[0], items[1]])
            for item in items[2..<(items.count - 1)] { text = icuSimpleFormat(patterns.middle, [text, item]) }
            return icuSimpleFormat(patterns.end(before: items[items.count - 1]), [text, items[items.count - 1]])
        }
    }
}

/// The 4 patterns of a style in a locale, and the rule of the language that changes the word before some items
/// (ContextualHandler of ICU4C).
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
    public func formatter(_ type: ItemListFormatter.ListType = .and, width: ItemListFormatter.Width = .wide, in locale: LocaleIdentifier) -> ItemListFormatter {
        resolve(type, width, String(cString: locale.identifier))
    }

    public func formatter(_ type: ItemListFormatter.ListType = .and, width: ItemListFormatter.Width = .wide, inLocaleIdentifier identifier: String) -> ItemListFormatter {
        resolve(type, width, identifier)
    }

    func resolve(_ type: ItemListFormatter.ListType, _ width: ItemListFormatter.Width, _ locale: String) -> ItemListFormatter {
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
        return ItemListFormatter(patterns: ListPatterns(requestedLocale: place.requested, isComplete: place.isComplete, language: language,
                                                    start: parts[0] ?? "{0}, {1}", middle: parts[1] ?? "{0}, {1}",
                                                    end: parts[2] ?? "{0}, {1}", two: parts[3] ?? "{0}, {1}"))
    }
}

/// The styles of the data, in the order of their numbers (DataBuild/tables.py LIST_STYLES).
let listStyles = ["standard", "standard-short", "standard-narrow", "or", "or-short", "or-narrow", "unit", "unit-short", "unit-narrow"]

extension ItemListFormatter {
    // One form of each initializer (decision 112): a locale that the code names (.de), or a string known at run time.

    @_alwaysEmitIntoClient
    public init(_ type: ListType = .and, width: Width = .wide, locale: LocaleIdentifier) {
        self = ListFormat.table.formatter(type, width: width, in: locale)
    }

    @_alwaysEmitIntoClient
    public init(_ type: ListType = .and, width: Width = .wide, locale: String) {
        self = ListFormat.table.formatter(type, width: width, inLocaleIdentifier: locale)
    }
}
