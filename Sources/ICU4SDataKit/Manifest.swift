// The data manifest, format 1: read, check, write and merge.
// The format is specified in the document "Data manifest format". The first implementation
// is manifest/manifest.py; this file follows it rule by rule and writes the same bytes.

import Foundation

public struct ManifestError: Error, CustomStringConvertible {
    public let description: String
    public init(_ description: String) { self.description = description }
}

public struct Manifest: Equatable, Sendable {
    public static let version = 1
    public static let all = "*"
    public static let privatePrefix = "x-"

    public struct Kind: Equatable, Sendable {
        public var sources: [String] = []
        /// The locales of this kind alone. nil: the kind gets the locales of the app.
        public var locales: [String: [String]]?
        /// For a key, its values. A key that is not here: the kind gets all of its values.
        public var keys: [String: [String]]?
        public init() {}
    }

    /// The locales of the app: locale -> who asked for it.
    public var locales: [String: [String]] = [:]
    public var kinds: [String: Kind] = [:]

    public init() {}

    public static func isPrivate(_ kind: String) -> Bool { kind.hasPrefix(privatePrefix) }

    public static func localeDependent(_ kind: String) -> Bool {
        isPrivate(kind) ? true : Registry.manifestKinds[kind]?.localeDependent ?? true
    }

    /// "de_at" and "DE-AT" give "de-AT". "root" gives "und". "*" stays.
    public static func canonicalLocale(_ identifier: String) throws -> String {
        if identifier == all { return all }
        let parts = identifier.split(omittingEmptySubsequences: false) { $0 == "-" || $0 == "_" }.map(String.init)
        func plain(_ part: String) -> Bool {
            (1...8).contains(part.utf8.count) && part.utf8.allSatisfy { ($0 >= 48 && $0 <= 57) || ($0 >= 65 && $0 <= 90) || ($0 >= 97 && $0 <= 122) }
        }
        guard !parts[0].isEmpty, parts.allSatisfy(plain) else { throw ManifestError("not a locale: '\(identifier)'") }
        var result = [parts[0].lowercased()]
        if result[0] == "root" { result[0] = "und" }
        for part in parts.dropFirst() {
            let letters = part.utf8.allSatisfy { ($0 >= 65 && $0 <= 90) || ($0 >= 97 && $0 <= 122) }
            let digits = part.utf8.allSatisfy { $0 >= 48 && $0 <= 57 }
            if part.count == 4 && letters {
                result.append(part.prefix(1).uppercased() + part.dropFirst().lowercased())
            } else if part.count == 2 || (part.count == 3 && digits) {
                result.append(part.uppercased())
            } else {
                result.append(part.lowercased())
            }
        }
        return result.joined(separator: "-")
    }

    // ---------------------------------------------------------------- read

    private static func sources(_ value: JSON?, _ place: String) throws -> [String] {
        guard case .array(let items)? = value else { throw ManifestError("\(place): the sources must be a list of names") }
        var names: Set<String> = []
        for item in items {
            guard case .string(let name) = item, !name.isEmpty else { throw ManifestError("\(place): the sources must be a list of names") }
            names.insert(name)
        }
        return names.sorted(by: byBytes)
    }

    private static func localeMap(_ value: JSON, _ place: String) throws -> [String: [String]] {
        guard case .object(let members) = value else { throw ManifestError("\(place): the locales must be an object") }
        var result: [String: [String]] = [:]
        for (identifier, list) in members {
            let locale = try canonicalLocale(identifier)
            let more = try sources(list, "\(place), locale \(identifier)")
            result[locale] = Set(result[locale] ?? []).union(more).sorted(by: byBytes)
        }
        return result
    }

