// ISCII, the Indian Script Code for Information Interchange, with versions 0 to 8 for the first script (Devanagari,
// Bengali, Gurmukhi, Gujarati, Oriya, Tamil, Telugu, Kannada, Malayalam). ICU4C: common/ucnvisci.cpp. It needs no
// data beyond its own tables (`ISCIITables`). As in ICU4C, an offset can be below -1: ICU4C writes a character that
// it held back with the place of its byte relative to the call, and ucnv_toUnicode keeps a negative one as it is.

import Converters
import TableConverters
enum ISCII {
    static let delta: UInt32 = 0x80, pnjDelta: UInt32 = 0x100, teluguDelta: UInt32 = 0x300
    static let nukta: UInt8 = 0xE9, halant: UInt8 = 0xE8, danda: UInt8 = 0xEA, inv: UInt8 = 0xD9, vowelSignE: UInt8 = 0xE0
    static let atr: UInt8 = 0xEF, ext: UInt8 = 0xF0, def: UInt8 = 0x40, pnj: UInt8 = 0x4B, dev: UInt8 = 0x42
    static let zwnj: UInt32 = 0x200C, zwj: UInt32 = 0x200D, dandaU: UInt32 = 0x0964, doubleDandaU: UInt32 = 0x0965
    static let noChar: UInt32 = 0xFFFE, missing: UInt32 = 0xFFFF
    /// lookupInitialData by version: the script (as a multiple of 0x80 from U+0900), its mask, its ISCII code.
    static let initial: [(UInt32, UInt8, UInt8)] = [(0, 0x80, 0x42), (1, 0x08, 0x43), (2, 0x40, 0x4B), (3, 0x20, 0x4A), (4, 0x10, 0x47),
                                                    (5, 0x01, 0x44), (6, 0x04, 0x45), (7, 0x04, 0x48), (8, 0x02, 0x49)]
    /// lookupTable, by the low 4 bits of the byte after ATR.
    static let lookup: [(UInt32, UInt8)] = [(0, 0), (0, 0), (0, 0x80), (1, 0x08), (5, 0x01), (6, 0x04), (1, 0x08), (4, 0x10), (7, 0x04),
                                            (8, 0x02), (3, 0x20), (2, 0x40)]
    static let vowelSignESpecial: [(UInt32, UInt32)] = [(0xA4, 0x0904)]
    static let nuktaSpecial: [(UInt32, UInt32)] = [(0xA6, 0x090C), (0xEA, 0x093D), (0xDF, 0x0944), (0xA1, 0x0950), (0xB3, 0x0958), (0xB4, 0x0959),
                                                   (0xB5, 0x095A), (0xBA, 0x095B), (0xBF, 0x095C), (0xC0, 0x095D), (0xC9, 0x095E), (0xAA, 0x0960),
                                                   (0xA7, 0x0961), (0xDB, 0x0962), (0xDC, 0x0963)]
    static let pnjMap: [UInt8] = [0, 0, 0, 0, 0, 2, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3,
                                  3, 3, 3, 3, 3, 3, 3, 3, 3, 0, 3, 3, 3, 3, 3, 3, 3, 0, 0, 0, 0, 3, 3, 0, 3, 3, 0, 0, 0, 0, 0, 2,
                                  0, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    static func isPNJConsonant(_ c: UInt32) -> Bool { c >= 0xa00 && c < 0xa50 && pnjMap[Int(c - 0xa00)] & 1 != 0 }
    static func isPNJBindiTippi(_ c: UInt32) -> Bool { c >= 0xa00 && c < 0xa50 && pnjMap[Int(c - 0xa00)] >> 1 != 0 }
}

struct ISCIIToUnicode: ToUnicodeMachine {
    let version: Int
    var pending: [UInt8] = []
    var context = ISCII.noChar, held = ISCII.missing, prevHeld: UInt32 = 0
    var currentDelta: UInt32, currentMask: UInt8
    var resetToDefault = false

    init(version: Int) {
        self.version = version
        (currentDelta, currentMask) = (ISCII.initial[version].0 * ISCII.delta, ISCII.initial[version].1)
    }

    var defaultDelta: UInt32 { ISCII.initial[version].0 * ISCII.delta }
    var defaultMask: UInt8 { ISCII.initial[version].1 }

    mutating func reset() {
        (pending, context, held, prevHeld) = ([], ISCII.noChar, ISCII.missing, 0)
        (currentDelta, currentMask) = (defaultDelta, defaultMask)
    }

