// The gender of a list of persons (decision 138), as ICU4C's GenderInfo (ugender_getListGender): in a language where a
// list of a man and a woman is masculine (maleTaints: French, Spanish, ...), only female if all are female (mixedNeutral:
// Greek, Icelandic), or always other (neutral: English, German, ...). The data is CLDR's genderList (the kind gender). The
// API was a draft of the unattended run, reviewed with the user on 2026-11-23: the module Genders (a type may not have
// the name of its module) and the type ListGender (decision 156).

import Core

extension GenderData: @unchecked @retroactive Sendable {}

/// The gender of a person, or of a list (ICU4C's UGender).
public enum Gender: Int, Sendable, Hashable {
    /// Male.
    case male = 0
    /// Female.
    case female
    /// Neither, mixed, or not known.
    case other
}

/// The rule of a language for the gender of a list of persons (ICU4C's GenderInfo).
public struct ListGender: Sendable, Hashable {
    /// A language's rule (CLDR's genderList) for a list of more than one; a list of one has that person's gender.
    public enum Style: Sendable, Hashable {
        /// Always `.other` (English, German).
        case neutral
        /// Only women: `.female`; only men: `.male`; any other list: `.other` (Greek, Icelandic).
        case mixedNeutral
        /// Only women: `.female`; any other list: `.male` (French, Spanish).
        case maleTaints
    }

    /// The language's rule.
    public let style: Style

    /// The rule given directly, without data.
    public init(style: Style) { self.style = style }

    /// The gender of a list of persons of these genders (ICU4C's getListGender).
    public func gender(of genders: [Gender]) -> Gender {
        if genders.isEmpty { return .other }
        if genders.count == 1 { return genders[0] }
        switch style {
        case .neutral:
            return .other
        case .mixedNeutral:
            var hasFemale = false, hasMale = false
            for gender in genders {
                switch gender {
                case .other: return .other
                case .female:
                    if hasMale { return .other }
                    hasFemale = true
                case .male:
                    if hasFemale { return .other }
                    hasMale = true
                }
            }
            return hasMale ? .male : .female
        case .maleTaints:
            return genders.allSatisfy { $0 == .female } ? .female : .male
        }
    }
}

extension GenderData {
    /// The rule of a locale that the code names.
    @usableFromInline
    package func listGender(in locale: LocaleIdentifier) -> ListGender { listGender(String(cString: locale.identifier)) }

    /// The rule of a locale that is known only at run time.
    @usableFromInline
    package func listGender(inLocaleIdentifier identifier: String) -> ListGender { listGender(identifier) }

    /// The locale and its truncations, as ICU4C's GenderInfo::loadInstance; neutral when none has a rule.
    func listGender(_ locale: String) -> ListGender {
        let table = TableReader(table: self.table, locales: self.locales, kind: 37, name: "gender")
        var candidate = LocaleKeywords(LocaleStart(table: table, kind: "gender", identifier: locale).requested).base
        while true {
            if let index = table.locales.locale(candidate.utf8), let reference = table.reference(locale: index, key: 0) {
                switch table.string(reference) {
                case "1": return ListGender(style: .mixedNeutral)
                case "2": return ListGender(style: .maleTaints)
                default: return ListGender(style: .neutral)
                }
            }
            guard let dash = candidate.lastIndex(of: "-") else { return ListGender(style: .neutral) }
            candidate = String(candidate[..<dash])
        }
    }
}

// One form of each initializer (decision 112).

extension ListGender {
    /// The rule of a locale that the code names (`.de`): the data tool gives the app that locale's data.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier) { self = GenderData.table.listGender(in: locale) }

    /// The rule of a locale that is known only at run time (an identifier such as "de-AT").
    @_alwaysEmitIntoClient
    public init(locale: String) { self = GenderData.table.listGender(inLocaleIdentifier: locale) }
}
