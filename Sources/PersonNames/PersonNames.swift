// Person names (overnight T9, decision 207): CLDR's personNames, formatted as ICU4J's PersonNameFormatter does
// (com.ibm.icu.impl.personname: PersonNameFormatterImpl, PersonNamePattern, FieldModifierImpl; and SimplePersonName for
// the fields with modifiers). ICU4C has none; the bar is CLDR's own test data (common/testData/personNameTest).
//
// The data is the kind names/person (DataBuild/kind_person_names.py), with the Script property, case mapping and the
// word rules of the locale, all from the app's data (the C value PersonNameData).

import CaseMapping
import CData
import Core
import PropertyTables
import Segmentation

/// A person's name: its fields as plain strings, and the locale of the name. ICU4J's SimplePersonName.
public struct PersonName: Sendable, Hashable {
    /// The order the name itself asks for (ICU4J's PersonName.PreferredOrder).
    public enum PreferredOrder: Sendable, Hashable {
        /// As the name's locale has it.
        case `default`
        /// The given name first.
        case givenFirst
        /// The surname first.
        case surnameFirst
    }

    /// A title or honorific ("Dr.").
    public var title: String?
    /// The given name.
    public var given: String?
    /// The given name for informal use ("Bob" for "Robert"); without it, `given`.
    public var givenInformal: String?
    /// Other given names.
    public var given2: String?
    /// The surname (family name); without it, `surnamePrefix` and `surnameCore` with a space between them.
    public var surname: String?
    /// The part of the surname before its core ("van der" of "van der Poel").
    public var surnamePrefix: String?
    /// The core of the surname ("Poel" of "van der Poel").
    public var surnameCore: String?
    /// A second surname.
    public var surname2: String?
    /// A generation ("Jr.", "III").
    public var generation: String?
    /// Credentials ("M.D.").
    public var credentials: String?
    /// The locale of the name ("de", "ja-JP"); without it, the script of the name decides.
    public var locale: String?
    /// The order the name asks for.
    public var preferredOrder: PreferredOrder

    /// A name of these fields.
    public init(title: String? = nil, given: String? = nil, givenInformal: String? = nil, given2: String? = nil, surname: String? = nil,
                surnamePrefix: String? = nil, surnameCore: String? = nil, surname2: String? = nil, generation: String? = nil,
                credentials: String? = nil, locale: String? = nil, preferredOrder: PreferredOrder = .default) {
        self.title = title
        self.given = given
        self.givenInformal = givenInformal
        self.given2 = given2
        self.surname = surname
        self.surnamePrefix = surnamePrefix
        self.surnameCore = surnameCore
        self.surname2 = surname2
        self.generation = generation
        self.credentials = credentials
        self.locale = locale
        self.preferredOrder = preferredOrder
    }
}

/// Formats person names by the patterns of a locale (CLDR's personNames). ICU4J's PersonNameFormatter.
public struct PersonNameFormatter: Sendable {
    /// How much of the name (ICU4J's Length).
    public enum Length: Sendable, Hashable {
        /// The locale's default.
        case `default`
        /// All of the name.
        case long
        /// The usual parts.
        case medium
        /// Fewer parts, initials.
        case short
    }

    /// What the name is for (ICU4J's Usage).
    public enum Usage: Sendable, Hashable {
        /// Speaking of the person.
        case referring
        /// Speaking to the person.
        case addressing
        /// The initials of the name, as on a monogram.
        case monogram
    }

    /// How formal (ICU4J's Formality).
    public enum Formality: Sendable, Hashable {
        /// The locale's default.
        case `default`
        /// Formal.
        case formal
        /// Informal.
        case informal
    }

    /// The order of the parts (ICU4J's DisplayOrder).
    public enum DisplayOrder: Sendable, Hashable {
        /// As the name asks, else as its locale has it.
        case `default`
        /// The given name first, whatever the name's locale.
        case givenFirst
        /// The surname first, whatever the name's locale.
        case surnameFirst
        /// For a sorted list ("Falke, Iris").
        case sorting
    }

    let state: PersonNameFormatterState

