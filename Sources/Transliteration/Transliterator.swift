// Transliteration (decision 142): ICU4C 80's Transliterator, with its rules from ICU4C's data (CLDR's transforms), its
// identifiers, compounds, filters, inverses, and its built-in transliterators. The API was a draft of the unattended
// run, reviewed with the user on 2026-11-23: errors with an index in the caller's rules (decision 159).

import Core
import UnicodeProperties
import UnicodePropertyNames
import UnicodePropertySource
import CharacterNameRegistry
import UnicodeSets
import Normalization
import CaseMapping
import Segmentation
internal import Synchronization

extension TransliterationData: @unchecked @retroactive Sendable {}

/// The engine of a data and a transliterator of it.
final class TransliteratorState: @unchecked Sendable {
    let engine: Engine
    let instance: Instance

    init(_ engine: Engine, _ instance: Instance) { (self.engine, self.instance) = (engine, instance) }
}

private let engines = Mutex<[Int: Engine]>([:])

extension TransliterationData {
    /// The engine of this data with these properties, made once.
    func engine(_ properties: PropertySource) -> Engine {
        engines.withLock { cache in
            let key = Int(bitPattern: rules)
            if let engine = cache[key] { return engine }
            let canonical = CanonicalNormalization(table: self.canonical, locales: locales)
            let compatibility = CompatibilityNormalization(canonical: self.canonical, compat: compat, locales: locales)
            let engine = Engine(rules: rules, locales: locales, properties: properties, nfc: canonical.composingNormalizer(),
                                nfkc: compatibility.composingNormalizer(), nfd: canonical.decomposingNormalizer(),
                                nfkd: compatibility.decomposingNormalizer(), caseMapper: CaseMapData(table: casemap, locales: locales).caseMapper(),
                                titlecaseMapper: TitleCaseMapData(casemap: casemap, title: title, locales: locales).titlecaseMapper(),
                                words: WordSegmentation(table: word, dictionaries: dictionaries, locales: locales).segmenter(inLocaleIdentifier: "en"))
            cache[key] = engine
            return engine
        }
    }
}

/// A transliterator (ICU4C's Transliterator): changes text from one script or form to another, by an identifier such as
/// "Greek-Latin", "Any-Latin; Latin-ASCII", "[:Lu:] Lower", "NFD; [:Nonspacing Mark:] Remove; NFC", or by rules.
public struct Transliterator: Sendable {
    let state: TransliteratorState

    // Decision 144.
    /// The transliterator of an identifier, from this data. The rules of the data read their property sets from the data
    ///; `properties` serves the few properties that some transliterators read (the script for Any-,
    /// Cased and Case_Ignorable for Lower and Title) and the rules that an app makes at run time.
    public init(_ identifier: String, direction: TransliterationDirection = .forward, data: TransliterationData,
                properties: PropertySource) throws {
        let engine = data.engine(properties)
        do {
            state = TransliteratorState(engine, try engine.createInstance(identifier, direction))
        } catch let failure as TransliterationFailure {
            throw failure.error(in: nil)
        }
    }

    /// A transliterator of rules (ICU4C's createFromRules), with an identifier of its own.
    public init(rules: String, identifier: String = "", direction: TransliterationDirection = .forward, data: TransliterationData,
                properties: PropertySource) throws {
        let engine = data.engine(properties)
        do {
            state = TransliteratorState(engine, try engine.createFromRules(identifier, rules, direction))
        } catch let failure as TransliterationFailure {
            throw failure.error(in: rules)
        }
    }

    /// The canonical identifier ("Any-Latin;Latin-ASCII").
    public var identifier: String { state.instance.id }

    /// The text transliterated.
    public func transliterate(_ text: String) -> String {
        var values = Chars.codePoints(text)
        state.instance.transliterate(&values)
        return Chars.string(values)
    }

    /// The inverse: the transliterator of the same identifier in the other direction (ICU4C's createInverse).
    public func inverse() throws -> Transliterator {
        do {
            return Transliterator(state: TransliteratorState(state.engine, try state.engine.createInstance(state.instance.id, .reverse)))
        } catch let failure as TransliterationFailure {
            throw failure.error(in: nil)
        }
    }

    init(state: TransliteratorState) { self.state = state }

    /// Makes the transliterators of every script that an Any transliterator in it can reach (for the trace of data).
    package func loadAllScripts() {
        func visit(_ instance: Instance) {
            if let any = instance.body as? AnyScript { for script in 0..<220 { _ = any.transliterator(script) } }
            if let compound = instance.body as? Compound { compound.parts.forEach(visit) }
        }
        visit(state.instance)
    }
}

extension Transliterator {
    // Decision 147.
    /// The transliterators of identifiers, joined as a compound (ICU4C's "A;B"), from this data: the entry of the typed
    /// identifiers, which the data tool tells apart from identifiers made of strings at run time. Not public (the code
    /// review of 2026-11-29): an app that called it with strings made at run time got no transliterators from the data
    /// tool; strings go to `init(_:direction:data:properties:)` ("A;B" for a compound).
    @usableFromInline
    package init(identifiers: [String], direction: TransliterationDirection = .forward, data: TransliterationData,
                properties: PropertySource) throws {
        try self.init(identifiers.joined(separator: ";"), direction: direction, data: data, properties: properties)
    }

    // Decision 147.
    /// The transliterator of a typed identifier (`Transliterator(.greekLatin)`), from the app's data: the data tool sees
    /// which transliterators the app names and ships only those, with no configuration.
    @_alwaysEmitIntoClient
    public init(_ identifier: TransliteratorIdentifier, direction: TransliterationDirection = .forward) throws {
        try self.init(identifiers: [String(cString: identifier.identifier)], direction: direction, data: TransliterationData.tables,
                      properties: PropertySource.shipped)
    }

    /// A compound of typed identifiers (`Transliterator([.anyLatin, .latinASCII])`), from the app's data.
    @_alwaysEmitIntoClient
    public init(_ identifiers: [TransliteratorIdentifier], direction: TransliterationDirection = .forward) throws {
        try self.init(identifiers: identifiers.map { String(cString: $0.identifier) }, direction: direction, data: TransliterationData.tables,
                      properties: PropertySource.shipped)
    }

    /// The transliterator of an identifier, from the app's data.
    @_alwaysEmitIntoClient
    public init(_ identifier: String, direction: TransliterationDirection = .forward) throws {
        try self.init(identifier, direction: direction, data: TransliterationData.tables, properties: PropertySource.shipped)
    }

    /// A transliterator of rules, from the app's data.
    @_alwaysEmitIntoClient
    public init(rules: String, identifier: String = "", direction: TransliterationDirection = .forward) throws {
        try self.init(rules: rules, identifier: identifier, direction: direction, data: TransliterationData.tables, properties: PropertySource.shipped)
    }
}
