// Title case of a whole text (overnight T8, decision 205): ICU4C's u_strToTitle with no break iterator, which takes the
// word boundaries of the locale. A module of its own on CaseMapping and Segmentation, so that neither depends on the
// other: an app with case mapping alone links no segmentation, and one with segmentation alone no case mapping. All
// inlined into the app.

import CaseMapping
import Core
import Segmentation

extension TitlecaseMapper {
    /// The text in title case, word by word: the first letter of each word of the locale (as `WordSegmenter` finds them)
    /// in title case, the rest in lower case, by the rules of the language ("ijssel" is "IJssel" in Dutch). ICU4C's
    /// u_strToTitle with no break iterator.
    @_alwaysEmitIntoClient
    public func titlecase(_ text: String, locale: LocaleIdentifier, leadingAdjustment: LeadingAdjustment = .auto,
                          trailingCase: TrailingCase = .lower) -> String {
        titlecase(text, boundaries: WordSegmenter(locale: locale).segment(text), locale: String(cString: locale.identifier),
                  leadingAdjustment: leadingAdjustment, trailingCase: trailingCase)
    }

    /// The same for a locale that is known only at run time (an identifier such as "nl-BE"); see
    /// `titlecase(_:locale:leadingAdjustment:trailingCase:)`.
    @_alwaysEmitIntoClient
    public func titlecase(_ text: String, locale: String, leadingAdjustment: LeadingAdjustment = .auto,
                          trailingCase: TrailingCase = .lower) -> String {
        titlecase(text, boundaries: WordSegmenter(locale: locale).segment(text), locale: locale,
                  leadingAdjustment: leadingAdjustment, trailingCase: trailingCase)
    }
}
