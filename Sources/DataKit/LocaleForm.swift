// ICU's form of a locale identifier, written as BCP 47 (decision 214: the library reads BCP 47 only; the data tool,
// the tests and icu4s-verify read ICU's form where it comes from outside, ICU4C's test data and comparisons, old
// `.lproj` names, and convert it here). As ICU4C's uloc_toLanguageTag: "sr_Latn_RS@calendar=gregorian" is
// "sr-Latn-RS-u-ca-gregory", "en__POSIX" "en-u-va-posix", "root" "und", "th@x=private" "th-x-private".

import Locales

public enum LocaleForm {
    /// Whether an identifier is in ICU's form: it has "_" or "@", or it is "root".
    public static func isICUForm(_ identifier: String) -> Bool {
        identifier.utf8.contains(UInt8(ascii: "_")) || identifier.utf8.contains(UInt8(ascii: "@")) || identifier.lowercased() == "root"
    }

    /// The identifier in BCP 47 (canonical syntax, when it reads as one); an identifier that is not in ICU's form is
    /// returned as it is. A keyword whose value BCP 47 cannot hold ("rg=SA": a region needs 6 characters, which ICU4C
    /// ignores too) is left out.
    public static func bcp47(_ identifier: String) -> String {
        if identifier.isEmpty { return "und" }    // ICU4C's empty identifier is the root
        guard isICUForm(identifier) else { return identifier }
        let at = identifier.firstIndex(of: "@")
        let base = identifier[..<(at ?? identifier.endIndex)]
        var fields = base.split(separator: "_", omittingEmptySubsequences: false).flatMap { $0.split(separator: "-", omittingEmptySubsequences: false) }.map { String($0) }
        var parts: [String] = []
        var language = fields.isEmpty ? "" : fields.removeFirst().lowercased()
        if language == "root" || language.isEmpty { language = "und" }
        if language.utf8.count == 4, fields.isEmpty || fields[0].utf8.count != 4 {    // "_Cyrl" read as a script
            fields.insert(language, at: 0)
            language = "und"
        }
        parts.append(language)
        var variants: [String] = [], unicode: [String] = [], attributes: [String] = [], privateUse: [String] = [], transform: String? = nil
        if let first = fields.first, first.utf8.count == 4, first.utf8.allSatisfy(isLetter) { parts.append(first); fields.removeFirst() }
        if let first = fields.first, first.isEmpty || isRegion(first) {
            if !first.isEmpty { parts.append(first.uppercased()) }
            fields.removeFirst()
        }
        for field in fields where !field.isEmpty {
            let variant = field.lowercased()
            if variant == "posix" { unicode.append("va-posix") } else { variants.append(variant) }
        }
        if let at {
            for pair in identifier[identifier.index(after: at)...].split(separator: ";") {
                let sides = pair.split(separator: "=", maxSplits: 1).map { String($0).trimmed(" ") }
                guard sides.count == 2 else { continue }
                let key = sides[0].lowercased(), value = sides[1]
                switch key {
                case "x": privateUse.append(value.lowercased())
                case "attribute": attributes.append(value.lowercased())
                case "t": transform = value.lowercased()
                default:
                    let bcpKey = LegacyKeywords.keys[key] ?? key
                    guard bcpKey.utf8.count == 2 else { continue }
                    var bcpValue = LegacyKeywords.types[bcpKey + "/" + value.lowercased()] ?? value.lowercased()
                    if bcpValue == "yes" { bcpValue = "true" }
                    let subtags = bcpValue.split(separator: "-", omittingEmptySubsequences: false)
                    guard subtags.allSatisfy({ $0.utf8.count >= 3 && $0.utf8.count <= 8 && $0.utf8.allSatisfy(isAlphanumeric) }) else { continue }
                    unicode.append(bcpKey.lowercased() + "-" + bcpValue)
                }
            }
        }
        var text = (parts + variants).joined(separator: "-")
        if let transform { text += "-t-" + transform }
        if !attributes.isEmpty || !unicode.isEmpty { text += "-u-" + (attributes + unicode).joined(separator: "-") }
        if !privateUse.isEmpty { text += "-x-" + privateUse.joined(separator: "-") }
        return (try? Locale(text))?.identifier ?? text
    }

    static func isLetter(_ byte: UInt8) -> Bool { (byte | 0x20) >= 0x61 && (byte | 0x20) <= 0x7A }
    static func isAlphanumeric(_ byte: UInt8) -> Bool { isLetter(byte) || byte >= 0x30 && byte <= 0x39 }
    static func isRegion(_ text: String) -> Bool {
        text.utf8.count == 2 && text.utf8.allSatisfy(isLetter) || text.utf8.count == 3 && text.utf8.allSatisfy { $0 >= 0x30 && $0 <= 0x39 }
    }
}

extension String {
    /// Without the given characters at its ends.
    func trimmed(_ characters: String) -> String {
        var text = Substring(self)
        while let first = text.first, characters.contains(first) { text = text.dropFirst() }
        while let last = text.last, characters.contains(last) { text = text.dropLast() }
        return String(text)
    }
}