    /// GET_MAPPING.
    func mapping(_ byte: UInt8) -> UInt32 {
        var unit = ISCIITables.toUnicode[Int(byte)]
        if byte > 0xA0 && ISCIITables.validity[Int(unit & 0x7F)] & currentMask == 0 {
            if currentDelta != ISCII.teluguDelta || unit != 0x0931 { unit = ISCII.missing }
        }
        return unit
    }

    /// WRITE_TO_TARGET_TO_U; `place`: ICU4C's offset relative to the call, made absolute when it is not negative.
    func write(_ unit: UInt32, _ delta: UInt32, _ place: Int, _ first: Int, _ out: inout UnicodeOutput) {
        var u = unit
        if u > 0xA0 && u != ISCII.zwj && u != ISCII.zwnj && u != ISCII.dandaU && u != ISCII.doubleDandaU { u += delta }
        out.units.append(UInt16(truncatingIfNeeded: u))
        if out.keepsOffsets { out.offsets.append(Int32(place >= 0 ? first + place : place)) }
    }

    mutating func toUnicode(_ source: [UInt8], _ position: inout Int, flush: Bool, _ out: inout UnicodeOutput) -> ConversionError? {
        let first = position
        var at = position
        defer { position = at }
        func rel(_ back: Int) -> Int { at - first - back }
        while at < source.count {
            var unit = ISCII.missing
            let byte = source[at]
            at += 1
            var error: ConversionError?
            var callback = false
            if context == UInt32(ISCII.atr) {
                if byte >= ISCII.dev && byte <= ISCII.pnj {
                    (currentDelta, currentMask) = (ISCII.lookup[Int(byte & 0x0F)].0 * ISCII.delta, ISCII.lookup[Int(byte & 0x0F)].1)
                } else if byte == ISCII.def {
                    (currentDelta, currentMask) = (defaultDelta, defaultMask)
                } else if !(byte >= 0x21 && byte <= 0x3F) {
                    error = .illegalCharacter
                    context = ISCII.noChar
                    callback = true
                }
                if !callback {
                    context = ISCII.noChar
                    continue
                }
            } else if context == UInt32(ISCII.ext) {
                if (0xA1...0xEE).contains(byte) {
                    if byte == 0xBF || byte == 0xB8 {
                        let target: UInt32 = byte == 0xBF ? 0x0970 : 0x0952
                        if ISCIITables.validity[Int(target & 0xFF)] & currentMask != 0 {
                            context = ISCII.noChar
                            if prevHeld != 0 {
                                write(prevHeld, 0, rel(1), first, &out)
                                prevHeld = 0
                            }
                            write(target, currentDelta, rel(2), first, &out)
                            continue
                        }
                    }
                    error = .invalidCharacter
                } else {
                    context = ISCII.noChar
                    error = .illegalCharacter
                }
                callback = true
            } else if context == UInt32(ISCII.inv) {
                let target: UInt32 = byte == ISCII.halant ? 0x0020 : ISCII.zwj
                if prevHeld != 0 {
                    write(prevHeld, 0, rel(1), first, &out)
                    prevHeld = 0
                }
                write(target, currentDelta, rel(2), first, &out)
                context = ISCII.noChar
            }
            if !callback {
                var handled = false
                switch byte {
                case ISCII.inv, ISCII.ext, ISCII.atr:
                    context = UInt32(byte)
                    if held != ISCII.missing {
                        if prevHeld != 0 {
                            write(prevHeld, 0, rel(1), first, &out)
                            prevHeld = 0
                        }
                        write(held, currentDelta, rel(2), first, &out)
                        held = ISCII.missing
                    }
                    continue
                case ISCII.danda:
                    if context == UInt32(ISCII.danda) {
                        unit = ISCII.doubleDandaU
                        context = ISCII.noChar
                        held = ISCII.missing
                    } else {
                        unit = mapping(byte)
                        context = UInt32(byte)
                    }
                    handled = true
                case ISCII.halant:
                    if context == UInt32(ISCII.halant) {
                        unit = ISCII.zwnj
                        context = ISCII.noChar
                    } else {
                        unit = mapping(byte)
                        context = UInt32(byte)
                    }
                    handled = true
                case 0x0A, 0x0D:
                    resetToDefault = true
                    unit = mapping(byte)
                    context = UInt32(byte)
                    handled = true
                case ISCII.vowelSignE:
                    if let special = ISCII.vowelSignESpecial.first(where: { $0.0 == context & 0xFF }),
                       ISCIITables.validity[Int(special.1 & 0xFF)] & currentMask != 0 {
                        unit = special.1
                        context = ISCII.noChar
                        held = ISCII.missing
                    } else {
                        unit = mapping(byte)
                        context = UInt32(byte)
                    }
                    handled = true
                case ISCII.nukta:
                    if context == UInt32(ISCII.halant) {
                        unit = ISCII.zwj
                        context = ISCII.noChar
                        handled = true
                    } else if currentDelta == ISCII.pnjDelta && context == 0xC0 {
                        if prevHeld != 0 {
                            write(prevHeld, 0, rel(1), first, &out)
                            prevHeld = 0
                        }
                        write(0x0A5C, 0, rel(2), first, &out)
                        write(0x0A4D, 0, rel(2), first, &out)
                        write(0x0A39, 0, rel(2), first, &out)
                        held = ISCII.missing
                        context = ISCII.noChar
                        continue
                    } else if let special = ISCII.nuktaSpecial.first(where: { $0.0 == context & 0xFF }),
                              ISCIITables.validity[Int(special.1 & 0xFF)] & currentMask != 0 {
                        unit = special.1
                        context = ISCII.noChar
                        held = ISCII.missing
                        if currentDelta == ISCII.pnjDelta {
                            if prevHeld != 0 {
                                write(prevHeld, 0, rel(1), first, &out)
                                prevHeld = 0
                            }
                            write(unit, currentDelta, rel(2), first, &out)
                            continue
                        }
                        handled = true
                    }
                default:
                    break
                }
                if !handled {
                    unit = mapping(byte)
                    context = UInt32(byte)
                }
                if held != ISCII.missing {
                    if currentDelta == ISCII.pnjDelta && prevHeld != 0 && ISCII.isPNJConsonant(prevHeld) && held + ISCII.pnjDelta == 0x0A4D
                        && unit &+ ISCII.pnjDelta == prevHeld {
                        write(0x0A71, 0, rel(3), first, &out)
                        write(prevHeld, 0, rel(3), first, &out)
                        prevHeld = 0
                        held = ISCII.missing
                        continue
                    }
                    if prevHeld != 0 {
                        write(prevHeld, 0, rel(1), first, &out)
                        prevHeld = 0
                    }
                    if currentDelta == ISCII.pnjDelta && unit &+ ISCII.pnjDelta == 0x0A02 && ISCII.isPNJBindiTippi(held + ISCII.pnjDelta) {
                        unit = 0x0A70 - ISCII.pnjDelta
                        write(held, ISCII.pnjDelta, rel(2), first, &out)
                    } else if currentDelta == ISCII.pnjDelta && unit &+ ISCII.pnjDelta == 0x0A4D && ISCII.isPNJConsonant(held + ISCII.pnjDelta) {
                        prevHeld = held + ISCII.pnjDelta
                    } else {
                        write(held, currentDelta, rel(2), first, &out)
                    }
                    held = ISCII.missing
                }
                if unit != ISCII.missing {
                    held = unit & 0xFFFF
                    if resetToDefault {
                        (currentDelta, currentMask) = (defaultDelta, defaultMask)
                        resetToDefault = false
                    }
                    continue
                }
                error = .invalidCharacter
            }
            pending = [byte]
            return error
        }
        if flush {
            if context == UInt32(ISCII.atr) || context == UInt32(ISCII.ext) || context == UInt32(ISCII.inv) {
                pending = [UInt8(context)]
                context = ISCII.noChar
            }
            if held != ISCII.missing {
                write(held, currentDelta, rel(1), first, &out)
                held = ISCII.missing
            }
        }
        return nil
    }
}

struct ISCIIFromUnicode: FromUnicodeMachine {
    let version: Int
    var pending: UInt32 = 0
    var context: UInt32 = 0, status: UInt32 = 0, firstBuffer = true
    var currentDelta: UInt32, currentMask: UInt8

