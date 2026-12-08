// The operations of ICU4X's decimal tests on DecimalNumber (decision 109): for DecimalNumberTests (the cases of
// ICU4X's tests) and `icu4s-verify decimal` (the comparison with ICU4X's Decimal, overnight T28).

import Numbers

public enum DecimalCases {
    static func roundingMode(_ name: Substring) -> RoundingMode {
        switch name {
        case "Ceil": return .ceiling
        case "Floor": return .floor
        case "Expand": return .up
        case "Trunc": return .down
        case "HalfExpand": return .halfUp
        case "HalfTrunc": return .halfDown
        case "HalfEven": return .halfEven
        case "HalfCeil": return .halfCeiling
        case "HalfFloor": return .halfFloor
        default: fatalError("rounding mode \(name)")
        }
    }

    static func increment(_ name: Substring) -> DecimalNumber.RoundingIncrement {
        switch name {
        case "MultiplesOf1": return .multiplesOf1
        case "MultiplesOf2": return .multiplesOf2
        case "MultiplesOf5": return .multiplesOf5
        case "MultiplesOf25": return .multiplesOf25
        default: fatalError("increment \(name)")
        }
    }

    /// One operation of a case on a number: "round_with_mode -1 HalfCeil".
    public static func apply(_ operation: Substring, to number: inout DecimalNumber) {
        let parts = operation.split(separator: " ")
        let position = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
        switch parts[0] {
        case "ceil": number.round(at: position, mode: .ceiling)
        case "floor": number.round(at: position, mode: .floor)
        case "expand": number.round(at: position, mode: .up)
        case "trunc": number.round(at: position, mode: .down)
        case "round": number.round(at: position)
        case "round_with_mode": number.round(at: position, mode: roundingMode(parts[2]))
        case "round_with_mode_and_increment": number.round(at: position, mode: roundingMode(parts[2]), increment: increment(parts[3]))
        case "multiply_pow10": number.multiplyPow10(position)
        case "pad_start": number.padStart(position)
        case "pad_end": number.padEnd(position)
        case "set_max_position": number.setMaxPosition(position)
        case "trim_start": number.trimStart()
        case "trim_end": number.trimEnd()
        case "trim_end_if_integer": number.trimEndIfInteger()
        case "sign_display": number.applySignDisplay(signDisplay(parts[1]))
        default: fatalError("operation \(operation)")
        }
    }

    static func signDisplay(_ name: Substring) -> SignDisplay {
        switch name {
        case "Auto": return .auto
        case "Never": return .never
        case "Always": return .always
        case "ExceptZero": return .exceptZero
        case "Negative": return .negative
        default: fatalError("sign display \(name)")
        }
    }
}