    @usableFromInline
    package init(data: PersonNameData, inLocaleIdentifier locale: String, length: Length, usage: Usage, formality: Formality, displayOrder: DisplayOrder,
                 surnameAllCaps: Bool) {
        state = PersonNameFormatterState(data: data, locale: NameLocale(locale), length: length, usage: usage, formality: formality,
                                         displayOrder: displayOrder, surnameAllCaps: surnameAllCaps)
    }

    /// The name formatted.
    public func format(_ name: PersonName) -> String { state.format(Fields(name)) }
}

extension PersonNameFormatter {
    /// A formatter for a locale ("de", "ja-JP"): the patterns of its length, usage and formality. With `surnameAllCaps`,
    /// the surname in capitals, as in some lists.
    @_alwaysEmitIntoClient
    public init(locale: String, length: Length = .default, usage: Usage = .referring, formality: Formality = .default,
                displayOrder: DisplayOrder = .default, surnameAllCaps: Bool = false) {
        self.init(data: PersonNameData.tables, inLocaleIdentifier: locale, length: length, usage: usage, formality: formality, displayOrder: displayOrder,
                  surnameAllCaps: surnameAllCaps)
    }

    /// A formatter for a locale that the code names (`.de`); see `init(locale:length:usage:formality:displayOrder:surnameAllCaps:)`.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier, length: Length = .default, usage: Usage = .referring, formality: Formality = .default,
                displayOrder: DisplayOrder = .default, surnameAllCaps: Bool = false) {
        self.init(data: PersonNameData.tables, inLocaleIdentifier: String(cString: locale.identifier), length: length, usage: usage, formality: formality,
                  displayOrder: displayOrder, surnameAllCaps: surnameAllCaps)
    }
}

extension PersonNameData: @unchecked @retroactive Sendable {}

/// A locale as ICU4J's java.util.Locale has it here: a language, a script and a region ("" when there is none).
struct NameLocale: Equatable {
    var language: String
    var script: String
    var region: String

    init(language: String, script: String = "", region: String = "") { (self.language, self.script, self.region) = (language, script, region) }

    /// "de", "ja-JP", "kk_Arab", "sr-Latn-ME"; a variant or an extension is left out.
    init(_ identifier: String) {
        let parts = identifier.split(whereSeparator: { $0 == "-" || $0 == "_" }).map(String.init)
        language = parts.first.map { $0.lowercased() } ?? ""
        if language == "root" || language == "und" { language = "" }
        script = ""
        region = ""
        for part in parts.dropFirst() {
            if part.count == 1 { break }
            if part.count == 4, script.isEmpty, region.isEmpty, part.allSatisfy(\.isLetter) {
                script = part.prefix(1).uppercased() + part.dropFirst().lowercased()
            } else if (part.count == 2 && part.allSatisfy(\.isLetter)) || (part.count == 3 && part.allSatisfy(\.isNumber)), region.isEmpty {
                region = part.uppercased()
            }
        }
    }

    /// The locale in BCP 47 ("ja-JP", "und" for root), for the lookups in the data (decision 214: Core reads BCP 47 only).
    var identifier: String {
        var result = language.isEmpty ? "und" : language
        if !script.isEmpty { result += "-" + script }
        if !region.isEmpty { result += "-" + region }
        return result
    }

    /// ICU's name of the locale ("ja_JP", "und" for root), as the lists of the data write it.
    var name: String {
        var result = language.isEmpty ? "und" : language
        if !script.isEmpty { result += "_" + script }
        if !region.isEmpty { result += "_" + region }
        return result
    }
}

/// The fields of a name, as ICU4J's SimplePersonName has them (field name, "-" and the modifiers: "given-informal").
struct Fields {
    var values: [(key: String, value: String)]
    let locale: NameLocale?
    let preferredOrder: PersonName.PreferredOrder

