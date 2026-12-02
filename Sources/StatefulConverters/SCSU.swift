// SCSU, the Standard Compression Scheme for Unicode (Unicode Technical Standard 6; ICU4C: common/ucnvscsu.cpp).
// In single-byte mode a byte is ASCII or a character of the current window of 128 code points; commands select,
// define and quote windows. In Unicode mode a character is 2 bytes. The encoder is ICU4C's, with its simple rules
// for choosing windows, so that the bytes are the same.

import Converters
import TableConverters
enum SCSU {
    // The commands of single-byte mode and of Unicode mode.
    static let SQ0: UInt32 = 0x01, SQ7: UInt32 = 0x08, SDX: UInt32 = 0x0B, SQU: UInt32 = 0x0E, SCU: UInt32 = 0x0F
    static let SC0: UInt32 = 0x10, SC7: UInt32 = 0x17, SD0: UInt32 = 0x18
    static let UC0: UInt32 = 0xE0, UC7: UInt32 = 0xE7, UD0: UInt32 = 0xE8, UD7: UInt32 = 0xEF, UQU: UInt32 = 0xF0, UDX: UInt32 = 0xF1, Urs: UInt32 = 0xF2
    static let gapThreshold: UInt32 = 0x68, gapOffset: UInt32 = 0xAC00, reservedStart: UInt32 = 0xA8, fixedThreshold: UInt32 = 0xF9

    /// The 8 windows that do not move: ASCII, Latin-1 Supplement, Latin Extended-A, combining marks, punctuation, ...
    static let staticOffsets: [UInt32] = [0x0000, 0x0080, 0x0100, 0x0300, 0x2000, 0x2080, 0x2100, 0x3000]
    /// The 8 windows that a text can move, as they are at the start: Latin-1, Latin Extended-A, Cyrillic, Arabic, ...
    static let initialDynamicOffsets: [UInt32] = [0x0080, 0x00C0, 0x0400, 0x0600, 0x0900, 0x3040, 0x30A0, 0xFF00]
    /// The window offsets with a number of their own (0xF9...0xFF).
    static let fixedOffsets: [UInt32] = [0x00C0, 0x0250, 0x0370, 0x0530, 0x3040, 0x30A0, 0xFF60]
    static let initialWindowUse = [7, 0, 3, 2, 4, 5, 6, 1], initialWindowUseJapanese = [3, 2, 4, 1, 0, 7, 5, 6]

    /// NUL, TAB, LF, CR: the controls that are themselves in single-byte mode.
    static func isDirectControl(_ c: UInt32) -> Bool { c < 0x20 && (1 << c) & 0x2601 != 0 }
    static func isIdeographLike(_ c: UInt32) -> Bool { c &- 0x3400 < 0xD800 - 0x3400 }

    /// The window that has the character, or -1.
    static func window(_ offsets: [UInt32], _ c: UInt32) -> Int {
        for index in 0..<8 where c &- offsets[index] <= 0x7F { return index }
        return -1
    }

    static func isInOffsetWindowOrDirect(_ offset: UInt32, _ c: UInt32) -> Bool {
        c <= offset + 0x7F && (c >= offset || (c <= 0x7F && (c >= 0x20 || isDirectControl(c))))
    }

    /// A window for the character: its offset, and the number that defines it. A number up to 0xFF is for the short
    /// command; a larger one (less 0x200) for the extended command. nil: no window can have the character.
    static func dynamicOffset(_ c: UInt32) -> (code: Int, offset: UInt32)? {
        for index in 0..<7 where c &- fixedOffsets[index] <= 0x7F { return (0xF9 + index, fixedOffsets[index]) }
        if c < 0x80 { return nil }
        if c < 0x3400 || c &- 0x10000 < 0x14000 - 0x10000 || c &- 0x1D000 <= 0x1FFFF - 0x1D000 { return (Int(c >> 7), c & 0x7FFFFF80) }
        if c >= 0xE000 && c != 0xFEFF && c < 0xFFF0 { return (Int((c - gapOffset) >> 7), c & 0x7FFFFF80) }
        return nil
    }
}

