import Foundation

@main struct DiskIndexTests {
    static func main() throws {
        let fm=FileManager.default
        let arena=fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent("Orbita-Index-"+UUID().uuidString)
        let root=arena.appendingPathComponent("home")
        let nested=root.appendingPathComponent("one/two/three")
        let original=nested.appendingPathComponent("original.txt")
        let empty=nested.appendingPathComponent("empty.txt")
        defer {try? fm.removeItem(at:arena)}
        try fm.createDirectory(at:nested,withIntermediateDirectories:true)
        try Data(repeating:1,count:41_000).write(to:original)
        try Data().write(to:empty)
        try fm.createSymbolicLink(at:root.appendingPathComponent("loop"),withDestinationURL:root)
        var progress=[String]()
        let index=DiskIndex(roots:[root]) {progress.append($0)}!
        precondition(progress==["home"])
        let rootRows=index.entries(in:nil)
        precondition(rootRows.count==1 && rootRows[0].url.path==root.path && rootRows[0].bytes >= 41_000)
        precondition(index.entries(in:root).map{$0.url.lastPathComponent}==["one"])
        let rows=index.entries(in:nested)
        precondition(rows.map{$0.url.lastPathComponent}==["original.txt","empty.txt"])
        precondition(rows[1].bytes==0)
        let later=nested.appendingPathComponent("later.txt")
        try FileManager.default.moveItem(at:original,to:later)
        try Data([2]).write(to:original)
        precondition(index.entries(in:nested).first?.identity==rows[0].identity)
        precondition(!index.entries(in:nested).contains{$0.url.path==later.path})
        let refreshed=DiskIndex(roots:[root])!
        precondition(refreshed.entries(in:nested).count==3)
        precondition(refreshed.entries(in:nested).first(where:{$0.url.path==original.path})?.identity != rows[0].identity)
        print("OK · index, nested sizes, empty files, no links, refresh and file identity")
    }
}