    init(version: Int) {
        self.version = version
        (currentDelta, currentMask) = (ISCII.initial[version].0 * ISCII.delta, ISCII.initial[version].1)
    }

    mutating func reset() {
        (pending, context, status, firstBuffer) = (0, 0, 0, true)
        (currentDelta, currentMask) = (ISCII.initial[version].0 * ISCII.delta, ISCII.initial[version].1)
    }

    /// WRITE_TO_TARGET_FROM_U: the offset is that of the last unit read; a 3-byte value has the one before it.
    func write(_ value: UInt32, _ place: Int, _ first: Int, _ out: inout BytesOutput) {
        var offset = place
        func append(_ byte: UInt32) {
            out.bytes.append(UInt8(truncatingIfNeeded: byte))
            if out.keepsOffsets { out.offsets.append(Int32(offset >= 0 ? first + offset : offset)) }
        }
        if value <= 0xFF {
            append(value)
        } else {
            if value > 0xFFFF {
                offset -= 1
                append(value >> 16)
            }
            append(value >> 8)
            append(value)
        }
    }

    mutating func fromUnicode(_ source: [UInt16], _ position: inout Int, flush: Bool, _ out: inout BytesOutput) -> ConversionError? {
        let first = position
        var at = position
        defer { position = at }
        func rel() -> Int { at - first - 1 }
        var range = Int(currentDelta / ISCII.delta)
        var deltaChanged = false
        var c: UInt32
        if pending != 0 {
            // A lead surrogate from an earlier call (goto getTrail).
            c = pending
            pending = 0
            if at < source.count {
                if source[at] & 0xFC00 == 0xDC00 {
                    pending = (c << 10) + UInt32(source[at]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                    at += 1
                    return .invalidCharacter
                }
                pending = c
                return .illegalCharacter
            }
            pending = c
            return nil
        }
        while at < source.count {
            if status == 0x0A {
                status = 0
                write(UInt32(ISCII.atr) << 8 + UInt32(ISCII.initial[range].2), rel(), first, &out)
            }
            c = UInt32(source[at])
            at += 1
            let previousContext = context
            var target = ISCII.missing
            if c <= 0xA0 {
                status = c
                write(c, rel(), first, &out)
                continue
            }
            switch c {
            case ISCII.zwnj:
                if context != 0 {
                    context = 0
                    target = UInt32(ISCII.halant)
                } else {
                    context = 0
                    continue
                }
            case ISCII.zwj:
                target = context != 0 ? UInt32(ISCII.nukta) : UInt32(ISCII.inv)
                context = 0
            default:
                if c >= 0x900 && c <= 0xD7F {
                    if c != ISCII.dandaU && c != ISCII.doubleDandaU {
                        range = Int((c - 0x900) / ISCII.delta)
                        let newDelta = UInt32(range) * ISCII.delta
                        if newDelta != currentDelta || firstBuffer {
                            currentDelta = newDelta
                            currentMask = ISCII.initial[range].1
                            deltaChanged = true
                            firstBuffer = false
                        }
                        if currentDelta == ISCII.pnjDelta {
                            if c == 0x0A70 {
                                c = 0x0A02
                            } else if c == 0x0A71 {
                                context = 0x0A71
                            }
                        }
                        c -= currentDelta
                    }
                    // The code point is 0x00..0x7F here (or a danda, whose low byte is too).
                    target = ISCIITables.fromUnicode[Int(c & 0xFF)]
                    if ISCIITables.validity[Int(c & 0xFF)] & currentMask == 0 {
                        if currentDelta != ISCII.teluguDelta || c != 0x0931 { target = ISCII.missing }
                    }
                    if deltaChanged {
                        deltaChanged = false
                        write(UInt32(ISCII.atr) << 8 + UInt32(ISCII.initial[range].2), rel(), first, &out)
                    }
                    if currentDelta == ISCII.pnjDelta && c + ISCII.pnjDelta == 0x0A71 { continue }
                }
                context = 0
            }
            if currentDelta == ISCII.pnjDelta && previousContext == 0x0A71 && ISCII.isPNJConsonant(c &+ ISCII.pnjDelta) {
                context = 0
                target = target << 16 | UInt32(ISCII.halant) << 8 | target
                write(target, rel(), first, &out)
            } else if target != ISCII.missing {
                if target == UInt32(ISCII.halant) { context = target }
                write(target, rel(), first, &out)
            } else {
                if c & 0xF800 == 0xD800 {
                    if c & 0x400 == 0 {
                        if at < source.count {
                            if source[at] & 0xFC00 == 0xDC00 {
                                pending = (c << 10) + UInt32(source[at]) - ((0xD800 << 10) + 0xDC00 - 0x10000)
                                at += 1
                                return .invalidCharacter
                            }
                            pending = c
                            return .illegalCharacter
                        }
                        pending = c
                        return nil
                    }
                    pending = c
                    return .illegalCharacter
                }
                pending = c
                return .invalidCharacter
            }
        }
        return nil
    }
}

extension Converter {
    /// ISCII with its first script (versions 0 to 8); it needs no data. nil for another version, as in ICU4C.
    public static func iscii(version: Int) -> Converter? {
        guard (0...8).contains(version) else { return nil }
        var converter = Converter("ISCII,version=\(version)", substitute: [0x1A], to: { ISCIIToUnicode(version: version) },
                                     from: { ISCIIFromUnicode(version: version) })
        converter.unicodeSetMaker = { _ in StatefulSets.iscii }
        return converter
    }
}
