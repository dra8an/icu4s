// Grapheme clusters, words and sentences (UAX #29) as ICU4C's BreakIterator finds them: ICU4C's own compiled rules, run
// by the engine of BreakRules.swift. As ICU4X's GraphemeClusterSegmenter, WordSegmenter, SentenceSegmenter. Decision 126;
// the public API is a draft for the user's review (Docs: "New components 2026-11-20").

import Core

extension GraphemeSegmentation: @unchecked @retroactive Sendable {}
extension WordSegmentation: @unchecked @retroactive Sendable {}
extension SentenceSegmentation: @unchecked @retroactive Sendable {}
extension LineSegmentation: @unchecked @retroactive Sendable {}
extension LineStyleSegmentation: @unchecked @retroactive Sendable {}

/// The code points of a text, and the index of each in the text (and the end).
private func scalarsAndIndexes(_ text: String) -> ([UInt32], [String.Index]) {
    var values: [UInt32] = [], indexes: [String.Index] = []
    // At most one scalar for each byte of UTF-8: the arrays do not grow on the way (S2).
    values.reserveCapacity(text.utf8.count)
    indexes.reserveCapacity(text.utf8.count + 1)
    var index = text.unicodeScalars.startIndex
    for scalar in text.unicodeScalars {
        values.append(scalar.value)
        indexes.append(index)
        text.unicodeScalars.formIndex(after: &index)
    }
    indexes.append(text.endIndex)
    return (values, indexes)
}

/// The boundaries of a text by some rules (its start and the end of each segment), without their statuses: one array
/// less than `segment(_:_:)` and a map (S2).
/// `abbreviations`: sentences only (the product SentenceAbbreviations), the boundaries after an abbreviation left out.
private func boundaryIndexes(_ text: String, _ rules: BreakRules, _ abbreviations: (check: AbbreviationCheck, lists: UnsafeRawPointer)? = nil) -> [String.Index] {
    let (values, indexes) = scalarsAndIndexes(text)
    if values.isEmpty { return [text.startIndex] }
    var result: [String.Index] = []
    result.reserveCapacity(values.count + 1)
    rules.forEachBoundary(values) { offset, _ in
        if let abbreviations, offset > 0, offset < values.count,
           values.withUnsafeBufferPointer({ abbreviations.check($0.baseAddress!, $0.count, offset, abbreviations.lists) }) { return }
        result.append(indexes[offset])
    }
    return result
}

/// The boundaries of a text by some rules: its start, the end of each segment, and the rule status of each.
private func segment(_ text: String, _ rules: BreakRules) -> [(index: String.Index, status: Int)] {
    let (values, indexes) = scalarsAndIndexes(text)
    if values.isEmpty { return [(text.startIndex, 0)] }
    return rules.boundaries(values).map { (indexes[$0.offset], $0.status) }
}

/// Finds the grapheme clusters of a text: the characters that a user sees ("é" of 2 code points is one, "🇩🇪" is one).
/// ICU4X's GraphemeClusterSegmenter.
public struct GraphemeClusterSegmenter: Sendable {
    let rules: BreakRules

    /// The boundaries: the start of the text, then the end of each cluster.
    public func segment(_ text: String) -> [String.Index] { boundaryIndexes(text, rules) }

    /// The rule statuses of the segments, as ICU4C's getRuleStatus gives them (for a check against ICU4C).
    package func ruleStatuses(_ text: String) -> [Int] { Segmentation.segment(text, rules).dropFirst().map(\.status) }
}

