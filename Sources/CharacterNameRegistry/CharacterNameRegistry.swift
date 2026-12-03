// The registration of the character names (decision 177): UnicodeNames' `CharacterNames.install()` sets them, and
// UnicodeSets and Transliteration read them (`\N{...}`, Any-Name). A package module of its own (the review of
// 2026-12-02, item 9), so that UnicodeNames does not link the module UnicodeProperties for it.

internal import Synchronization

// Decision 177.
/// The character names for UnicodeSets and Transliteration, set by UnicodeNames' `CharacterNames.install()`:
/// closures, so that a module that reads names through them does not carry the names' code. Made once, then only read:
/// a final class with only constants (the project's rule; it was a struct of closures).
package final class CharacterNameHooks: Sendable {
    package let codePoint: @Sendable (String) -> UInt32?
    package let codePointOfExtendedName: @Sendable (String) -> UInt32?
    package let extendedName: @Sendable (UInt32) -> String
    package let nameCharacters: @Sendable () -> (characters: Set<UInt32>, maxLength: Int)

    package init(codePoint: @escaping @Sendable (String) -> UInt32?, codePointOfExtendedName: @escaping @Sendable (String) -> UInt32?,
                 extendedName: @escaping @Sendable (UInt32) -> String, nameCharacters: @escaping @Sendable () -> (characters: Set<UInt32>, maxLength: Int)) {
        (self.codePoint, self.codePointOfExtendedName, self.extendedName, self.nameCharacters) = (codePoint, codePointOfExtendedName, extendedName, nameCharacters)
    }
}

private let characterNameHooks = Mutex<CharacterNameHooks?>(nil)

/// The installed character names, nil when none.
package var installedCharacterNames: CharacterNameHooks? { characterNameHooks.withLock { $0 } }

/// Installs character names (UnicodeNames' CharacterNames.install()).
package func installCharacterNames(_ hooks: CharacterNameHooks) { characterNameHooks.withLock { $0 = hooks } }