/// SCSU to Unicode.
struct SCSUToUnicode: ToUnicodeMachine {
    enum State { case readCommand, quotePairOne, quotePairTwo, quoteOne, definePairOne, definePairTwo, defineOne }

    var pending: [UInt8] = []
    var dynamicOffsets = SCSU.initialDynamicOffsets
    var isSingleByteMode = true
    var state = State.readCommand
    var quoteWindow = 0, dynamicWindow = 0
    var byteOne: UInt32 = 0

    mutating func reset() { self = SCSUToUnicode() }

    mutating func toUnicode(_ source: [UInt8], _ position: inout Int, flush: Bool, _ out: inout UnicodeOutput) -> ConversionError? {
        var sourceIndex = state == .readCommand ? position : -1
        var nextSourceIndex = position
        var error: ConversionError?
        /// A character of a window: above U+FFFF it is 2 units.
        func write(_ c: UInt32, _ out: inout UnicodeOutput) { out.append(codePoint: c, sourceIndex) }
        modes: while true {
            if isSingleByteMode {
                if state == .readCommand {
                    // The usual bytes: ASCII, and characters of the current window.
                    while position < source.count, source[position] >= 0x20 {
                        let b = UInt32(source[position])
                        position += 1
                        nextSourceIndex += 1
                        write(b <= 0x7F ? b : dynamicOffsets[dynamicWindow] + (b & 0x7F), &out)
                        sourceIndex = nextSourceIndex
                    }
                }
                while position < source.count {
                    let byte = source[position], b = UInt32(byte)
                    position += 1
                    nextSourceIndex += 1
                    switch state {
                    case .readCommand:
                        if SCSU.isDirectControl(b) {
                            write(b, &out)
                            sourceIndex = nextSourceIndex
                            continue modes
                        } else if b >= SCSU.SC0 {
                            if b <= SCSU.SC7 {
                                dynamicWindow = Int(b - SCSU.SC0)
                                sourceIndex = nextSourceIndex
                                continue modes
                            }
                            dynamicWindow = Int(b - SCSU.SD0)
                            state = .defineOne
                        } else if b <= SCSU.SQ7 {
                            quoteWindow = Int(b - SCSU.SQ0)
                            state = .quoteOne
                        } else if b == SCSU.SDX {
                            state = .definePairOne
                        } else if b == SCSU.SQU {
                            state = .quotePairOne
                        } else if b == SCSU.SCU {
                            sourceIndex = nextSourceIndex
                            isSingleByteMode = false
                            continue modes
                        } else {
                            // The reserved command.
                            pending = [byte]
                            error = .illegalCharacter
                            break modes
                        }
                        pending = [byte]
                    case .quotePairOne:
                        byteOne = b
                        pending = [pending[0], byte]
                        state = .quotePairTwo
                    case .quotePairTwo:
                        out.append(UInt16(byteOne << 8 | b), sourceIndex)
                        sourceIndex = nextSourceIndex
                        state = .readCommand
                        continue modes
                    case .quoteOne:
                        write(b < 0x80 ? SCSU.staticOffsets[quoteWindow] + b : dynamicOffsets[quoteWindow] + (b & 0x7F), &out)
                        sourceIndex = nextSourceIndex
                        state = .readCommand
                        continue modes
                    case .definePairOne:
                        dynamicWindow = Int(b >> 5 & 7)
                        byteOne = b & 0x1F
                        pending = [pending[0], byte]
                        state = .definePairTwo
                    case .definePairTwo:
                        dynamicOffsets[dynamicWindow] = 0x10000 + (byteOne << 15 | b << 7)
                        sourceIndex = nextSourceIndex
                        state = .readCommand
                        continue modes
                    case .defineOne:
                        if b != 0 && b < SCSU.gapThreshold {
                            dynamicOffsets[dynamicWindow] = b << 7
                        } else if b >= SCSU.gapThreshold && b < SCSU.reservedStart {
                            dynamicOffsets[dynamicWindow] = (b << 7) + SCSU.gapOffset
                        } else if b >= SCSU.fixedThreshold {
                            dynamicOffsets[dynamicWindow] = SCSU.fixedOffsets[Int(b - SCSU.fixedThreshold)]
                        } else {
                            // A reserved number for a window. As in ICU4C 80, this is no error here: the next byte
                            // is read as the number, and input that ends here is "cut short".
                            pending = [pending[0], byte]
                            sourceIndex = -1
                            continue
                        }
                        sourceIndex = nextSourceIndex
                        state = .readCommand
                        continue modes
                    }
                }
                break modes
            }
            if state == .readCommand {
                // Pairs of bytes that are no command. As in ICU4C, the offsets of this loop are those of the unit before.
                while position + 1 < source.count, !(UInt32(source[position]) >= SCSU.UC0 && UInt32(source[position]) <= SCSU.Urs) {
                    out.append(UInt16(source[position]) << 8 | UInt16(source[position + 1]), sourceIndex)
                    sourceIndex = nextSourceIndex
                    nextSourceIndex += 2
                    position += 2
                }
            }
            while position < source.count {
                let byte = source[position], b = UInt32(byte)
                position += 1
                nextSourceIndex += 1
                switch state {
                case .readCommand:
                    if !(b >= SCSU.UC0 && b <= SCSU.Urs) {
                        byteOne = b
                        pending = [byte]
                        state = .quotePairTwo
                    } else if b <= SCSU.UC7 {
                        dynamicWindow = Int(b - SCSU.UC0)
                        sourceIndex = nextSourceIndex
                        isSingleByteMode = true
                        continue modes
                    } else if b <= SCSU.UD7 {
                        dynamicWindow = Int(b - SCSU.UD0)
                        isSingleByteMode = true
                        pending = [byte]
                        state = .defineOne
                        continue modes
                    } else if b == SCSU.UDX {
                        isSingleByteMode = true
                        pending = [byte]
                        state = .definePairOne
                        continue modes
                    } else if b == SCSU.UQU {
                        pending = [byte]
                        state = .quotePairOne
                    } else {
                        pending = [byte]
                        error = .illegalCharacter
                        break modes
                    }
                case .quotePairOne:
                    byteOne = b
                    pending = [pending[0], byte]
                    state = .quotePairTwo
                default:
                    out.append(UInt16(byteOne << 8 | b), sourceIndex)
                    sourceIndex = nextSourceIndex
                    state = .readCommand
                    continue modes
                }
            }
            break modes
        }
        if error != nil {
            state = .readCommand
        } else if state == .readCommand {
            pending = []
        }
        return error
    }
}