/// Finds the words of a text, and the spaces and punctuation between them. ICU4X's WordSegmenter. Thai, Lao, Burmese and
/// Khmer are divided into words with ICU4C's dictionaries when the app's data has that language; without it, and for
/// Chinese and Japanese, a run of those scripts is divided by the rules alone.
public struct WordSegmenter: Sendable {
    /// What a segment is, by the rule that ended it (ICU4C's rule status: UBRK_WORD_NONE, _NUMBER, _LETTER, _KANA, _IDEO).
    public enum WordType: Sendable, Hashable {
        /// Spaces, punctuation, symbols.
        case none
        /// A number: "123", "3.14".
        case number
        /// A word of letters: "hello".
        case letter
        /// Kana: "カタカナ".
        case kana
        /// Han characters, one at a time without a dictionary: "漢".
        case ideographic

        init(status: Int) {
            switch status {
            case 100..<200: self = .number
            case 200..<300: self = .letter
            case 300..<400: self = .kana
            case 400..<500: self = .ideographic
            default: self = .none
            }
        }
    }

    let rules: BreakRules

    /// The boundaries: the start of the text, then the end of each segment.
    public func segment(_ text: String) -> [String.Index] { boundaryIndexes(text, rules) }

    /// The segments, each with its type.
    public func segments(_ text: String) -> [(range: Range<String.Index>, type: WordType)] {
        let found = Segmentation.segment(text, rules)
        return zip(found, found.dropFirst()).map { ($0.index..<$1.index, WordType(status: $1.status)) }
    }

    /// The rule statuses of the segments, as ICU4C's getRuleStatus gives them (for a check against ICU4C).
    package func ruleStatuses(_ text: String) -> [Int] { Segmentation.segment(text, rules).dropFirst().map(\.status) }
}

/// The check of the product SentenceAbbreviations (ICU4C's ss=standard): (the text's code points, their count, a
/// boundary, the lists) -> true when no sentence ends there.
package typealias AbbreviationCheck = @convention(c) (UnsafePointer<UInt32>, Int, Int, UnsafeRawPointer) -> Bool

/// Finds the sentences of a text. ICU4X's SentenceSegmenter.
public struct SentenceSegmenter: Sendable {
    let rules: BreakRules
    /// The abbreviations after which no sentence ends (ICU4C's ss=standard; overnight T7): set only by the product
    /// SentenceAbbreviations, which has the check and gives it the lists of the locale.
    nonisolated(unsafe) var abbreviations: (check: AbbreviationCheck, lists: UnsafeRawPointer)?

    init(rules: BreakRules) { self.rules = rules }

    /// The same segmenter with the check and the lists of the product SentenceAbbreviations (nil: none).
    package func with(abbreviations: (check: AbbreviationCheck, lists: UnsafeRawPointer)?) -> SentenceSegmenter {
        var made = self
        made.abbreviations = abbreviations
        return made
    }

    /// The boundaries: the start of the text, then the end of each sentence.
    public func segment(_ text: String) -> [String.Index] { boundaryIndexes(text, rules, abbreviations) }

    /// The rule statuses of the sentences (ICU4C's UBRK_SENTENCE_TERM 0, UBRK_SENTENCE_SEP 100), for a check against ICU4C.
    /// Without the abbreviations (the product SentenceAbbreviations has `ruleStatusesAfterAbbreviations(_:)`).
    package func ruleStatuses(_ text: String) -> [Int] { Segmentation.segment(text, rules).dropFirst().map(\.status) }
}

/// Finds where a text may break into lines (UAX #14 as ICU4C's line rules have it). ICU4X's LineSegmenter. Thai, Lao,
/// Burmese and Khmer break between words with ICU4C's dictionaries when the app's data has that language; without it,
/// by the rules alone.
public struct LineSegmenter: Sendable {
    /// How strictly a line may not start with some punctuation (ICU4C's keyword lb; CSS line-break).
    public enum Strictness: Sendable, Hashable {
        /// The locale's default.
        case `default`
        /// The fewest limits: a line may also start with iteration marks and some punctuation (CSS line-break: loose).
        case loose
        /// The usual limits: a line may start with small kana (CSS line-break: normal).
        case normal
        /// The most limits: no line starts with small kana or a prolonged sound mark (CSS line-break: strict).
        case strict
    }

