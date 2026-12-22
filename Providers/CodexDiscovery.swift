import Core
import Foundation

struct CodexDiscovery {
    let root: URL

    static var local: Self {
        let home = ProcessInfo.processInfo.environment["CODEX_HOME"]
        let base = home.flatMap { $0.hasPrefix("/") ? URL(fileURLWithPath: $0) : nil }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
        return Self(root: base.appendingPathComponent("sessions"))
    }

    func recentFiles() throws -> [URL] {
        var candidates: [(URL, Date)] = []
        var remaining = 32
        func visit(_ folder: URL, depth: Int) throws {
            try Task.checkCancellation()
            guard remaining > 0 else { return }
            remaining -= 1
            guard let directory = opendir(folder.path) else {
                switch errno {
                case ENOENT:
                    if depth == 0 { throw SourceStatus.missing }
                    return
                case EACCES, EPERM: throw SourceStatus.denied
                default: throw SourceStatus.failed
                }
            }
            defer { closedir(directory) }
            var folders: [URL] = []
            for _ in 0..<2048 {
                try Task.checkCancellation()
                errno = 0
                guard let item = readdir(directory) else {
                    if errno != 0 { throw SourceStatus.failed }
                    break
                }
                let name = withUnsafeBytes(of: item.pointee.d_name) {
                    String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
                }
                guard !name.hasPrefix(".") else { continue }
                let entry = folder.appendingPathComponent(name, isDirectory: false)
                guard entry.pathExtension == "jsonl" || (depth < 3 && name.allSatisfy(\.isNumber)) else { continue }
                let info: URLResourceValues
                do {
                    info = try entry.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey, .contentModificationDateKey])
                } catch CocoaError.fileReadNoSuchFile {
                    continue
                }
                guard info.isSymbolicLink != true else { continue }
                if info.isDirectory == true {
                    if depth < 3 && name.allSatisfy(\.isNumber) { folders.append(entry) }
                } else if entry.pathExtension == "jsonl" {
                    candidates.append((entry, info.contentModificationDate ?? .distantPast))
                }
            }
            for child in folders.sorted(by: { $0.lastPathComponent > $1.lastPathComponent }) {
                guard remaining > 0, candidates.count < 64 else { break }
                try visit(child, depth: depth + 1)
            }
        }
        try visit(root, depth: 0)
        return candidates.sorted { $0.1 > $1.1 }.prefix(16).map(\.0)
    }
}