    init(_ name: PersonName) {
        var values: [(key: String, value: String)] = []
        func add(_ key: String, _ value: String?) { if let value { values.append((key, value)) } }
        add("title", name.title); add("given", name.given); add("given-informal", name.givenInformal); add("given2", name.given2)
        add("surname-prefix", name.surnamePrefix); add("surname-core", name.surnameCore); add("surname2", name.surname2)
        add("generation", name.generation); add("credentials", name.credentials)
        // SimplePersonName.Builder.build: a surname of its prefix and core when there is none.
        if let surname = name.surname {
            values.append(("surname", surname))
        } else if let prefix = name.surnamePrefix, let core = name.surnameCore {
            values.append(("surname", prefix + " " + core))
        } else if let one = name.surnamePrefix ?? name.surnameCore {
            values.append(("surname", one))
        }
        self.values = values
        locale = name.locale.map(NameLocale.init)
        preferredOrder = name.preferredOrder
    }

    init(values: [(key: String, value: String)], locale: NameLocale?, preferredOrder: PersonName.PreferredOrder) {
        (self.values, self.locale, self.preferredOrder) = (values, locale, preferredOrder)
    }

    func value(_ key: String) -> String? { values.first { $0.key == key }?.value }

    /// SimplePersonName.getFieldValue: the value of a field for the modifiers, which loses those the value already has.
    func value(_ field: String, _ modifiers: inout [String]) -> String? {
        if let exact = value(([field] + modifiers.sorted()).joined(separator: "-")) {
            modifiers.removeAll()
            return exact
        }
        guard let plain = value(field) else { return nil }
        if modifiers.count == 1 { return plain }
        var winning = field, score = 0
        for (key, _) in values where key.hasPrefix(field) {
            let own = key.split(separator: "-").dropFirst().map(String.init)
            guard own.allSatisfy(modifiers.contains) else { continue }
            if own.count > score || (own.count == score && key < winning) { (winning, score) = (key, own.count) }
        }
        let own = winning.split(separator: "-").dropFirst().map(String.init)
        modifiers.removeAll { own.contains($0) }
        return value(winning)
    }

    /// PersonNamePattern.GivenToSurnamePersonName: the given name as the surname, and no given name.
    var givenAsSurname: Fields {
        var moved: [(key: String, value: String)] = []
        for (key, value) in values {
            if key.hasPrefix("surname") && !key.hasPrefix("surname2") { continue }
            if key == "given" || key.hasPrefix("given-") { moved.append(("surname" + key.dropFirst(5), value)) } else { moved.append((key, value)) }
        }
        return Fields(values: moved, locale: locale, preferredOrder: preferredOrder)
    }
}

/// The read-only state of a formatter: the data, the locale and the options (ICU4J's PersonNameFormatterImpl).
final class PersonNameFormatterState: @unchecked Sendable {
    let data: PersonNameData
    let locale: NameLocale
    let length: PersonNameFormatter.Length
    let usage: PersonNameFormatter.Usage
    let formality: PersonNameFormatter.Formality
    let displayOrder: PersonNameFormatter.DisplayOrder
    let surnameAllCaps: Bool
    let reader: TableReader
    let start: Int?
    let caseMapper: CaseMapper
    let titlecaseMapper: TitlecaseMapper
    let words: WordSegmenter
    let graphemes: GraphemeClusterSegmenter
    let script: CodePointValues

    init(data: PersonNameData, locale: NameLocale, length: PersonNameFormatter.Length, usage: PersonNameFormatter.Usage,
         formality: PersonNameFormatter.Formality, displayOrder: PersonNameFormatter.DisplayOrder, surnameAllCaps: Bool) {
        self.data = data
        self.locale = locale
        self.length = length
        self.formality = formality
        self.surnameAllCaps = surnameAllCaps
        // As given: ICU4J's constructor sets its fields first, and a monogram (the default order's patterns) and sorting
        // (referring) change only which patterns it reads.
        self.usage = usage
        self.displayOrder = displayOrder
        reader = TableReader(table: data.names, locales: data.locales, kind: 57, name: "names/person")
        start = LocaleStart(table: reader, kind: "names/person", identifier: locale.identifier).start
        caseMapper = CaseMapData(table: data.casemap, locales: data.locales).caseMapper()
        titlecaseMapper = TitleCaseMapData(casemap: data.casemap, title: data.title, locales: data.locales).titlecaseMapper()
        words = WordSegmentation(table: data.word, dictionaries: data.dictionaries, locales: data.locales).segmenter(inLocaleIdentifier: locale.identifier)
        graphemes = GraphemeSegmentation(table: data.grapheme, locales: data.locales).segmenter()
        script = CodePointValues(data.script, data.locales, kind: 186, name: "properties/sc")
    }