    let rules: BreakRules

    /// The boundaries: the start of the text, then each position where a line may end.
    public func segment(_ text: String) -> [String.Index] { boundaryIndexes(text, rules) }

    /// The rule statuses (ICU4C's UBRK_LINE_SOFT 0, UBRK_LINE_HARD 100: after a line break character), for a check.
    package func ruleStatuses(_ text: String) -> [Int] { Segmentation.segment(text, rules).dropFirst().map(\.status) }
}

/// The rules of a kind of segmentation for a locale: the entry of the first locale of the chain that has some.
func rules(_ table: UnsafePointer<UInt8>, _ locales: UnsafePointer<UInt8>, kind: Int, name: String, locale: String) -> BreakRules {
    let reader = TableReader(table: table, locales: locales, kind: kind, name: name)
    let start = LocaleStart(table: reader, kind: name, identifier: locale).start
    guard let found = reader.find(from: start, key: 0) else { preconditionFailure("the data table \(name) has no rules") }
    return BreakRules(reader.largeValue(found.reference))
}

extension GraphemeSegmentation {
    /// Grapheme clusters are the same in every locale.
    @usableFromInline
    package func segmenter() -> GraphemeClusterSegmenter {
        GraphemeClusterSegmenter(rules: rules(self.table, self.locales, kind: 23, name: "segmentation/grapheme", locale: "und"))
    }
}

extension WordSegmentation {
    /// A word segmenter for a locale that the code names (`.de`).
    @usableFromInline
    package func segmenter(in locale: LocaleIdentifier) -> WordSegmenter { segmenter(String(cString: locale.identifier)) }
    /// A word segmenter for a locale that is known only at run time.
    @usableFromInline
    package func segmenter(inLocaleIdentifier identifier: String) -> WordSegmenter { segmenter(identifier) }
    func segmenter(_ locale: String) -> WordSegmenter {
        var made = rules(self.table, self.locales, kind: 24, name: "segmentation/word", locale: locale)
        made.dictionaries = (self.dictionaries, self.locales)
        return WordSegmenter(rules: made)
    }
}

extension SentenceSegmentation {
    /// A sentence segmenter for a locale that the code names (`.de`).
    @usableFromInline
    package func segmenter(in locale: LocaleIdentifier) -> SentenceSegmenter { segmenter(String(cString: locale.identifier)) }
    /// A sentence segmenter for a locale that is known only at run time.
    @usableFromInline
    package func segmenter(inLocaleIdentifier identifier: String) -> SentenceSegmenter { segmenter(identifier) }
    func segmenter(_ locale: String) -> SentenceSegmenter {
        SentenceSegmenter(rules: rules(self.table, self.locales, kind: 25, name: "segmentation/sentence", locale: locale))
    }
}

extension LineSegmentation {
    /// The locale's default style of line breaking.
    @usableFromInline
    package func segmenter(in locale: LocaleIdentifier) -> LineSegmenter { segmenter(String(cString: locale.identifier)) }
    /// The locale's default style of line breaking, for a locale that is known only at run time.
    @usableFromInline
    package func segmenter(inLocaleIdentifier identifier: String) -> LineSegmenter { segmenter(identifier) }
    func segmenter(_ locale: String) -> LineSegmenter {
        var made = rules(self.table, self.locales, kind: 28, name: "segmentation/line", locale: locale)
        made.dictionaries = (self.dictionaries, self.locales)
        return LineSegmenter(rules: made)
    }
}

extension LineStyleSegmentation {
    /// A style of line breaking: ICU4C's keywords lb (loose, normal, strict) and lw=phrase (phrases: only Japanese and
    /// Korean have them). A style that the data does not have for the locale gives the default style.
    @usableFromInline
    package func segmenter(strictness: LineSegmenter.Strictness, phrases: Bool = false, in locale: LocaleIdentifier) -> LineSegmenter {
        segmenter(strictness, phrases, String(cString: locale.identifier))
    }

