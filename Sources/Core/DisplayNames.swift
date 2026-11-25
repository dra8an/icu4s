// Region display names: the kind "names/regions". A key is the code of a region.

extension RegionNames: @unchecked @retroactive Sendable {}

/// The names of one kind in one locale.
public struct LocalizedNames: Sendable {
    let table: TableReader
    let start: Int?

    /// The locale that the caller asked for, in canonical form.
    package let requestedLocale: String
    /// The locale of the data that the names start from. It is "und" when the data has nothing for the language.
    package let locale: String

    /// True when the names are the same as the full data gives for the locale that the caller asked for.
    /// False when the data does not have the locale, or when a cut removed a part of its data.
    package let isComplete: Bool

    /// The name of a region, and the locale that the name comes from.
    public func name(for region: String) -> (name: String, locale: String)? {
        guard let code = LocalizedNames.code(of: region), let found = table.find(from: start, key: code) else { return nil }
        let source = table.locales.name(found.locale)
        if Recorder.isOn { Recorder.write("read\tnames/regions\t\(source)\t\(region)") }
        return (table.string(found.reference), source)
    }

    /// The name of a region by its code ("JP": "Japan"), or nil; as `name(for:)` without the locale of the data.
    public subscript(region: String) -> String? { name(for: region)?.name }

    /// "DE" gives 82, "001" gives 677. The same rule as in tools/tables.py.
    static func code(of region: String) -> Int? {
        let bytes = Array(region.utf8)
        if bytes.count == 2 {
            let first = Int(bytes[0] & 0xDF) - 65, second = Int(bytes[1] & 0xDF) - 65
            return (0..<26).contains(first) && (0..<26).contains(second) ? first * 26 + second : nil
        }
        if bytes.count == 3, bytes.allSatisfy({ $0 >= 48 && $0 <= 57 }) {
            return 676 + bytes.reduce(0) { $0 * 10 + Int($1) - 48 }
        }
        return nil
    }
}

extension RegionNames {
    // The 2 public functions below both call `resolve`, which is internal. So the compiler
    // cannot put one of them into the other in the code of an app, and the object files of
    // the app show which of the 2 the app uses. The manifest tool reads that.

    /// The names in a locale that the code names, for example `.de`.
    @usableFromInline
    package func names(in locale: LocaleIdentifier) -> LocalizedNames {
        resolve(String(cString: locale.identifier))
    }

    /// The names in a locale that is known only at run time.
    @usableFromInline
    package func names(inLocaleIdentifier identifier: String) -> LocalizedNames {
        resolve(identifier)
    }

    func resolve(_ identifier: String) -> LocalizedNames {
        let table = TableReader(table: self.table, locales: self.locales, kind: 1, name: "names/regions")
        let place = LocaleStart(table: table, kind: "names/regions", identifier: identifier)
        return LocalizedNames(table: table, start: place.start, requestedLocale: place.requested, locale: place.source, isComplete: place.isComplete)
    }
}

// One form of each initializer (decision 112 (a); overnight H3 (D), 2026-11-24: the factories on the data's
// types are `package`, the initializers are the API).
extension LocalizedNames {
    /// The names in a locale that the code names, for example `.de`.
    @_alwaysEmitIntoClient
    public init(locale: LocaleIdentifier) {
        self = RegionNames.regions.names(in: locale)
    }

    /// The names in a locale that is known only at run time.
    @_alwaysEmitIntoClient
    public init(locale: String) {
        self = RegionNames.regions.names(inLocaleIdentifier: locale)
    }
}
