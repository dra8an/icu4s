#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// Writes each request for data to the file that ICU4S_RECORD names.
/// This is the "test run" source of the manifest. With no ICU4S_RECORD, it does nothing.
package enum Recorder {
    nonisolated(unsafe) private static let file: UnsafeMutablePointer<FILE>? = {
        guard let path = getenv("ICU4S_RECORD") else { return nil }
        return fopen(path, "a")
    }()

    package static var isOn: Bool { file != nil }

    package static func write(_ line: String) {
        guard let file else { return }
        fputs(line + "\n", file)
        fflush(file)
    }
}
