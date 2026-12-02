// The kind of an ISO-2022 converter by its locale and version, which the converter names need too (ConverterNames.
// isAmbiguousToOpen) and the product StatefulConverters (overnight T11: here, so that the names do not need the
// stateful product). Read when a converter opens, never for each character.

/// The kind of an ISO-2022 converter.
package enum ISO2022Kind: Sendable {
    case jp, kr, cn

    /// _ISO2022Open: the kind from the locale ("ja", "jp", "ko", "kr", "zh", "cn", alone or before "_"), and the
    /// version; nil where ICU4C gives an error.
    package init?(locale: String, version: Int) {
        let l = Array(locale.utf8.prefix(6))
        func at(_ i: Int) -> UInt8 { i < l.count ? l[i] : 0 }
        guard at(2) == 0x5F || at(2) == 0 else { return nil }
        if at(0) == 0x6A && (at(1) == 0x61 || at(1) == 0x70) {
            guard version <= 4 else { return nil }
            self = .jp
        } else if at(0) == 0x6B && (at(1) == 0x6F || at(1) == 0x72) {
            guard version <= 1 else { return nil }
            self = .kr
        } else if (at(0) == 0x7A && at(1) == 0x68) || (at(0) == 0x63 && at(1) == 0x6E) {
            guard version <= 2 else { return nil }
            self = .cn
        } else {
            return nil
        }
    }
}
