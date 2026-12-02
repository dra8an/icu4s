// The sets of the code points of the converters with states (ucnv_getUnicodeSet; overnight T11: moved from the product
// Converters).

import Converters
import Core
import TableConverters

extension ISO2022Setup {
    /// _ISO_2022_GetUnicodeSet.
    func unicodeSet(_ kind: UnicodeSetKind) -> ConverterUnicodeSet {
        var builder = UnicodeSetBuilder()
        switch self.kind {
        case .jp:
            builder.add(0xa5)
            builder.add(0x203e)
            builder.add(CS.jpMasks[version] & CS.mask(CS.iso88591) != 0 ? 0...0xff : 0...0x7f)
            if version == 3 || version == 4 || kind == .roundtripAndFallback { builder.add(0xff61...0xff9f) }
        case .cn:
            builder.add(0...0x7f)
        case .kr:
            korean!.addUnicodeSet(&builder, kind)
        }
        for (number, table) in tables.pairs where !(self.kind == .kr && number == 0) {
            let filter: SetFilter
            if self.kind == .jp && number == CS.jisx208 {
                filter = .shiftJIS
            } else if self.kind == .cn && version == 0 && number == CS.cns11643 {
                filter = .iso2022CN
            } else if self.kind == .jp && number == CS.ksc5601 {
                filter = .gr94DBCS
            } else {
                filter = .none
            }
            table.addUnicodeSet(&builder, kind, filter)
        }
        // ISO 2022 does not convert SO, SI, ESC and the C1 controls.
        builder.remove(0x0e)
        builder.remove(0x0f)
        builder.remove(0x1b)
        builder.remove(0x80...0x9f)
        return builder.set
    }
}

enum StatefulSets {
    /// _HZ_GetUnicodeSet.
    static func hz(_ gb: MBCSTable, _ kind: UnicodeSetKind) -> ConverterUnicodeSet {
        var builder = UnicodeSetBuilder()
        builder.add(0...0x7f)
        gb.addUnicodeSet(&builder, kind, .hz)
        return builder.set
    }

    /// _ISCIIGetUnicodeSet.
    static let iscii: ConverterUnicodeSet = {
        var builder = UnicodeSetBuilder()
        builder.add(0...0xA0)
        for script in 0...8 {
            let mask = ISCII.initial[script].1
            for index in 0..<0x80 where ISCIITables.validity[index] & mask != 0 || (script == 6 && index == 0x31) {
                builder.add(UInt32(index + script * 0x80 + 0x900))
            }
        }
        for c: UInt32 in [0x0964, 0x0965, 0x200C, 0x200D] { builder.add(c) }
        return builder.set
    }()

    /// _CompoundText_GetUnicodeSet.
    static func compoundText(_ tables: [Int: MBCSTable], _ kind: UnicodeSetKind) -> ConverterUnicodeSet {
        var builder = UnicodeSetBuilder()
        for i in 1..<20 { tables[i]!.addUnicodeSet(&builder, kind) }
        for c: UInt32 in [0, 9, 0xA] { builder.add(c) }
        builder.add(0x20...0x7F)
        builder.add(0xA0...0xFF)
        return builder.set
    }
}