    /// getFirstGrapheme: the first grapheme cluster of a text, by ICU4C's rules (Khmer and Burmese clusters too).
    func firstGrapheme(_ text: String) -> String {
        let boundaries = graphemes.segment(text)
        return boundaries.count > 1 ? String(text[boundaries[0]..<boundaries[1]]) : ""
    }

    func with(locale: NameLocale) -> PersonNameFormatterState {
        PersonNameFormatterState(data: data, locale: locale, length: length, usage: usage, formality: formality, displayOrder: displayOrder,
                                 surnameAllCaps: surnameAllCaps)
    }

    /// A value of the locale's data, with fallback along its chain.
    func text(_ key: Int) -> String? { reader.find(from: start, key: key).map { reader.string($0.reference) } }

    /// A value of root.
    func rootText(_ key: Int) -> String {
        guard let root = reader.locales.locale("und".utf8), let reference = reader.reference(locale: root, key: key) else { return "" }
        return reader.string(reference)
    }

    // MARK: Formatting (PersonNameFormatterImpl.formatToString)

    func format(_ name: Fields, depth: Int = 0) -> String {
        let nameScript = self.nameScript(name)
        let nameLocale = newLocale(name.locale, nameScript, nil)
        if depth == 0 && !scriptMatches(nameScript, locale) {
            let other = formattingLocaleExists(nameLocale) ? nameLocale : newLocale(nil, nameScript, nameLocale.region)
            return with(locale: other).format(name, depth: 1)
        }
        let lengthValue = length == .long ? 0 : length == .medium ? 1 : length == .short ? 2 : lengthIndex(text(3))
        let formalityValue = formality == .formal ? 0 : formality == .informal ? 1 : (text(2) == "informal" ? 1 : 0)
        // A monogram reads the patterns of the orders; sorting (but for a monogram) the sorting patterns of referring.
        let sortingPatterns = usage != .monogram && displayOrder == .sorting
        let usageValue = usage == .monogram ? 2 : sortingPatterns || usage == .referring ? 0 : 1
        func patterns(_ order: Int) -> [Pattern] {
            // Each alt on its own (alt 0, then alt="1"), with root's aliases: the target patterns, again from the first
            // locale (ICU's resource aliases).
            var found: [Pattern] = []
            for alt in 0..<2 {
                var index = 18 * order + 6 * lengthValue + 2 * usageValue + formalityValue
                for _ in 0..<8 where text(16 + 54 * alt + index) == nil {
                    guard let target = Int(rootText(200 + index)) else { break }
                    index = target
                }
                if let pattern = text(16 + 54 * alt + index) { found.append(Pattern(pattern, self)) }
            }
            return found
        }
        let result: String
        if sortingPatterns {
            result = best(patterns(2), name).format(name)
        } else {
            result = best(patterns(isGivenFirst(name) ? 0 : 1), name).format(name)
        }
        let native = text(4) ?? " ", foreign = text(5) ?? " "
        if native != " " || foreign != " " {
            return result.replacing(" ", with: localesMatch(nameLocale, locale) ? native : foreign)
        }
        return result
    }

    func lengthIndex(_ name: String?) -> Int { name == "long" ? 0 : name == "short" ? 2 : 1 }

    /// getBestPattern: the most fields with a value, then the fewest without.
    func best(_ patterns: [Pattern], _ name: Fields) -> Pattern {
        if patterns.count == 1 { return patterns[0] }
        var bestPattern = patterns[0], most = 0, fewest = Int.max
        for pattern in patterns {
            let populated = pattern.populatedFields(name), empty = pattern.emptyFields(name)
            if populated > most {
                (most, fewest, bestPattern) = (populated, empty, pattern)
            } else if populated == most && empty < fewest {
                (fewest, bestPattern) = (empty, pattern)
            }
        }
        return bestPattern
    }

