// The simple formatter of ICU: "{0} ({2}: {1})" with the values in the places (SimpleFormatter of ICU4C), with the quotes
// of ICU ('{' and '' ). In the core: numbers, units, dates and names all use it.

/// The text of `format` with `values` in the places {0}, {1}, ...
@usableFromInline
package func icuSimpleFormat(_ format: String, _ values: [String]) -> String {
    var out = ""
    let scalars = Array(format.unicodeScalars)
    var index = 0, quoted = false
    while index < scalars.count {
        let scalar = scalars[index]
        let next: UnicodeScalar? = index + 1 < scalars.count ? scalars[index + 1] : nil
        if quoted {
            if scalar == "'" { quoted = false } else { out.unicodeScalars.append(scalar) }
            index += 1
        } else if scalar == "'", next == "'" {
            out += "'"
            index += 2
        } else if scalar == "'", next == "{" || next == "}" {
            quoted = true
            index += 1
        } else if scalar == "{", index + 2 < scalars.count, scalars[index + 2] == "}", let digit = next, digit.value >= 48, digit.value <= 57,
                  Int(digit.value) - 48 < values.count {
            out += values[Int(digit.value) - 48]
            index += 3
        } else {
            out.unicodeScalars.append(scalar)
            index += 1
        }
    }
    return out
}