    /// A style of line breaking, for a locale that is known only at run time.
    @usableFromInline
    package func segmenter(strictness: LineSegmenter.Strictness, phrases: Bool = false, inLocaleIdentifier identifier: String) -> LineSegmenter {
        segmenter(strictness, phrases, identifier)
    }

    func segmenter(_ strictness: LineSegmenter.Strictness, _ phrases: Bool, _ locale: String) -> LineSegmenter {
        // BreakIterator::makeInstance of ICU4C: "line", "_" and the strictness, "_phrase" for ja and ko.
        let language = locale.prefix { $0 != "-" && $0 != "_" }
        var style = strictness == .loose ? 1 : strictness == .normal ? 2 : strictness == .strict ? 3 : 0
        if phrases && (language == "ja" || language == "ko") { style = style == 0 ? 4 : style + 4 }
        let reader = TableReader(table: self.styles, locales: self.locales, kind: 29, name: "segmentation/line/styles")
        let start = LocaleStart(table: reader, kind: "segmentation/line/styles", identifier: locale).start
        var made = rules(self.line, self.locales, kind: 28, name: "segmentation/line", locale: locale)
        if style > 0, let found = reader.find(from: start, key: style) { made = BreakRules(reader.largeValue(found.reference)) }
        made.dictionaries = (self.dictionaries, self.locales)
        return LineSegmenter(rules: made)
    }
}

// One form of each initializer (decision 112).

extension GraphemeClusterSegmenter {
    /// A segmenter of grapheme clusters: the same in every locale.
    @_alwaysEmitIntoClient
    public init() { self = GraphemeSegmentation.table.segmenter() }
}

extension WordSegmenter {
    /// A word segmenter for a locale that the code names (`.de`): the data tool gives the app that locale's rules.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier) { self = WordSegmentation.table.segmenter(in: locale) }

    /// A word segmenter for a locale that is known only at run time (an identifier such as "de-AT").
    @_alwaysEmitIntoClient
    public init(locale: String) { self = WordSegmentation.table.segmenter(inLocaleIdentifier: locale) }
}

extension SentenceSegmenter {
    /// A sentence segmenter for a locale that the code names (`.de`): the data tool gives the app that locale's rules.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier) { self = SentenceSegmentation.table.segmenter(in: locale) }

    /// A sentence segmenter for a locale that is known only at run time (an identifier such as "de-AT").
    @_alwaysEmitIntoClient
    public init(locale: String) { self = SentenceSegmentation.table.segmenter(inLocaleIdentifier: locale) }
}

extension LineSegmenter {
    /// A line segmenter for a locale that the code names (`.de`): the data tool gives the app that locale's rules.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier) { self = LineSegmentation.table.segmenter(in: locale) }

    /// A line segmenter for a locale that is known only at run time (an identifier such as "de-AT").
    @_alwaysEmitIntoClient
    public init(locale: String) { self = LineSegmentation.table.segmenter(inLocaleIdentifier: locale) }

    /// A style of line breaking for a locale that the code names: the strictness (ICU4C's keyword lb), and with `phrases`
    /// breaks only between phrases (lw=phrase: Japanese and Korean). A style that the data does not have gives the
    /// locale's default style.
    @_alwaysEmitIntoClient
    public init(strictness: Strictness, phrases: Bool = false, locale: LocaleIdentifier) {
        self = LineStyleSegmentation.tables.segmenter(strictness: strictness, phrases: phrases, in: locale)
    }

    /// A style of line breaking for a locale that is known only at run time; see `init(strictness:phrases:locale:)`.
    @_alwaysEmitIntoClient
    public init(strictness: Strictness, phrases: Bool = false, locale: String) {
        self = LineStyleSegmentation.tables.segmenter(strictness: strictness, phrases: phrases, inLocaleIdentifier: locale)
    }
}