    /// nameIsGnFirst: the order of the display order, the name, or the name's locale in the lists of the data.
    func isGivenFirst(_ name: Fields) -> Bool {
        if displayOrder == .givenFirst { return true }
        if displayOrder == .surnameFirst { return false }
        if name.preferredOrder == .givenFirst { return true }
        if name.preferredOrder == .surnameFirst { return false }
        var nameLocale = name.locale ?? newLocale(nil, nameScript(name), nil)
        // Hani, Hira, Kana: the locale without its script (ICU4J maximizes it again, which gives the same answer here).
        if ["Hani", "Hira", "Kana"].contains(nameLocale.script) { nameLocale.script = "" }
        let givenFirst = Set((text(0) ?? "").split(separator: " ").map(String.init))
        let surnameFirst = Set((text(1) ?? "").split(separator: " ").map(String.init))
        var current = nameLocale.name
        let language = nameLocale.language.isEmpty ? "und" : nameLocale.language
        while true {
            if givenFirst.contains(current) { return true }
            if surnameFirst.contains(current) { return false }
            let und = current.hasPrefix(language) ? "und" + current.dropFirst(language.count) : current
            if givenFirst.contains(und) { return true }
            if surnameFirst.contains(und) { return false }
            guard let cut = current.lastIndex(of: "_") else { return true }
            current = String(current[..<cut])
        }
    }

    // MARK: Scripts and locales

    /// getNameScript: the script of the first character of the given name, then the surname, that has one.
    func nameScript(_ name: Fields) -> String {
        let text = (name.value("given") ?? "") + (name.value("surname") ?? "")
        for scalar in text.unicodeScalars {
            let value = Int(script.value(scalar.value))
            if value != 0 && value != 1 && value != 103 { return scriptCode(value) }
        }
        return "Zzzz"
    }

    /// The 4-letter code of a Script value (key 302 of root).
    func scriptCode(_ value: Int) -> String {
        let codes = Array(rootText(302).utf8)
        guard 4 * value + 4 <= codes.count else { return "Zzzz" }
        return String(decoding: codes[(4 * value)..<(4 * value + 4)], as: UTF8.self)
    }

    /// addLikelySubtags(locale).getScript(): the script of the locale, else the likely one (key 300 of root; Latn when it
    /// does not say).
    func likelyScript(_ locale: NameLocale) -> String {
        if !locale.script.isEmpty { return locale.script }
        let language = locale.language.isEmpty ? "und" : locale.language
        let withRegion = locale.region.isEmpty ? nil : language + "_" + locale.region
        var byLanguage: String?
        for line in rootText(300).split(separator: "\n") {
            let words = line.split(separator: " ")
            if let withRegion, words.dropFirst().contains(where: { $0 == withRegion }) { return String(words[0]) }
            if byLanguage == nil, words.dropFirst().contains(where: { $0 == language }) { byLanguage = String(words[0]) }
        }
        return byLanguage ?? "Latn"
    }

    /// addLikelySubtags("und_" + script).getLanguage(): key 301 of root; "en" when it does not say.
    func likelyLanguage(_ script: String) -> String {
        for line in rootText(301).split(separator: "\n") where line.hasPrefix(script + " ") { return String(line.dropFirst(5)) }
        return "en"
    }

    /// UScript.getCode(locale): the scripts of a locale.
    func scripts(_ locale: NameLocale) -> [String] {
        func codes(_ locale: NameLocale) -> [String]? {
            if locale.language == "ja" { return ["Kana", "Hira", "Hani"] }
            if locale.language == "ko" { return ["Hang", "Hani"] }
            if locale.language == "zh" && locale.script == "Hant" { return ["Hani", "Bopo"] }
            if !locale.script.isEmpty { return [locale.script == "Hans" || locale.script == "Hant" ? "Hani" : locale.script] }
            return nil
        }
        if let found = codes(locale) { return found }
        var likely = locale
        likely.script = likelyScript(locale)
        return codes(likely) ?? []
    }

    /// nameScriptMatchesLocale.
    func scriptMatches(_ nameScript: String, _ locale: NameLocale) -> Bool {
        nameScript == "Zzzz" || scripts(locale).contains(nameScript)
    }

