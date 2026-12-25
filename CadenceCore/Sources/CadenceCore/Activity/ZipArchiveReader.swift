import Foundation

/// Reads the entries of a zip file without unpacking it all: a Strava archive
/// can be hundreds of megabytes, mostly photos that are not needed.
public struct ZipArchiveReader: Sendable {
    public struct Entry: Equatable, Sendable {
        public let path: String
        fileprivate let method: UInt16
        fileprivate let compressedSize: Int
        public let size: Int
        fileprivate let headerOffset: Int
        public var isDirectory: Bool { path.hasSuffix("/") }
    }

    public enum Failure: Error, Equatable { case notAZip, damaged, unsupported }

    public let entries: [Entry]
    private let data: Data

    public static func isZip(_ data: Data) -> Bool { data.prefix(4).elementsEqual([0x50, 0x4B, 0x03, 0x04]) }

    public init(_ data: Data) throws {
        guard Self.isZip(data) else { throw Failure.notAZip }
        self.data = data
        let bytes = Bytes(data)
        // The directory's own record sits at the end, before an optional comment.
        var end = data.count - 22
        let earliest = max(0, data.count - 22 - 65_535)
        while end >= earliest, bytes.u32(end) != 0x0605_4B50 { end -= 1 }
        guard end >= earliest, end >= 0 else { throw Failure.damaged }
        // Clamped throughout: `Int` has 32 bits on some Apple Watches.
        var count = Int(bytes.u16(end + 10)), offset = Int(clamping: bytes.u32(end + 16))
        if count == 0xFFFF || bytes.u32(end + 16) == .max {
            // Zip64, used by archives over 4 GB or 65,535 files.
            guard end >= 20, bytes.u32(end - 20) == 0x0706_4B50 else { throw Failure.damaged }
            let record = Int(clamping: bytes.u64(end - 12))
            guard bytes.has(record, 56), bytes.u32(record) == 0x0606_4B50 else { throw Failure.damaged }
            count = Int(clamping: bytes.u64(record + 32))
            offset = Int(clamping: bytes.u64(record + 48))
        }
        var found: [Entry] = []
        for _ in 0..<count {
            guard bytes.has(offset, 46), bytes.u32(offset) == 0x0201_4B50 else { throw Failure.damaged }
            let nameLength = Int(bytes.u16(offset + 28)), extraLength = Int(bytes.u16(offset + 30))
            let commentLength = Int(bytes.u16(offset + 32))
            guard bytes.has(offset + 46, nameLength + extraLength + commentLength) else { throw Failure.damaged }
            let start = data.startIndex + offset + 46
            let path = String(decoding: data[start..<(start + nameLength)], as: UTF8.self)
            let stated = (compressed: bytes.u32(offset + 20), size: bytes.u32(offset + 24), header: bytes.u32(offset + 42))
            var compressed = Int(clamping: stated.compressed), size = Int(clamping: stated.size)
            var header = Int(clamping: stated.header)
            var extra = offset + 46 + nameLength
            let extraEnd = extra + extraLength
            while extra + 4 <= extraEnd {
                let id = bytes.u16(extra), length = Int(bytes.u16(extra + 2))
                if id == 1, extra + 4 + length <= extraEnd {
                    var field = extra + 4
                    func next() -> Int { defer { field += 8 }; return Int(clamping: bytes.u64(field)) }
                    if stated.size == .max, field + 8 <= extraEnd { size = next() }
                    if stated.compressed == .max, field + 8 <= extraEnd { compressed = next() }
                    if stated.header == .max, field + 8 <= extraEnd { header = next() }
                }
                extra += 4 + length
            }
            found.append(Entry(path: path, method: bytes.u16(offset + 10), compressedSize: compressed,
                               size: size, headerOffset: header))
            offset += 46 + nameLength + extraLength + commentLength
        }
        entries = found
    }

    public func contents(of entry: Entry) throws -> Data {
        let bytes = Bytes(data), header = entry.headerOffset
        guard bytes.has(header, 30), bytes.u32(header) == 0x0403_4B50 else { throw Failure.damaged }
        let from = header + 30 + Int(bytes.u16(header + 26)) + Int(bytes.u16(header + 28))
        guard entry.compressedSize >= 0, bytes.has(from, entry.compressedSize) else { throw Failure.damaged }
        let start = data.startIndex + from
        let packed = data[start..<(start + entry.compressedSize)]
        switch entry.method {
        case 0: return Data(packed)
        case 8:
            #if canImport(Compression)
            return try DataCompression.rawInflate(Data(packed), expectedSize: entry.size)
            #else
            throw Failure.unsupported
            #endif
        default: throw Failure.unsupported
        }
    }

    private struct Bytes {
        let data: Data
        init(_ data: Data) { self.data = data }
        func has(_ offset: Int, _ count: Int) -> Bool {
            offset >= 0 && count >= 0 && offset <= data.count && count <= data.count - offset
        }
        private func value(_ offset: Int, _ count: Int) -> UInt64 {
            guard has(offset, count) else { return 0 }
            return (0..<count).reduce(0) { $0 | UInt64(data[data.startIndex + offset + $1]) << UInt64($1 * 8) }
        }
        func u16(_ offset: Int) -> UInt16 { UInt16(value(offset, 2)) }
        func u32(_ offset: Int) -> UInt32 { UInt32(value(offset, 4)) }
        func u64(_ offset: Int) -> UInt64 { value(offset, 8) }
    }
}