    /// Checks a manifest and gives it in its normal form. Unknown fields are left out.
    public init(json: JSON) throws {
        guard case .object(let top) = json, let versionValue = top["manifest"] else {
            throw ManifestError("not a manifest: the field 'manifest' is missing")
        }
        guard case .number(let version) = versionValue, version >= 1 else { throw ManifestError("the version must be a number from 1") }
        guard version <= Manifest.version else {
            throw ManifestError("this is a manifest of version \(version), and this tool knows version \(Manifest.version)")
        }
        locales = try Manifest.localeMap(top["locales"] ?? .object([:]), "manifest")
        guard case .object(let kindMembers) = top["kinds"] ?? .object([:]) else { throw ManifestError("the kinds must be an object") }
        for (kind, value) in kindMembers {
            let place = "kind \(kind)"
            if !Manifest.isPrivate(kind) && Registry.manifestKinds[kind] == nil {
                throw ManifestError("\(place): not a kind of version \(Manifest.version)")
            }
            guard case .object(let entry) = value else { throw ManifestError("\(place): must be an object") }
            var out = Kind()
            out.sources = try Manifest.sources(entry["sources"] ?? .array([]), place)
            if let own = entry["locales"] {
                guard Manifest.localeDependent(kind) else { throw ManifestError("\(place): this kind does not depend on the locale") }
                out.locales = try Manifest.localeMap(own, place)
            }
            if let keys = entry["keys"] {
                guard case .object(let keyMembers) = keys else { throw ManifestError("\(place): the keys must be an object") }
                var result: [String: [String]] = [:]
                for (key, list) in keyMembers {
                    if !Manifest.isPrivate(kind) && !(Registry.manifestKinds[kind]!.keys.contains(key)) {
                        throw ManifestError("\(place): '\(key)' is not a key of this kind")
                    }
                    guard case .array(let items) = list else { throw ManifestError("\(place), key \(key): the values must be a list of names") }
                    var values: Set<String> = []
                    for item in items {
                        guard case .string(let name) = item, !name.isEmpty else {
                            throw ManifestError("\(place), key \(key): the values must be a list of names")
                        }
                        values.insert(name)
                    }
                    result[key] = values.sorted(by: byBytes)
                }
                out.keys = result
            }
            kinds[kind] = out
        }
    }

    public init(text: String) throws { try self.init(json: try JSON.parse(text)) }

    public init(path: String) throws {
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { throw ManifestError("cannot read \(path)") }
        try self.init(text: text)
    }

    // ---------------------------------------------------------------- write

    private static func json(_ map: [String: [String]]) -> JSON {
        .object(map.mapValues { .array($0.sorted(by: byBytes).map(JSON.string)) })
    }

    public var json: JSON {
        var kindMembers: [String: JSON] = [:]
        for (kind, entry) in kinds {
            var members: [String: JSON] = ["sources": .array(Set(entry.sources).sorted(by: byBytes).map(JSON.string))]
            if let own = entry.locales { members["locales"] = Manifest.json(own) }
            if let keys = entry.keys { members["keys"] = .object(keys.mapValues { .array(Set($0).sorted(by: byBytes).map(JSON.string)) }) }
            kindMembers[kind] = .object(members)
        }
        return .object(["manifest": .number(Manifest.version), "locales": Manifest.json(locales), "kinds": .object(kindMembers)])
    }

    /// The one written form.
    public func written() -> String { json.written() }

    public func save(_ path: String) throws {
        try written().write(toFile: path, atomically: true, encoding: .utf8)
    }

    // ---------------------------------------------------------------- change

    /// Adds a request. `locales` go to the app, `ownLocales` to the kind.
    public mutating func add(source: String, kind: String? = nil, locales more: [String] = [], ownLocales: [String]? = nil,
                             keys: [String: [String]] = [:]) throws {
        for locale in more {
            let name = try Manifest.canonicalLocale(locale)
            if !(locales[name] ?? []).contains(source) { locales[name, default: []].append(source) }
        }
        guard let kind else { return }
        var entry = kinds[kind] ?? Kind()
        if !entry.sources.contains(source) { entry.sources.append(source) }
        if let ownLocales {
            var own = entry.locales ?? [:]
            for locale in ownLocales {
                let name = try Manifest.canonicalLocale(locale)
                if !(own[name] ?? []).contains(source) { own[name, default: []].append(source) }
            }
            entry.locales = own
        }
        for (key, values) in keys {
            var all = entry.keys ?? [:]
            for value in values where !(all[key] ?? []).contains(value) { all[key, default: []].append(value) }
            if all[key] == nil { all[key] = [] }
            entry.keys = all
        }
        kinds[kind] = entry
    }