    /// newLocaleWithScript: the locale (or the likely language of the script) with the script of the name, or the
    /// locale's own script when that one covers the name's.
    func newLocale(_ old: NameLocale?, _ scriptCode: String, _ region: String?) -> NameLocale {
        if scriptCode == "Zzzz" { return old ?? NameLocale(language: "") }
        var result: NameLocale, working: NameLocale, localeScript: String
        if let old {
            (result, working) = (old, old)
            localeScript = likelyScript(old)
        } else {
            let language = likelyLanguage(scriptCode)
            result = NameLocale(language: language, region: region ?? "")
            working = NameLocale(language: language)
            localeScript = likelyScript(working)
            working.script = localeScript
        }
        var script = scriptCode
        if script != localeScript && scriptMatches(script, working) { script = localeScript }
        result.script = script
        return result
    }

    /// formattingLocaleExists: the data has the locale's language, and its lists of name orders.
    func formattingLocaleExists(_ locale: NameLocale) -> Bool {
        let start = LocaleStart(table: reader, kind: "names/person", identifier: locale.identifier).start
        for key in [0, 1] {
            if let found = reader.find(from: start, key: key), NameLocale(reader.locales.name(found.locale)).language == locale.language { return true }
        }
        return false
    }

    /// localesMatch: the same language (Japanese and Chinese count as one).
    func localesMatch(_ name: NameLocale, _ formatter: NameLocale) -> Bool {
        if name.language == formatter.language { return true }
        return ["ja", "zh"].contains(name.language) && ["ja", "zh"].contains(formatter.language)
    }
}

/// Java's Character.isWhitespace of a code point.
func isJavaWhitespace(_ scalar: Unicode.Scalar) -> Bool {
    switch scalar.value {
    case 0x09...0x0D, 0x1C...0x1F: return true
    case 0xA0, 0x2007, 0x202F: return false
    default:
        switch scalar.properties.generalCategory {
        case .spaceSeparator, .lineSeparator, .paragraphSeparator: return true
        default: return false
        }
    }
}

/// A name pattern ("{title} {given} {surname}"): its literal texts and its fields with their modifiers.
struct Pattern {
    enum Element {
        case literal(String)
        case field(String, [String])
    }

    let elements: [Element]
    let state: PersonNameFormatterState

    init(_ text: String, _ state: PersonNameFormatterState) {
        var elements: [Element] = [], working = "", inField = false, escaped = false
        for character in text {
            if escaped { working.append(character); escaped = false; continue }
            switch character {
            case "\\": escaped = true
            case "{":
                if !working.isEmpty { elements.append(.literal(working)); working = "" }
                inField = true
            case "}" where inField:
                var parts = working.split(separator: "-").map(String.init)
                let field = parts.removeFirst()
                if field == "surname" && state.surnameAllCaps { parts.append("allCaps") }
                elements.append(.field(field, parts))
                working = ""
                inField = false
            default: working.append(character)
            }
        }
        if !working.isEmpty { elements.append(.literal(working)) }
        self.elements = elements
        self.state = state
    }

    func formatField(_ field: String, _ modifiers: [String], _ name: Fields) -> String? {
        var remaining = modifiers
        guard var result = name.value(field, &remaining) else { return nil }
        for modifier in modifiers where remaining.contains(modifier) {
            switch modifier {
            case "prefix": result = ""
            case "allCaps": result = state.caseMapper.uppercase(result, locale: state.locale.identifier)
            case "initialCap": result = state.titlecaseMapper.titlecaseSegment(result, locale: state.locale.identifier, trailingCase: .unchanged)
            case "initial": result = initials(result, retainPunctuation: modifiers.contains("retain"))
            case "monogram": result = state.firstGrapheme(result)
            default: break   // informal, core, retain, genitive, vocative
            }
        }
        return result
    }

    func populatedFields(_ name: Fields) -> Int {
        elements.reduce(0) { count, element in
            if case let .field(field, modifiers) = element, let text = formatField(field, modifiers, name), !text.isEmpty { return count + 1 }
            return count
        }
    }

