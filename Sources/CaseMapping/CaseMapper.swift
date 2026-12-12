// Case mapping of texts as ICU4C's u_strToLower, u_strToUpper, u_strToTitle and u_strFoldCase do it, ported from ICU4C
// 80's common/ustrcase.cpp (toLower, toUpper, GreekUpper::toUpper, ustrcase_internalToTitle, maybeTitleDutchIJ,
// ustrcase_internalFold). As ICU4X's CaseMapper and TitlecaseMapper: title casing changes the segments that the caller
// gives (ICU4X: titlecase_segment); the module needs no word segmentation, and a caller who wants ICU4C's u_strToTitle
// gives the boundaries of WordSegmenter. Decision 127; the public API is a draft for the user's review (Docs: "New
// components 2026-11-20").

import Core

extension CaseMapData: @unchecked @retroactive Sendable {}
extension TitleCaseMapData: @unchecked @retroactive Sendable {}

private func appendResult(_ result: CaseResult, _ c: UInt32, to out: inout String.UnicodeScalarView) {
    switch result {
    case .unchanged: out.append(Unicode.Scalar(c).unsafelyUnwrapped)
    case .code(let value): out.append(Unicode.Scalar(value).unsafelyUnwrapped)
    case .text(let values): for value in values { out.append(Unicode.Scalar(value).unsafelyUnwrapped) }
    }
}

/// Lower case, upper case and case folding of texts, by the rules of Unicode and of some languages (Turkish and Azeri,
/// Lithuanian, Greek, Armenian). ICU4X's CaseMapper.
public struct CaseMapper: Sendable {
    let properties: CaseProperties

    package init(properties: CaseProperties) { self.properties = properties }

    /// The text in lower case. `locale`: the language decides the rules ("tr": İ is i, I is ı).
    public func lowercase(_ text: String, locale: String = "und") -> String {
        let caseLocale = CaseLocale(locale)
        return mapUTF8(text, caseLocale, upper: false) ?? lowercaseByCodePoints(text, caseLocale)
    }

    /// The lower case of a text one code point at a time, each with the whole text as context (the path before the fast
    /// path on UTF-8, which the tests compare with it).
    func lowercaseByCodePoints(_ text: String, _ locale: CaseLocale) -> String {
        let values = text.unicodeScalars.map(\.value)
        var out = String.UnicodeScalarView()
        lowercase(values, 0, values.count, locale, into: &out)
        return String(out)
    }

    /// toLower of ICU4C: the code points [start..<end] of a text, with the whole text as context.
    func lowercase(_ values: [UInt32], _ start: Int, _ end: Int, _ locale: CaseLocale, into out: inout String.UnicodeScalarView) {
        for index in start..<end {
            let context = CaseContext(text: values, start: index, limit: index + 1, lower: 0, upper: values.count)
            appendResult(properties.toFullLower(values[index], context, locale), values[index], to: &out)
        }
    }

    /// The text in upper case. `locale`: the language decides the rules ("el": no accents; "tr": i is İ).
    public func uppercase(_ text: String, locale: String = "und") -> String {
        let caseLocale = CaseLocale(locale)
        if caseLocale == .greek {
            // The code points with room reserved (S2, 2026-11-24: `map` counted the scalars first).
            var values: [UInt32] = []
            values.reserveCapacity(text.utf8.count)
            for scalar in text.unicodeScalars { values.append(scalar.value) }
            return greekUppercase(values)
        }
        return mapUTF8(text, caseLocale, upper: true) ?? uppercaseByCodePoints(text, caseLocale)
    }

    /// The upper case (not Greek) of a text one code point at a time, each with the whole text as context (the path
    /// before the fast path on UTF-8, which the tests compare with it).
    func uppercaseByCodePoints(_ text: String, _ locale: CaseLocale) -> String {
        let values = text.unicodeScalars.map(\.value)
        var out = String.UnicodeScalarView()
        for index in 0..<values.count {
            let context = CaseContext(text: values, start: index, limit: index + 1, lower: 0, upper: values.count)
            appendResult(properties.toUpperOrTitle(values[index], context, locale, upper: true), values[index], to: &out)
        }
        return String(out)
    }

