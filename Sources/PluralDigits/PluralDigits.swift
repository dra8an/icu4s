// The plural operands of a number's digits (overnight T4, decision 199): a module of its own, linked only by the modules
// that make operands from digits (Numbers, Plurals), so that Core, which every app has, does not carry this code; and
// one copy of it for both (emitted into each of them, it was in both). Package API only: no product.

import Core

extension PluralOperands {
    /// The value of digits and the power of 10 of the last one, as a Double, correctly rounded as parsing their text
    /// gives it. With at most 15 digits and a power of 10 from -22 to 22, both numbers are exact in a Double and one
    /// multiplication or division rounds correctly (Clinger's fast path); else the text is parsed (S2, 2026-11-24: it
    /// was parsed for every number).
    package static func value(_ digits: UnsafeBufferPointer<UInt8>, _ scale: Int) -> Double {
        if digits.isEmpty { return 0 }
        if digits.count <= 15 && scale >= -22 && scale <= 22 {
            var m: UInt64 = 0
            for d in digits { m = m * 10 + UInt64(d) }
            var power = 1.0
            for _ in 0..<abs(scale) { power *= 10 }
            return scale >= 0 ? Double(m) * power : Double(m) / power
        }
        return Double(String(decoding: digits.map { $0 + 48 }, as: UTF8.self) + "e\(scale)") ?? 0
    }

    /// From the digits of a number, the most significant first, and the power of 10 of the last digit.
    /// `visibleFraction`: the digits after the decimal point that the text of the number shows. The digits are read in
    /// place (S2, 2026-11-24: the caller made an array of them for every number).
    package init(digits: UnsafeBufferPointer<UInt8>, scale: Int, visibleFraction: Int, exponent: Int = 0) {
        let n = PluralOperands.value(digits, scale)
        func digit(_ magnitude: Int) -> UInt64 {
            let index = digits.count - 1 - (magnitude - scale)
            return index >= 0 && index < digits.count ? UInt64(digits[index]) : 0
        }
        // As ICU4C: at most 18 digits before the decimal point.
        var i: UInt64 = 0
        var magnitude = min(scale + digits.count - 1, 17)
        while magnitude >= 0 {
            i = i * 10 + digit(magnitude)
            magnitude -= 1
        }
        let v = max(visibleFraction, 0)
        let w = digits.isEmpty ? 0 : max(0, -scale)
        var f: UInt64 = 0
        magnitude = -1
        while magnitude >= -v, f <= 1_000_000_000_000_000_000 {
            f = f * 10 + digit(magnitude)
            magnitude -= 1
        }
        var t = f
        while t > 0 && t % 10 == 0 { t /= 10 }
        self.init(n: n, i: i, v: v, w: w, f: f, t: t, e: exponent)
    }
}