/// Unicode to SCSU.
struct SCSUFromUnicode: FromUnicodeMachine {
    var pending: UInt32 = 0
    let japanese: Bool
    var dynamicOffsets = SCSU.initialDynamicOffsets
    var isSingleByteMode = true
    var dynamicWindow = 0
    /// The windows in the order of their last use: at `nextWindowUseIndex` the one that was not used for the longest time.
    var windowUse: [Int]
    var nextWindowUseIndex = 0

    init(japanese: Bool) {
        self.japanese = japanese
        windowUse = japanese ? SCSU.initialWindowUseJapanese : SCSU.initialWindowUse
    }

    mutating func reset() { self = SCSUFromUnicode(japanese: japanese) }

    /// The window to define next: the one that was not used for the longest time.
    mutating func nextDynamicWindow() -> Int {
        let window = windowUse[nextWindowUseIndex]
        nextWindowUseIndex = (nextWindowUseIndex + 1) % 8
        return window
    }

    /// A window was used: it is now the last one in the order of use.
    mutating func use(_ window: Int) {
        var i = nextWindowUseIndex
        repeat { i = (i + 7) % 8 } while windowUse[i] != window
        var j = (i + 1) % 8
        while j != nextWindowUseIndex {
            windowUse[i] = windowUse[j]
            i = j
            j = (j + 1) % 8
        }
        windowUse[i] = window
    }