    /// The text folded for comparisons without case. `turkic`: the folding of Turkish and Azeri (I is ı, İ is i).
    public func fold(_ text: String, turkic: Bool = false) -> String {
        var out = String.UnicodeScalarView()
        for scalar in text.unicodeScalars { appendResult(properties.toFullFolding(scalar.value, turkic: turkic), scalar.value, to: &out) }
        return String(out)
    }

    // ------------------------------------------------------------ lower and upper case on UTF-8 (the fast path)

    /// Lower or upper case (not Greek upper case) of the UTF-8 of a text into a temporary buffer: a code point without an
    /// exception maps by its delta, as ucase_toFullLower/ucase_toFullUpper do; the text as code points (the context of
    /// SpecialCasing) is made only for a code point with a conditional special case. Nil (the caller then maps one code
    /// point at a time) when the text's UTF-8 is not contiguous, or when the output would not fit in 3 times the
    /// text's UTF-8 and 16 bytes.
    func mapUTF8(_ original: String, _ locale: CaseLocale, upper: Bool) -> String? {
        // A native string's UTF-8 is contiguous; any other (bridged) takes the path by code points (nil). withUTF8 would
        // bring the code that copies a string into the app.
        return original.utf8.withContiguousStorageIfAvailable { source -> String? in
            let count = source.count
            if count == 0 { return "" }
            let capacity = count * 3 + 16
            return withUnsafeTemporaryAllocation(of: UInt8.self, capacity: capacity) { buffer -> String? in
                let out = buffer.baseAddress!
                var n = 0
                var i = 0
                var scalarIndex = 0
                var values: [UInt32]? = nil
                // ASCII letters with rules of their own: Turkish I and i, Lithuanian I and J.
                let special = locale == .turkish || locale == .lithuanian
                while i < count {
                    let b = source[i]
                    if b < 0x80 {
                        if n >= capacity { return nil }
                        let isI = b | 0x20 == 0x69 || b | 0x20 == 0x6A
                        if !(special && isI) {
                            if upper { out[n] = b &- 0x61 < 26 ? b &- 0x20 : b } else { out[n] = b &- 0x41 < 26 ? b &+ 0x20 : b }
                            n += 1
                            i += 1
                            scalarIndex += 1
                            continue
                        }
                        // The rules of Turkish and Lithuanian for I, i and J that need no context: before an ASCII
                        // character or at the end, the walks of SpecialCasing (isFollowedByDotAbove, isFollowedByMoreAbove)
                        // stop at once (no ASCII character is an accent), so no text of code points is made (S2).
                        // Only a lowercased I (Turkish) or I and J (Lithuanian) depend on what follows; the other cases of
                        // I, i, J and j are fixed.
                        let turkish = locale == .turkish
                        let dependsOnNext = !upper && (b == 0x49 || (!turkish && b == 0x4A))
                        if !dependsOnNext || i + 1 == count || source[i + 1] < 0x80 {
                            let mapped: UInt32
                            if turkish && upper && b == 0x69 {
                                mapped = 0x130
                            } else if turkish && !upper && b == 0x49 {
                                mapped = 0x131
                            } else {
                                mapped = UInt32(upper ? (b &- 0x61 < 26 ? b &- 0x20 : b) : (b &- 0x41 < 26 ? b &+ 0x20 : b))
                            }
                            n = encodeUTF8(mapped, out, n)
                            i += 1
                            scalarIndex += 1
                            continue
                        }
                    }
                    let (c, length) = decodeValidUTF8(source, i)
                    if n + 12 > capacity { return nil }
                    let p = properties.props(c)
                    // A letter of the case wanted already (lower when lowercasing, upper when uppercasing) stays, with or
                    // without an exception: the rules that depend on context or language (final sigma, Turkish and
                    // Lithuanian I) map letters of the other case (S2, 2026-11-25: о, в, с, т have exceptions, their
                    // closure with U+1C80..., and took the slow path; Scripts/verify-icu4c.sh casemap checks every code point).
                    if p & CaseProperties.typeMask == (upper ? CaseProperties.upper : CaseProperties.lower) {
                        for k in 0..<length { out[n + k] = source[i + k] }
                        n += length
                        i += length
                        scalarIndex += 1
                        continue
                    }
                    if p & CaseProperties.exception == 0 {
                        let changes = upper ? p & CaseProperties.typeMask == CaseProperties.lower : p & 2 != 0
                        if changes {
                            n = encodeUTF8(UInt32(Int32(c) + CaseProperties.delta(p)), out, n)
                        } else {
                            for k in 0..<length { out[n + k] = source[i + k] }
                            n += length
                        }
                    } else {
                        var context: CaseContext? = nil
                        if properties.exc(Int(p >> 4)) & CaseProperties.conditionalSpecial != 0 {
                            if values == nil { values = original.unicodeScalars.map(\.value) }
                            context = CaseContext(text: values!, start: scalarIndex, limit: scalarIndex + 1, lower: 0, upper: values!.count)
                        }
                        let result = upper ? properties.toUpperOrTitle(c, context, locale, upper: true) : properties.toFullLower(c, context, locale)
                        switch result {
                        case .unchanged:
                            for k in 0..<length { out[n + k] = source[i + k] }
                            n += length
                        case .code(let value):
                            n = encodeUTF8(value, out, n)
                        case .text(let mapped):
                            if n + 4 * mapped.count > capacity { return nil }
                            for value in mapped { n = encodeUTF8(value, out, n) }
                        }
                    }
                    i += length
                    scalarIndex += 1
                }
                return String(decoding: UnsafeBufferPointer(start: out, count: n), as: UTF8.self)
            }
        } ?? nil
    }