    func emptyFields(_ name: Fields) -> Int {
        elements.reduce(0) { count, element in
            if case let .field(field, modifiers) = element, (formatField(field, modifiers, name) ?? "").isEmpty { return count + 1 }
            return count
        }
    }

    /// PersonNamePattern.format: the literal text between two fields is dropped with an empty field, and the texts
    /// around an empty field in the middle are joined (coalesce).
    func format(_ original: Fields) -> String {
        var name = original
        // hackNameForEmptyFields: no surname, and no given name in the pattern but as an initial: the given name is the
        // surname.
        if original.value("surname") == nil {
            let hasGiven = elements.contains { if case let .field(field, modifiers) = $0 { return field == "given" && !modifiers.contains("initial") }; return false }
            if !hasGiven { name = original.givenAsSurname }
        }
        var result = "", textBefore = "", textAfter = ""
        var seenLeadingField = false, seenEmptyLeadingField = false, seenEmptyField = false
        for element in elements {
            switch element {
            case let .literal(text):
                if seenEmptyLeadingField {
                } else if seenEmptyField {
                    textAfter += text
                } else {
                    textBefore += text
                }
            case let .field(field, modifiers):
                let text = formatField(field, modifiers, name) ?? ""
                if text.isEmpty {
                    if !seenLeadingField {
                        seenEmptyLeadingField = true
                        textBefore = ""
                    } else {
                        seenEmptyField = true
                        textAfter = ""
                    }
                } else {
                    seenLeadingField = true
                    seenEmptyLeadingField = false
                    if seenEmptyField {
                        result += coalesce(&textBefore, &textAfter)
                        result += text
                        seenEmptyField = false
                    } else {
                        result += textBefore
                        textBefore = ""
                        result += text
                    }
                }
            }
        }
        if !seenEmptyField { result += textBefore }
        return result
    }

    /// PersonNamePattern.coalesce (on UTF-16 units, as Java's strings).
    func coalesce(_ first: inout String, _ second: inout String) -> String {
        var s1 = Array(first.unicodeScalars), s2 = Array(second.unicodeScalars)
        if s1.count >= s2.count && Array(s1.suffix(s2.count)) == s2 { s2 = [] }
        var p1 = 0
        while p1 < s1.count && !isJavaWhitespace(s1[p1]) { p1 += 1 }
        var p2 = s2.count - 1
        while p2 >= 0 && !isJavaWhitespace(s2[p2]) { p2 -= 1 }
        if p1 < s1.count { p1 += 1 } else if p2 >= 0 { p2 -= 1 }
        var result = String.UnicodeScalarView()
        result.append(contentsOf: s1[..<p1])
        result.append(contentsOf: s2[(p2 + 1)...])
        s1 = []
        first = ""
        second = ""
        return String(result)
    }

    /// FieldModifierImpl.InitialModifier: the first character of each word in the initial pattern, joined by the
    /// initial sequence pattern (or by the punctuation between them, with retain).
    func initials(_ value: String, retainPunctuation: Bool) -> String {
        let initialPattern = state.text(6) ?? "{0}.", sequencePattern = state.text(7) ?? "{0} {1}"
        func initial(_ text: String) -> String { initialPattern.replacing("{0}", with: text) }
        var result: String?, separator = ""
        let boundaries = state.words.segment(value)
        for (start, end) in zip(boundaries, boundaries.dropFirst()) {
            let word = String(value[start..<end])
            guard let first = word.unicodeScalars.first else { continue }
            // Character.isLetter of the first UTF-16 unit: a letter of the BMP.
            let isLetter = first.value <= 0xFFFF && [.uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter]
                .contains(first.properties.generalCategory)
            if isLetter {
                let current = initial(state.firstGrapheme(word))
                if let previous = result {
                    if retainPunctuation {
                        result = previous + separator + current
                        separator = ""
                    } else {
                        result = sequencePattern.replacing("{0}", with: previous).replacing("{1}", with: current)
                    }
                } else {
                    result = current
                }
            } else if first.value <= 0xFFFF && isJavaWhitespace(first) {
                separator.unicodeScalars.append(first)
            } else {
                separator += word
            }
        }
        return result ?? ""
    }
}
