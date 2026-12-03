// No sentence break after an abbreviation (overnight T7, decision 204): ICU4C's sentence break iterator with the keyword
// ss=standard (SimpleFilteredSentenceBreakIterator of common/filteredbrk.cpp), with CLDR's lists of each locale (the kind
// segmentation/sentence/abbreviations; the data build splits each list as ICU4C's builder does). A product of its own,
// so that an app that does not ask for it links none of it: the module Segmentation only holds the check that this
// module hands its sentence segmenter.

import CData
import Core
import Segmentation

/// The tables of the abbreviations: read-only data, shared freely.
extension SentenceAbbreviationSegmentation: @unchecked @retroactive Sendable {}

/// No sentence break after an abbreviation (ICU4C's ss=standard).
extension SentenceSegmenter {
    /// A sentence segmenter for a locale that the code names that, with `breaksAfterAbbreviations` false, ends no
    /// sentence after one of the locale's abbreviations ("Mr.", "Ph.D."): CLDR's segmentation suppressions, as ICU4C's
    /// keyword ss=standard. Only de, en, es, fr, it, pt and ru have such a list; other locales break as `init(locale:)`.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, breaksAfterAbbreviations: Bool) {
        self = SentenceAbbreviationSegmentation.tables.segmenter(in: locale, breaksAfterAbbreviations: breaksAfterAbbreviations)
    }

    /// The same for a locale that is known only at run time; see `init(locale:breaksAfterAbbreviations:)`.
    @_alwaysEmitIntoClient
    public init(locale: String, breaksAfterAbbreviations: Bool) {
        self = SentenceAbbreviationSegmentation.tables.segmenter(inLocaleIdentifier: locale, breaksAfterAbbreviations: breaksAfterAbbreviations)
    }
}

/// The rule statuses with the abbreviations, for the checks.
extension SentenceSegmenter {
    /// The rule statuses of the sentences with the boundaries after abbreviations left out (for a check against ICU4C).
    package func ruleStatusesAfterAbbreviations(_ text: String) -> [Int] {
        let plain = with(abbreviations: nil)
        let kept = segment(text)
        return zip(plain.segment(text).dropFirst(), plain.ruleStatuses(text)).filter { kept.contains($0.0) }.map(\.1)
    }
}

extension SentenceAbbreviationSegmentation {
    /// A sentence segmenter for a locale that the code names, with no break after its abbreviations unless
    /// `breaksAfterAbbreviations`.
    @usableFromInline
    package func segmenter(in locale: LocaleIdentifier, breaksAfterAbbreviations: Bool) -> SentenceSegmenter {
        segmenter(String(cString: locale.identifier), breaksAfterAbbreviations)
    }

    /// The same for a locale that is known only at run time.
    @usableFromInline
    package func segmenter(inLocaleIdentifier identifier: String, breaksAfterAbbreviations: Bool) -> SentenceSegmenter {
        segmenter(identifier, breaksAfterAbbreviations)
    }

    func segmenter(_ locale: String, _ breaksAfterAbbreviations: Bool) -> SentenceSegmenter {
        let made = SentenceSegmentation(table: self.table, locales: self.locales).segmenter(inLocaleIdentifier: locale)
        if breaksAfterAbbreviations { return made }
        // The lists of the first locale of the chain that has some (ICU4C's brkitr bundle with fallback); none: no change.
        let reader = TableReader(table: self.abbreviations, locales: self.locales, kind: 56, name: "segmentation/sentence/abbreviations")
        let start = LocaleStart(table: reader, kind: "segmentation/sentence/abbreviations", identifier: locale).start
        guard let found = reader.find(from: start, key: 0) else { return made }
        // The value as it is in the data: its 16-bit length, then its bytes.
        return made.with(abbreviations: (check: { sentenceAbbreviationException($0, $1, $2, $3) },
                                         lists: UnsafeRawPointer(self.abbreviations) + reader.value(found.reference).at - 2))
    }
}