    // ------------------------------------------------------------ Greek (GreekUpper of ICU4C)

    private func letterData(_ c: UInt32) -> UInt32 {
        if c < 0x370 || 0x2126 < c || (0x3FF < c && c < 0x1F00) { return 0 }
        if c <= 0x3FF { return UInt32(greekData0370[Int(c - 0x370)]) }
        if c <= 0x1FFF { return UInt32(greekData1F00[Int(c - 0x1F00)]) }
        return c == 0x2126 ? UInt32(greekData2126) : 0
    }

    private func diacriticData(_ c: UInt32) -> UInt32 {
        switch c {
        case 0x300, 0x301, 0x342, 0x302, 0x303, 0x311: return greekHasAccent
        case 0x308: return greekHasCombiningDialytika
        case 0x344: return greekHasCombiningDialytika | greekHasAccent
        case 0x345: return greekHasYpogegrammeni
        case 0x304, 0x306, 0x313, 0x314, 0x343: return greekHasOtherDiacritic
        default: return 0
        }
    }

    private func greekUppercase(_ values: [UInt32]) -> String {
        // Written as UTF-8 into a temporary buffer (overnight T32: a scalar view, one append at a time), at most 3 code
        // points of 4 bytes for each code point of the text. The body is out of line: the buffer has a path on the stack
        // and one on the heap, and in line it would be written twice.
        withUnsafeTemporaryAllocation(of: UInt8.self, capacity: values.count * 12 + 16) { buffer in
            let n = greekUppercase(values, into: buffer.baseAddress!)
            return String(decoding: UnsafeBufferPointer(start: buffer.baseAddress!, count: n), as: UTF8.self)
        }
    }

