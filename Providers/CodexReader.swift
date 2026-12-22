import Core
import Foundation

struct CodexReader {
    private struct Cursor {
        var size: UInt64 = 0
        var offset: UInt64 = 0
        var modified: Date?
        var fingerprint: Int?
        var points = Set<QuotaPoint>()
        var recognized = false
        var hasRecords = false
    }

    private var cache: [UInt64: Cursor] = [:]
    private let parser = CodexParser()
    private let tokenMarker = Data("\"token_count\"".utf8)
    private let eventMarker = Data("\"event_msg\"".utf8)
    private let sessionMarker = Data("\"session_meta\"".utf8)
    private let limit: UInt64 = 512 * 1024

    mutating func read(_ files: [URL], now: Date) throws -> Set<QuotaPoint> {
        var next: [UInt64: Cursor] = [:]
        for url in files {
            try Task.checkCancellation()
            let fd = open(url.path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
            guard fd >= 0 else {
                if errno == ENOENT { continue }
                throw errno == EACCES || errno == EPERM ? SourceStatus.denied : .failed
            }
            let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
            defer { try? handle.close() }
            var metadata = stat()
            guard fstat(fd, &metadata) == 0, metadata.st_mode & S_IFMT == S_IFREG else { continue }
            let id = UInt64(metadata.st_ino)
            let size = UInt64(metadata.st_size)
            #if os(macOS)
            let stamp = metadata.st_mtimespec
            #else
            let stamp = metadata.st_mtim
            #endif
            let modified = Date(timeIntervalSince1970: Double(stamp.tv_sec) + Double(stamp.tv_nsec) / 1e9)
            var cursor = cache[id] ?? Cursor()
            if cursor.size != size || cursor.modified != modified {
                try update(&cursor, handle: handle, file: id, size: size, now: now)
                cursor.modified = modified
            }
            next[id] = cursor
        }
        cache = next
        let points = Set(next.values.flatMap(\.points))
        if points.isEmpty && !next.values.contains(where: \.recognized) && next.values.contains(where: \.hasRecords) {
            throw SourceStatus.unsupported
        }
        return points
    }

    private func update(_ cursor: inout Cursor, handle: FileHandle, file: UInt64, size: UInt64, now: Date) throws {
        func fingerprint(_ end: UInt64) throws -> Int {
            let count = min(128, end)
            try handle.seek(toOffset: end - count)
            return try handle.read(upToCount: Int(count)).hashValue
        }
        if size <= cursor.size || size - cursor.offset > limit || cursor.offset == 0 {
            cursor = Cursor()
        } else if try fingerprint(cursor.offset) != cursor.fingerprint {
            cursor = Cursor()
        }
        let start = max(cursor.offset, size - min(size, limit))
        try handle.seek(toOffset: start)
        let bytes = try handle.read(upToCount: Int(size - start)) ?? Data()
        var index = bytes.startIndex
        if start > cursor.offset {
            guard let newline = bytes.firstIndex(of: 10) else {
                cursor.size = size
                return
            }
            index = newline + 1
        }
        while let end = bytes[index...].firstIndex(of: 10) {
            try Task.checkCancellation()
            defer { index = end + 1 }
            guard end > index else { continue }
            cursor.hasRecords = true
            let line = bytes[index..<end]
            if !cursor.recognized && line.range(of: sessionMarker) != nil {
                cursor.recognized = parser.isSessionHeader(line)
            }
            guard line.range(of: tokenMarker) != nil, line.range(of: eventMarker) != nil,
                  let points = parser.parse(line, file: file, now: now) else { continue }
            cursor.recognized = true
            cursor.points.formUnion(points)
        }
        cursor.offset = start + UInt64(index)
        cursor.size = size
        cursor.fingerprint = try fingerprint(cursor.offset)
        if cursor.points.count > 1024 {
            cursor.points = Set(cursor.points.sorted { $0.time > $1.time }.prefix(1024))
        }
    }
}
