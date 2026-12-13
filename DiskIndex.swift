import Foundation
import Darwin
import SQLite3

// Lives for one analysis and is never saved as part of user data.
final class DiskIndex: @unchecked Sendable {
    private var db: OpaquePointer?
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    private let roots: [URL]

    init?(roots: [URL], progress: ((String) -> Void)? = nil) {
        self.roots = roots
        guard sqlite3_open_v2("", &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK,
              exec("PRAGMA cache_size=-8192; CREATE TABLE items(parent TEXT, name TEXT, bytes INTEGER, folder INTEGER, fileID TEXT); BEGIN;") else { return nil }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "INSERT INTO items VALUES(?,?,?,?,?)", -1, &stmt, nil) == SQLITE_OK else { return nil }
        var ok = true
        var seen = Set<String>()
        func size(_ info: stat) -> Int64 {
            let mode = info.st_mode & S_IFMT
            if (mode == S_IFREG || mode == S_IFLNK) && info.st_nlink > 1 {
                let key = "\(info.st_dev):\(info.st_ino)"
                if !seen.insert(key).inserted { return 0 }
            }
            return Int64(info.st_blocks) * 512
        }
        func add(_ path: String, _ bytes: Int64, _ directory: Bool, _ info: stat) {
            let identity="\(info.st_dev)-\(info.st_ino)-\(info.st_birthtimespec.tv_sec)-\(info.st_birthtimespec.tv_nsec)"
            let ns = path as NSString
            sqlite3_reset(stmt); sqlite3_clear_bindings(stmt)
            sqlite3_bind_text(stmt, 1, ns.deletingLastPathComponent, -1, Self.transient)
            sqlite3_bind_text(stmt, 2, ns.lastPathComponent, -1, Self.transient)
            sqlite3_bind_int64(stmt, 3, bytes)
            sqlite3_bind_int(stmt, 4, directory ? 1 : 0)
            sqlite3_bind_text(stmt, 5, identity, -1, Self.transient)
            if sqlite3_step(stmt) != SQLITE_DONE { ok = false }
        }
        let fm = FileManager.default
        for url in self.roots {
            progress?(url.lastPathComponent)
            var rootInfo = stat()
            guard lstat(url.path, &rootInfo) == 0, rootInfo.st_mode & S_IFMT == S_IFDIR else { continue }
            var stack = [(path: url.path, bytes: size(rootInfo), info: rootInfo)]
            if let files = fm.enumerator(at: url, includingPropertiesForKeys: [], options: [], errorHandler: { _,_ in true }) {
                var prefix:String?
                while let entry = files.nextObject() as? URL, ok {
                    let actual=entry.path
                    if prefix==nil {prefix=(actual as NSString).deletingLastPathComponent+"/"}
                    guard let prefix,actual.hasPrefix(prefix) else {files.skipDescendants();continue}
                    let path=url.path+"/"+actual.dropFirst(prefix.count)
                    let parent=(path as NSString).deletingLastPathComponent
                    while stack.count > 1 && stack.last?.path != parent {
                        let group = stack.removeLast()
                        stack[stack.count-1].bytes += group.bytes
                        add(group.path, group.bytes, true, group.info)
                    }
                    guard stack.last?.path == parent else { files.skipDescendants(); continue }
                    var info = stat()
                    guard lstat(actual, &info) == 0, info.st_dev == rootInfo.st_dev else { files.skipDescendants(); continue }
                    let mode = info.st_mode & S_IFMT
                    guard mode == S_IFDIR || mode == S_IFREG else { files.skipDescendants(); continue }
                    let bytes = size(info)
                    if mode == S_IFDIR { stack.append((path, bytes, info)) }
                    else { stack[stack.count-1].bytes += bytes; add(path, bytes, false, info) }
                }
            }
            while let group = stack.popLast() {
                if !stack.isEmpty { stack[stack.count-1].bytes += group.bytes }
                add(group.path, group.bytes, true, group.info)
            }
        }
        sqlite3_finalize(stmt)
        guard ok, exec("COMMIT; CREATE INDEX by_parent ON items(parent);") else { return nil }
    }
    deinit { sqlite3_close(db) }
    private func exec(_ sql: String) -> Bool { sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK }

    func entries(in folder: URL?) -> [(url: URL, bytes: Int64, directory: Bool, identity: String)] {
        let sql = "SELECT name, bytes, folder, fileID FROM items WHERE parent=? ORDER BY bytes DESC, name"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        func select(_ parent: URL, only name: String? = nil) -> [(URL,Int64,Bool,String)] {
            sqlite3_reset(stmt); sqlite3_clear_bindings(stmt)
            sqlite3_bind_text(stmt, 1, parent.path, -1, Self.transient)
            var rows = [(URL,Int64,Bool,String)]()
            while sqlite3_step(stmt) == SQLITE_ROW, let raw = sqlite3_column_text(stmt, 0), let fileID = sqlite3_column_text(stmt, 3) {
                let n = String(cString: raw)
                if name == nil || name == n {
                    let directory = sqlite3_column_int(stmt,2) == 1
                    rows.append((parent.appendingPathComponent(n,isDirectory:directory),sqlite3_column_int64(stmt,1),directory,String(cString:fileID)))
                }
            }
            return rows
        }
        if let folder { return select(folder) }
        return roots.flatMap { select($0.deletingLastPathComponent(), only: $0.lastPathComponent) }.sorted { $0.1 > $1.1 }
    }
}