    /// GreekUpper::toUpper of ICU4C: the text in upper case into `out`; gives the bytes written.
    @inline(never)
    private func greekUppercase(_ values: [UInt32], into out: UnsafeMutablePointer<UInt8>) -> Int {
        let afterCased: UInt32 = 1, afterVowelWithCombiningAccent: UInt32 = 2, afterVowelWithPrecomposedAccent: UInt32 = 4
        let hasVowelAndAccent = greekHasVowel | greekHasAccent
        let hasEitherDialytika = greekHasDialytika | greekHasCombiningDialytika
        var n = 0
        var state: UInt32 = 0
        var i = 0
        while i < values.count {
            let c = values[i]
            var nextIndex = i + 1
            var nextState: UInt32 = 0
            let type = properties.typeOrIgnorable(c)
            if type & CaseProperties.ignorable != 0 {
                nextState |= state & afterCased
            } else if type != 0 {
                nextState |= afterCased
            }
            var data = letterData(c)
            if data > 0 {
                var upper = data & greekUpperMask
                if data & greekHasVowel != 0 && state & (afterVowelWithPrecomposedAccent | afterVowelWithCombiningAccent) != 0 && (upper == 0x399 || upper == 0x3A5) {
                    data |= state & afterVowelWithPrecomposedAccent != 0 ? greekHasDialytika : greekHasCombiningDialytika
                }
                var numYpogegrammeni = data & greekHasYpogegrammeni != 0 ? 1 : 0
                let hasPrecomposedAccent = data & greekHasAccent != 0
                while nextIndex < values.count {
                    let diacritic = diacriticData(values[nextIndex])
                    if diacritic == 0 { break }
                    data |= diacritic
                    if diacritic & greekHasYpogegrammeni != 0 { numYpogegrammeni += 1 }
                    nextIndex += 1
                }
                if data & (hasVowelAndAccent | greekHasDialytika) == hasVowelAndAccent {
                    nextState |= hasPrecomposedAccent ? afterVowelWithPrecomposedAccent : afterVowelWithCombiningAccent
                }
                var addTonos = false
                if upper == 0x397 && data & greekHasAccent != 0 && numYpogegrammeni == 0 && state & afterCased == 0
                    && !properties.isFollowedByCasedLetter(CaseContext(text: values, start: nextIndex - 1, limit: nextIndex, lower: 0, upper: values.count), forward: true) {
                    // A lone ή (and): keep the accent.
                    if hasPrecomposedAccent { upper = 0x389 } else { addTonos = true }
                } else if data & greekHasDialytika != 0 {
                    if upper == 0x399 {
                        upper = 0x3AA
                        data &= ~hasEitherDialytika
                    } else if upper == 0x3A5 {
                        upper = 0x3AB
                        data &= ~hasEitherDialytika
                    }
                }
                n = encodeUTF8(upper, out, n)
                if data & hasEitherDialytika != 0 { n = encodeUTF8(0x308, out, n) }
                if addTonos { n = encodeUTF8(0x301, out, n) }
                for _ in 0..<numYpogegrammeni { n = encodeUTF8(0x399, out, n) }
            } else {
                switch properties.toUpperOrTitle(c, nil, .greek, upper: true) {
                case .unchanged: n = encodeUTF8(c, out, n)
                case .code(let value): n = encodeUTF8(value, out, n)
                case .text(let mapped): for value in mapped { n = encodeUTF8(value, out, n) }
                }
            }
            i = nextIndex
            state = nextState
        }
        return n
    }
}

/// Title case of segments of a text: the first letter of each segment in title case, the rest in lower case, by the rules
/// of the language. ICU4X's TitlecaseMapper.
public struct TitlecaseMapper: Sendable {
    /// Where the title case letter is (ICU4X's LeadingAdjustment).
    public enum LeadingAdjustment: Sendable, Hashable {
        /// The first letter, number, symbol or private use character (ICU4C's default).
        case auto
        /// The first character, whatever it is (U_TITLECASE_NO_BREAK_ADJUSTMENT).
        case none
        /// The first character that has case (U_TITLECASE_ADJUST_TO_CASED).
        case toCased
    }

