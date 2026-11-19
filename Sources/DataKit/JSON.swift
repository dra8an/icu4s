// A small JSON value, and the one written form of the manifest:
// sorted names, 2 spaces, one final line break. The same bytes as
// json.dumps(value, indent=2, sort_keys=True, ensure_ascii=False) + "\n" of Python.

import Foundation

public indirect enum JSON: Equatable, Sendable {
    case null
    case bool(Bool)
    case number(Int)
    case string(String)
    case array([JSON])
    case object([String: JSON])

    public static func parse(_ text: String) throws -> JSON {
        let value: Any
        do {
            value = try JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed])
        } catch {
            throw ManifestError("not JSON: \(error.localizedDescription)")
        }
        return try convert(value)
    }

    private static func convert(_ value: Any) throws -> JSON {
        switch value {
        case is NSNull:
            return .null
        case let number as NSNumber:
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return .bool(number.boolValue) }
            guard Double(number.intValue) == number.doubleValue else { throw ManifestError("a number that is not whole: \(number)") }
            return .number(number.intValue)
        case let string as String:
            return .string(string)
        case let array as [Any]:
            return .array(try array.map(convert))
        case let object as [String: Any]:
            return .object(try object.mapValues(convert))
        default:
            throw ManifestError("a JSON value of an unknown type")
        }
    }

    public func written() -> String {
        var out = ""
        write(into: &out, indent: 0)
        return out + "\n"
    }

    private func write(into out: inout String, indent: Int) {
        let inner = String(repeating: " ", count: indent + 2), outer = String(repeating: " ", count: indent)
        switch self {
        case .null: out += "null"
        case .bool(let value): out += value ? "true" : "false"
        case .number(let value): out += String(value)
        case .string(let value): out += JSON.quoted(value)
        case .array(let items):
            if items.isEmpty { out += "[]"; return }
            out += "[\n"
            for (index, item) in items.enumerated() {
                out += inner
                item.write(into: &out, indent: indent + 2)
                out += index == items.count - 1 ? "\n" : ",\n"
            }
            out += outer + "]"
        case .object(let members):
            if members.isEmpty { out += "{}"; return }
            out += "{\n"
            let names = members.keys.sorted(by: byBytes)
            for (index, name) in names.enumerated() {
                out += inner + JSON.quoted(name) + ": "
                members[name]!.write(into: &out, indent: indent + 2)
                out += index == names.count - 1 ? "\n" : ",\n"
            }
            out += outer + "}"
        }
    }

    static func quoted(_ text: String) -> String {
        var out = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            case "\u{8}": out += "\\b"
            case "\u{C}": out += "\\f"
            default:
                if scalar.value < 0x20 {
                    out += "\\u" + String(format: "%04x", scalar.value)
                } else {
                    out.unicodeScalars.append(scalar)
                }
            }
        }
        return out + "\""
    }
}