    mutating func fromUnicode(_ source: [UInt16], _ position: inout Int, flush: Bool, _ out: inout BytesOutput) -> ConversionError? {
        var currentOffset = dynamicOffsets[dynamicWindow]
        var resumed = pending != 0
        while resumed || position < source.count {
            var c: UInt32, sourceIndex = position
            if resumed {
                (c, pending, sourceIndex, resumed) = (pending, 0, -1, false)
            } else {
                c = UInt32(source[position])
                position += 1
            }
            /// The low `length` bytes of a value, the high one first.
            func write(_ value: UInt32, _ length: Int, _ out: inout BytesOutput) {
                for index in stride(from: length - 1, through: 0, by: -1) { out.append(UInt8(value >> UInt32(8 * index) & 0xFF), sourceIndex) }
            }
            var lead: UInt32 = 0, trail: UInt32 = 0
            /// A surrogate: with its partner it is one character. false: the conversion stops here.
            func pair(_ c: inout UInt32, _ machine: inout SCSUFromUnicode, _ error: inout ConversionError?) -> Bool {
                guard c & 0x400 == 0 else {
                    (machine.pending, error) = (c, .illegalCharacter)
                    return false
                }
                lead = c
                guard position < source.count else {
                    machine.pending = c
                    return false
                }
                trail = UInt32(source[position])
                guard trail & 0xFC00 == 0xDC00 else {
                    (machine.pending, error) = (c, .illegalCharacter)
                    return false
                }
                position += 1
                c = (c << 10) + trail - ((0xD800 << 10) + 0xDC00 - 0x10000)
                return true
            }
            var error: ConversionError?
            let next: UInt32? = position < source.count ? UInt32(source[position]) : nil
            if isSingleByteMode {
                if c &- 0x20 <= 0x5F || SCSU.isDirectControl(c) {
                    write(c, 1, &out)
                } else if c < 0x20 {
                    // Another control: quoted from the window of ASCII.
                    write(c | SCSU.SQ0 << 8, 2, &out)
                } else if c &- currentOffset <= 0x7F {
                    write((c - currentOffset) | 0x80, 1, &out)
                } else if c & 0xF800 == 0xD800 {
                    guard pair(&c, &self, &error) else { return error }
                    let window = SCSU.window(dynamicOffsets, c)
                    if c &- currentOffset <= 0x7F {
                        write((c - currentOffset) | 0x80, 1, &out)
                    } else if window >= 0 {
                        dynamicWindow = window
                        currentOffset = dynamicOffsets[window]
                        use(window)
                        write((SCSU.SC0 + UInt32(window)) << 8 | (c - currentOffset) | 0x80, 2, &out)
                    } else if let found = SCSU.dynamicOffset(c) {
                        // A new window above U+FFFF, with the extended command.
                        dynamicWindow = nextDynamicWindow()
                        currentOffset = found.offset
                        dynamicOffsets[dynamicWindow] = found.offset
                        use(dynamicWindow)
                        write(SCSU.SDX << 24 | UInt32(dynamicWindow) << 21 | UInt32(found.code - 0x200) << 8 | (c - currentOffset) | 0x80, 4, &out)
                    } else {
                        // No window: Unicode mode, and the 2 surrogates.
                        isSingleByteMode = false
                        write(SCSU.SCU, 1, &out)
                        write(lead << 16 | trail, 4, &out)
                    }
                } else if c < 0xA0 {
                    write((c & 0x7F) | (SCSU.SQ0 + 1) << 8, 2, &out)
                } else if c == 0xFEFF || c >= 0xFFF0 {
                    write(c | SCSU.SQU << 16, 3, &out)
                } else {
                    let window = SCSU.window(dynamicOffsets, c), fixed = SCSU.window(SCSU.staticOffsets, c)
                    if window >= 0 {
                        // Change to the window if the next character is in it too; else quote from it.
                        if next == nil || SCSU.isInOffsetWindowOrDirect(dynamicOffsets[window], next!) {
                            dynamicWindow = window
                            currentOffset = dynamicOffsets[window]
                            use(window)
                            write((SCSU.SC0 + UInt32(window)) << 8 | (c - currentOffset) | 0x80, 2, &out)
                        } else {
                            write((SCSU.SQ0 + UInt32(window)) << 8 | (c - dynamicOffsets[window]) | 0x80, 2, &out)
                        }
                    } else if fixed >= 0 {
                        write((SCSU.SQ0 + UInt32(fixed)) << 8 | (c - SCSU.staticOffsets[fixed]), 2, &out)
                    } else if let found = SCSU.dynamicOffset(c) {
                        dynamicWindow = nextDynamicWindow()
                        currentOffset = found.offset
                        dynamicOffsets[dynamicWindow] = found.offset
                        use(dynamicWindow)
                        write((SCSU.SD0 + UInt32(dynamicWindow)) << 16 | UInt32(found.code) << 8 | (c - currentOffset) | 0x80, 3, &out)
                    } else if SCSU.isIdeographLike(c) && (next == nil || SCSU.isIdeographLike(next!)) {
                        // An ideograph, and the last character or another ideograph after it: Unicode mode.
                        isSingleByteMode = false
                        write(c | SCSU.SCU << 16, 3, &out)
                    } else {
                        write(c | SCSU.SQU << 16, 3, &out)
                    }
                }
            } else if SCSU.isIdeographLike(c) {
                write(c, 2, &out)
            } else if c < 0x3400 || c >= 0xF300 {
                // A character that single-byte mode writes shorter, unless an ideograph follows.
                var done = false
                if !(next != nil && SCSU.isIdeographLike(next!)) {
                    let window = SCSU.window(dynamicOffsets, c)
                    if c &- 0x30 < 10 || c &- 0x61 < 26 || c &- 0x41 < 26 {
                        isSingleByteMode = true
                        write((SCSU.UC0 + UInt32(dynamicWindow)) << 8 | c, 2, &out)
                        done = true
                    } else if window >= 0 {
                        isSingleByteMode = true
                        dynamicWindow = window
                        currentOffset = dynamicOffsets[window]
                        use(window)
                        write((SCSU.UC0 + UInt32(window)) << 8 | (c - currentOffset) | 0x80, 2, &out)
                        done = true
                    } else if let found = SCSU.dynamicOffset(c) {
                        isSingleByteMode = true
                        dynamicWindow = nextDynamicWindow()
                        currentOffset = found.offset
                        dynamicOffsets[dynamicWindow] = found.offset
                        use(dynamicWindow)
                        write((SCSU.UD0 + UInt32(dynamicWindow)) << 16 | UInt32(found.code) << 8 | (c - currentOffset) | 0x80, 3, &out)
                        done = true
                    }
                }
                if !done { write(c, 2, &out) }
            } else if c < 0xE000 {
                guard pair(&c, &self, &error) else { return error }
                let after: UInt32? = position < source.count ? UInt32(source[position]) : nil
                let window = SCSU.window(dynamicOffsets, c)
                if window >= 0 && !(after != nil && SCSU.isIdeographLike(after!)) {
                    isSingleByteMode = true
                    dynamicWindow = window
                    currentOffset = dynamicOffsets[window]
                    use(window)
                    write((SCSU.UC0 + UInt32(window)) << 8 | (c - currentOffset) | 0x80, 2, &out)
                } else if after == lead, let found = SCSU.dynamicOffset(c) {
                    // The next character has the same lead surrogate: a new window above U+FFFF.
                    isSingleByteMode = true
                    dynamicWindow = nextDynamicWindow()
                    currentOffset = found.offset
                    dynamicOffsets[dynamicWindow] = found.offset
                    use(dynamicWindow)
                    write(SCSU.UDX << 24 | UInt32(dynamicWindow) << 21 | UInt32(found.code - 0x200) << 8 | (c - currentOffset) | 0x80, 4, &out)
                } else {
                    write(lead << 16 | trail, 4, &out)
                }
            } else {
                // U+E000...U+F2FF: its first byte would be a command.
                write(c | SCSU.UQU << 16, 3, &out)
            }
        }
        return nil
    }
}
