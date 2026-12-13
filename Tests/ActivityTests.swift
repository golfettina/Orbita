import Foundation
let fm=FileManager.default
typealias Record=[String:Any]

@main struct ActivityTests {
 static func main() throws {
    let user=URL(fileURLWithPath:"/Users/prova")
    let app=user.appendingPathComponent("Programs/Orbita.app")
    for path in ["Library","Library/Application Support",".Trash","Documents","Programs","Programs/Orbita.app","Library/Keychains/keychain"] {
        precondition(diskRestriction(user.appendingPathComponent(path),user:user,app:app) != nil)
    }
    precondition(diskRestriction(URL(fileURLWithPath:"/Library"),user:user,app:app) != nil)
    precondition(diskRestriction(user.appendingPathComponent("Library/Application Support/Crest"),user:user,app:app)==nil)
    let dir=fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
    let trash=dir.appendingPathComponent("Bin")
    try fm.createDirectory(at:trash,withIntermediateDirectories:true)
    defer {try? fm.removeItem(at:dir)}
    let log=ActivityLog(base:dir,trash:trash)
    let file=trash.appendingPathComponent("Test")
    let target=dir.appendingPathComponent("Test")
    try Data("original".utf8).write(to:file)
    let saved=RecycledItem(source:target.path,destination:file.path,identity:ActivityLog.identity(file)!,bytes:8)
    precondition(log.record("disk",items:[saved]))
    let loaded=ActivityLog(base:dir,trash:trash)
    let row=try loaded.inventory()[0]
    precondition(row["source"] as? String==target.path)
    try Data("other".utf8).write(to:target)
    do {try loaded.restore(row);fatalError("collision")} catch {precondition((error as NSError).code==Int(EEXIST))}
    let other=try Data(contentsOf:target)
    precondition(other==Data("other".utf8))
    try fm.moveItem(at:target,to:dir.appendingPathComponent("Other"))
    try loaded.restore(row)
    let original=try Data(contentsOf:target)
    precondition(original==Data("original".utf8))
    try Data("replacement".utf8).write(to:file)
    let fresh=try loaded.inventory()
    precondition(fresh[0]["source"]==nil)
    do {try loaded.restore(row);fatalError("stale")} catch {}
    precondition(loaded.entries.count==2)
    print("OK · persistence, restore, collision, replaced file")
 }
}
