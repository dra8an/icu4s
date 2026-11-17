// Reading and writing little-endian numbers, and the CRC-32 of the stamp.

struct ByteReader {
    let bytes: [UInt8]

    func u8(_ at: Int) -> Int { Int(bytes[at]) }
    func u16(_ at: Int) -> Int { Int(bytes[at]) | Int(bytes[at + 1]) << 8 }
    func u32(_ at: Int) -> Int { u16(at) | u16(at + 2) << 16 }
    func slice(_ at: Int, _ count: Int) -> [UInt8] { Array(bytes[at..<at + count]) }
}

struct ByteWriter {
    var bytes: [UInt8] = []

    var count: Int { bytes.count }
    mutating func u8(_ value: Int) { bytes.append(UInt8(truncatingIfNeeded: value)) }
    mutating func u16(_ value: Int) { u8(value); u8(value >> 8) }
    mutating func u32(_ value: Int) { u16(value); u16(value >> 16) }
    mutating func append(_ more: [UInt8]) { bytes.append(contentsOf: more) }
    /// Zero bytes up to a multiple of 4.
    mutating func pad() { while bytes.count % 4 != 0 { bytes.append(0) } }
}

/// The CRC-32 of zlib (polynomial 0xEDB88320).
func crc32(_ bytes: some Sequence<UInt8>) -> Int {
    var crc: UInt32 = 0xFFFF_FFFF
    for byte in bytes {
        crc ^= UInt32(byte)
        for _ in 0..<8 { crc = crc & 1 == 1 ? crc >> 1 ^ 0xEDB8_8320 : crc >> 1 }
    }
    return Int(crc ^ 0xFFFF_FFFF)
}

/// The order of identifiers and keys in every file: by the bytes of UTF-8.
func byBytes(_ a: String, _ b: String) -> Bool { a.utf8.lexicographicallyPrecedes(b.utf8) }