/// The next code point of UTF-8 bytes at `at` (the lists of the data are valid UTF-8).
private func decode(_ bytes: UnsafeRawPointer, _ at: inout Int) -> UInt32 {
    let first = UInt32(bytes.load(fromByteOffset: at, as: UInt8.self))
    at += 1
    if first < 0x80 { return first }
    let extra = first >= 0xF0 ? 3 : first >= 0xE0 ? 2 : 1
    var value = first & (0x3F >> UInt32(extra))
    for _ in 0..<extra {
        value = value << 6 | UInt32(bytes.load(fromByteOffset: at, as: UInt8.self)) & 0x3F
        at += 1
    }
    return value
}

/// The strings of a list (separated by U+000A): each as (the offset of its first byte, its end), in order.
private func forEachString(_ list: UnsafeRawPointer, _ count: Int, _ body: (Int, Int) -> Void) {
    var start = 0
    for at in 0...count where at == count || list.load(fromByteOffset: at, as: UInt8.self) == 0x0A {
        if at > start { body(start, at) }
        start = at + 1
    }
}

/// The number of code points of the UTF-8 bytes from `start` to `end`.
private func codePoints(_ list: UnsafeRawPointer, _ start: Int, _ end: Int) -> Int {
    var count = 0
    for at in start..<end where list.load(fromByteOffset: at, as: UInt8.self) & 0xC0 != 0x80 { count += 1 }
    return count
}

/// True when the first `length` code points of the string (bytes `start` to `end`) are the text's from `at`.
private func matches(_ text: UnsafePointer<UInt32>, _ at: Int, _ length: Int, _ list: UnsafeRawPointer, _ start: Int, _ end: Int) -> Bool {
    var byte = start
    for k in 0..<length {
        guard byte < end, text[at + k] == decode(list, &byte) else { return false }
    }
    return true
}

/// SimpleFilteredSentenceBreakIterator::breakExceptionAt of ICU4C: true when the sentence boundary at `offset` (in code
/// points) comes after an abbreviation of the lists. Backwards from the boundary (after one space before it, if there is
/// one), the longest string of the backwards list that the text ends with: "M", an exception; "P" (the "Ph." of
/// "Ph.D."), the forwards list decides from its start, as ICU4C's UCharsTrie walk does: one code point at a time, the
/// text goes on while some string goes on, and it is an exception unless the last code point read matched nothing (a
/// string of the list ended there, or the text ended inside one).
func sentenceAbbreviationException(_ text: UnsafePointer<UInt32>, _ count: Int, _ offset: Int, _ lists: UnsafeRawPointer) -> Bool {
    // The value of the data: a 16-bit length, the backwards list, U+0000, the forwards list.
    let total = Int(UInt16(littleEndian: lists.loadUnaligned(as: UInt16.self)))
    let backward = lists + 2
    var backwardCount = 0
    while backward.load(fromByteOffset: backwardCount, as: UInt8.self) != 0 { backwardCount += 1 }
    let forward = backward + backwardCount + 1, forwardCount = total - backwardCount - 1
    // utext_previous32: a space before the boundary is skipped.
    let end = text[offset - 1] == 0x20 ? offset - 1 : offset
    var best = -1, bestFlag: UInt8 = 0
    forEachString(backward, backwardCount) { start, stop in
        let length = codePoints(backward, start + 1, stop)
        guard length > best, length <= end, matches(text, end - length, length, backward, start + 1, stop) else { return }
        best = length
        bestFlag = backward.load(fromByteOffset: start, as: UInt8.self)
    }
    if best < 0 { return false }
    if bestFlag == UInt8(ascii: "M") { return true }
    guard bestFlag == UInt8(ascii: "P"), forwardCount > 0 else { return false }
    // ICU4C's walk starts at USTRINGTRIE_INTERMEDIATE_VALUE and ends with USTRINGTRIE_MATCHES of its last result: any
    // result but no match. So a text that ends inside a longer string of the list ("... a Ph.D" for "Ph.D.") is an
    // exception too (the code review of 2026-12-02; ICU4C 80: "He is a Ph.D" has no break after "Ph.").
    let from = end - best
    var read = 0, matched = true
    while from + read < count {
        read += 1
        var value = false, next = false
        forEachString(forward, forwardCount) { start, stop in
            let length = codePoints(forward, start, stop)
            guard length >= read, matches(text, from, read, forward, start, stop) else { return }
            if length == read { value = true } else { next = true }
        }
        matched = value || next
        if !next { break }
    }
    return matched
}