    /// What happens to the rest of a segment (ICU4X's TrailingCase).
    public enum TrailingCase: Sendable, Hashable {
        /// In lowercase: "hELLO" is "Hello" (the default).
        case lower
        /// Unchanged (U_TITLECASE_NO_LOWERCASE).
        case unchanged
    }

    let mapper: CaseMapper
    /// Per code point: 1 letter (not modifier), number or symbol; 2 modifier letter; 4 mark (the kind casemap/title).
    let categories: CompactTrie

    package init(properties: CaseProperties, categories: CompactTrie) {
        mapper = CaseMapper(properties: properties)
        self.categories = categories
    }

    /// The text as one segment: its first letter in title case, the rest in lower case.
    public func titlecaseSegment(_ text: String, locale: String = "und", leadingAdjustment: LeadingAdjustment = .auto,
                                 trailingCase: TrailingCase = .lower) -> String {
        titlecase(text, boundaries: [text.startIndex, text.endIndex], locale: locale, leadingAdjustment: leadingAdjustment, trailingCase: trailingCase)
    }

    /// Each segment of the text in title case; `boundaries`: the start of the text, then the end of each segment (as
    /// WordSegmenter.segment gives them, which is ICU4C's u_strToTitle).
    public func titlecase(_ text: String, boundaries: [String.Index], locale: String = "und", leadingAdjustment: LeadingAdjustment = .auto,
                          trailingCase: TrailingCase = .lower) -> String {
        let values = text.unicodeScalars.map(\.value)
        // The boundaries as offsets in the code points.
        var offsets: [Int] = []
        var position = 0, index = text.unicodeScalars.startIndex
        for boundary in boundaries {
            while index < boundary && index < text.unicodeScalars.endIndex { text.unicodeScalars.formIndex(after: &index); position += 1 }
            offsets.append(position)
        }
        let caseLocale = CaseLocale(locale)
        var out = String.UnicodeScalarView()
        var previous = 0
        for end in offsets.dropFirst() where end > previous {
            titlecaseSegment(values, previous, min(end, values.count), caseLocale, leadingAdjustment, trailingCase, into: &out)
            previous = min(end, values.count)
        }
        if previous < values.count { titlecaseSegment(values, previous, values.count, caseLocale, leadingAdjustment, trailingCase, into: &out) }
        return String(out)
    }

    /// ustrcase_isLNS of ICU4C: a letter (a modifier letter only if it has case), a number, a symbol or private use.
    private func isLNS(_ c: UInt32) -> Bool {
        if (0xE000...0xF8FF).contains(c) || (0xF0000...0xFFFFD).contains(c) || (0x100000...0x10FFFD).contains(c) { return true }
        let category = categories.value(c)
        return category == 1 || (category == 2 && mapper.properties.type(c) != 0)
    }

    /// One segment [start..<end] of ustrcase_internalToTitle.
    private func titlecaseSegment(_ values: [UInt32], _ start: Int, _ end: Int, _ locale: CaseLocale, _ adjustment: LeadingAdjustment,
                                  _ trailing: TrailingCase, into out: inout String.UnicodeScalarView) {
        var titleStart = start
        var titleLimit = start + 1
        var c = values[start]
        if adjustment != .none {
            while adjustment == .toCased ? mapper.properties.type(c) == 0 : !isLNS(c) {
                titleStart = titleLimit
                if titleLimit == end { break }
                c = values[titleLimit]
                titleLimit += 1
            }
            for index in start..<titleStart { out.append(Unicode.Scalar(values[index]).unsafelyUnwrapped) }
        }
        guard titleStart < titleLimit else { return }
        let context = CaseContext(text: values, start: titleStart, limit: titleLimit, lower: 0, upper: values.count)
        let result = mapper.properties.toUpperOrTitle(c, context, locale, upper: false)
        appendResult(result, c, to: &out)
        // Dutch: "ij" at the start of a word is "IJ" (maybeTitleDutchIJ of ICU4C).
        if titleStart + 1 < end && locale == .dutch {
            // ICU4C compares the result: the code point, or the one unchanged; a text never matches.
            var titled = c
            if case .code(let value) = result { titled = value } else if case .text = result { titled = 0 }
            if titled == 0x49 || titled == 0xCD { titleLimit = dutchIJ(values, titled, titleStart + 1, end, into: &out) }
        }
        guard titleLimit < end else { return }
        if trailing == .lower {
            mapper.lowercase(values, titleLimit, end, locale, into: &out)
        } else {
            for index in titleLimit..<end { out.append(Unicode.Scalar(values[index]).unsafelyUnwrapped) }
        }
    }

