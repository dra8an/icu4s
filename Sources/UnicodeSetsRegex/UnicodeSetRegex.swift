// A UnicodeSet as a component of Swift's Regex (decision 178; question 10: the bridge, not a port of ICU4C's regex
// engine): ICU's set syntax and every property inside a Swift regex,
//
//     let greek = try UnicodeSet(pattern: "[[:Greek:]&[:Letter:]]")
//     let word = Regex { OneOrMore(greek) }
//
// The set matches as ICU4C's regular expressions match a set, by code points: the longest string of the set that starts
// at the position, else one code point that the set contains (so a set can match a base letter and leave its combining
// mark, which Swift's own character classes, by grapheme clusters, do not). A module of its own: the conformance is
// public, and an app that only uses sets does not carry it (decision 175).

import Core
import UnicodeSets

@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
extension UnicodeSet: CustomConsumingRegexComponent {
    /// The text that the set matched.
    public typealias RegexOutput = Substring

    /// The match of the set at a position, as ICU4C's regular expressions match a set: the longest string of the set that
    /// starts there, else one code point that the set contains; nil when neither. The regex engine calls it.
    public func consuming(_ input: String, startingAt index: String.Index, in bounds: Range<String.Index>) throws
        -> (upperBound: String.Index, output: Substring)? {
        guard index < bounds.upperBound else { return nil }
        let scalars = input.unicodeScalars
        // The longest string of the set that starts here (ICU4C: strings before code points, the longest first).
        var best: String.Index? = nil
        for string in multiCodePointStrings {
            var at = index, matched = true
            for scalar in string.unicodeScalars {
                guard at < bounds.upperBound, scalars[at] == scalar else { matched = false; break }
                at = scalars.index(after: at)
            }
            if matched, best.map({ at > $0 }) ?? true { best = at }
        }
        if let best { return (best, input[index..<best]) }
        guard contains(scalars[index]) else { return nil }
        let next = scalars.index(after: index)
        return (next, input[index..<next])
    }
}