    /// The normal form: the same as reading the written form again.
    public func normalized() throws -> Manifest { try Manifest(json: json) }

    /// The locales that a kind gets, with their sources.
    public func effectiveLocales(_ kind: String) -> [String: [String]] {
        guard Manifest.localeDependent(kind), let entry = kinds[kind] else { return [:] }
        return entry.locales ?? locales
    }

    private static func join(_ a: [String: [String]], _ b: [String: [String]]) -> [String: [String]] {
        var result = a
        for (locale, sources) in b { result[locale] = Set(result[locale] ?? []).union(sources).sorted(by: byBytes) }
        return result
    }

    /// A manifest that ships what a ships and what b ships.
    ///
    /// It adds no kind and no locale of a kind. Inside one kind, the key values of both go to the
    /// locales of both, so the result can ship a key value for a locale that neither asked for.
    public static func merge(_ first: Manifest, _ second: Manifest) throws -> Manifest {
        let a = try first.normalized(), b = try second.normalized()
        var result = Manifest()
        result.locales = join(a.locales, b.locales)
        for kind in Set(a.kinds.keys).union(b.kinds.keys) {
            let holders = [a, b].filter { $0.kinds[kind] != nil }
            var entry = Kind()
            entry.sources = Set(holders.flatMap { $0.kinds[kind]!.sources }).sorted(by: byBytes)
            if localeDependent(kind) {
                var locales: [String: [String]] = [:]
                for holder in holders { locales = join(locales, holder.effectiveLocales(kind)) }
                if Set(locales.keys) != Set(result.locales.keys) { entry.locales = locales }
            }
            let listed = holders.map { $0.kinds[kind]!.keys ?? [:] }
            var keys: [String: [String]] = [:]
            for key in Set(listed.flatMap(\.keys)) where listed.allSatisfy({ $0[key] != nil }) {
                keys[key] = Set(listed.flatMap { $0[key]! }).sorted(by: byBytes)
            }
            if !keys.isEmpty { entry.keys = keys }
            result.kinds[kind] = entry
        }
        return try result.normalized()
    }

    /// What a manifest ships, one text for each item: kind, locale or "-", key or "-", value or "-".
    public func ships() -> Set<String> {
        var result: Set<String> = []
        for (kind, entry) in kinds {
            let locales = Manifest.localeDependent(kind) ? Array(effectiveLocales(kind).keys) : ["-"]
            for locale in locales {
                result.insert("\(kind)|\(locale)|-|-")
                for (key, values) in entry.keys ?? [:] {
                    for value in values { result.insert("\(kind)|\(locale)|\(key)|\(value)") }
                }
            }
        }
        return result
    }

    /// The lines of the report, in the order of the kind names.
    public func describe() -> String {
        var lines: [String] = []
        for kind in kinds.keys.sorted(by: byBytes) {
            let entry = kinds[kind]!
            var parts: [String] = []
            if Manifest.localeDependent(kind) {
                let locales = effectiveLocales(kind).keys.sorted(by: byBytes).joined(separator: " ")
                parts.append("locales: " + (locales.isEmpty ? "none (root only)" : locales))
            }
            for key in (entry.keys ?? [:]).keys.sorted(by: byBytes) {
                parts.append("\(key): \(entry.keys![key]!.joined(separator: " "))")
            }
            let asked = entry.sources.isEmpty ? "nobody" : entry.sources.joined(separator: ", ")
            lines.append("  " + kind.padding(toLength: max(18, kind.count), withPad: " ", startingAt: 0) + " " + parts.joined(separator: "; ") + "   (asked by: \(asked))")
        }
        return lines.isEmpty ? "  (no kinds)" : lines.joined(separator: "\n")
    }
}