    /// maybeTitleDutchIJ of ICU4C: after a title case I (or Í), a j (with an acute after an Í) is J too; the index after
    /// the sequence, or `start` when there is none.
    private func dutchIJ(_ values: [UInt32], _ c: UInt32, _ start: Int, _ end: Int, into out: inout String.UnicodeScalarView) -> Int {
        let acute: UInt32 = 0x301
        var index = start
        var withAcute = false, unchanged1 = 0, doTitleJ = false, unchanged2 = 0
        var c2 = values[index]
        index += 1
        if c == 0x49 {
            if c2 == acute {
                withAcute = true
                unchanged1 = 1
                if index == end { return start }
                c2 = values[index]
                index += 1
            }
        } else {
            withAcute = true
        }
        if c2 == 0x6A {
            doTitleJ = true
        } else if c2 == 0x4A {
            unchanged1 += 1
        } else {
            return start
        }
        if withAcute {
            if index == end || values[index] != acute { return start }
            index += 1
            if doTitleJ { unchanged2 = 1 } else { unchanged1 += 1 }
        }
        // Not when a mark follows.
        if index < end && categories.value(values[index]) == 4 { return start }
        for offset in 0..<unchanged1 { out.append(Unicode.Scalar(values[start + offset]).unsafelyUnwrapped) }
        var at = start + unchanged1
        if doTitleJ {
            out.append("J")
            at += 1
        }
        for offset in 0..<unchanged2 { out.append(Unicode.Scalar(values[at + offset]).unsafelyUnwrapped) }
        return at + unchanged2
    }
}

extension CaseMapData {
    package var properties: CaseProperties {
        let table = TableReader(table: self.table, locales: self.locales, kind: 26, name: "casemap")
        guard let root = table.locales.locale("und".utf8), let reference = table.reference(locale: root, key: 0) else { preconditionFailure("no case data") }
        return CaseProperties(table.largeValue(reference))
    }

    /// A case mapper over this data.
    @usableFromInline
    package func caseMapper() -> CaseMapper { CaseMapper(properties: properties) }
}

extension TitleCaseMapData {
    /// A title case mapper over this data.
    @usableFromInline
    package func titlecaseMapper() -> TitlecaseMapper {
        let caseTable = TableReader(table: self.casemap, locales: self.locales, kind: 26, name: "casemap")
        let titleTable = TableReader(table: self.title, locales: self.locales, kind: 27, name: "casemap/title")
        guard let root = caseTable.locales.locale("und".utf8), let caseReference = caseTable.reference(locale: root, key: 0),
              let titleReference = titleTable.reference(locale: root, key: 0) else { preconditionFailure("no case data") }
        return TitlecaseMapper(properties: CaseProperties(caseTable.largeValue(caseReference)), categories: CompactTrie(titleTable.largeValue(titleReference)))
    }
}

// One form of each initializer (decision 112). The data does not depend on the locale: the methods take it.

extension CaseMapper {
    /// A case mapper. The data is the same in every locale; the methods take the locale.
    @_alwaysEmitIntoClient
    public init() { self = CaseMapData.table.caseMapper() }
}

extension TitlecaseMapper {
    /// A title case mapper. The data is the same in every locale; the methods take the locale.
    @_alwaysEmitIntoClient
    public init() { self = TitleCaseMapData.tables.titlecaseMapper() }
}
