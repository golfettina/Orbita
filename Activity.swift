import Cocoa

// Only indexed user content can be moved from the disk map.
func diskRestriction(_ url:URL, user:URL, app:URL)->String? {
    let path=url.standardizedFileURL.path
    guard path.hasPrefix(user.path+"/") else {return "Posizione di sistema protetta"}
    let relative=String(path.dropFirst(user.path.count+1))
    let fixed=["Library","Desktop","Downloads","Documents","Movies","Music","Pictures","Public","Applications","Library/Application Support","Library/Caches","Library/Logs","Library/Preferences","Library/Containers","Library/Group Containers","Library/CloudStorage","Library/Mobile Documents","Library/Keychains","Library/Mail","Library/Messages","Library/Application Support/Orbita"]
    if fixed.contains(relative) || relative==".Trash" || relative.hasPrefix(".Trash/") || relative.hasPrefix("Library/Application Support/Orbita/") || relative.hasPrefix("Library/Keychains/") {return "Cartella protetta"}
    if path==app.path || app.path.hasPrefix(path+"/") || path.hasPrefix(app.path+"/") {return "Orbita è in uso"}
    if url.pathExtension.lowercased()=="app" {return "Usa la sezione App per disinstallare"}
    return nil
}

struct RecycledItem: Codable {
    let source:String
    let destination:String
    let identity:String
    let bytes:Int64
}

struct ActivityEntry: Codable {
    let time:Double
    let kind:String
    let note:String
    let items:[RecycledItem]
    let failed:Bool
}

final class ActivityLog {
    let trash:URL
    let file:URL
    private(set) var entries:[ActivityEntry]
    init(base:URL,trash:URL){
        self.trash=trash
        file=base.appendingPathComponent("activity.json")
        entries=(try? JSONDecoder().decode([ActivityEntry].self,from:Data(contentsOf:file))) ?? []
    }
    static func identity(_ url:URL)->String? {
        var st=stat()
        guard lstat(url.path,&st)==0,(st.st_mode & S_IFMT) != S_IFLNK else {return nil}
        return "\(st.st_dev)-\(st.st_ino)-\(st.st_birthtimespec.tv_sec)-\(st.st_birthtimespec.tv_nsec)"
    }
    @discardableResult
    func record(_ kind:String,note:String="",items:[RecycledItem]=[],failed:Bool=false)->Bool {
        entries.insert(ActivityEntry(time:Date().timeIntervalSince1970,kind:kind,note:note,items:items,failed:failed),at:0)
        entries=Array(entries.prefix(100))
        do {
            try fm.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
            try JSONEncoder().encode(entries).write(to:file,options:.atomic)
            return true
        } catch {return false}
    }
    func history()->[Record] {
        entries.map { event in
            ["time":event.time,"kind":event.kind,"note":event.note,"failed":event.failed,
             "items":event.items.map{["path":$0.source,"bytes":$0.bytes] as Record}]
        }
    }
    func inventory(snapshot:[ActivityEntry]?=nil) throws -> [Record] {
        var known=[String:RecycledItem]()
        for event in (snapshot ?? entries) where ["quick","apps","disk"].contains(event.kind) {
            for item in event.items where known[item.identity]==nil {known[item.identity]=item}
        }
        let keys:Set<URLResourceKey>=[.isDirectoryKey,.fileSizeKey,.addedToDirectoryDateKey,.contentModificationDateKey]
        return try fm.contentsOfDirectory(at:trash,includingPropertiesForKeys:Array(keys)).filter{$0.lastPathComponent != ".DS_Store"}.map {url in
            let meta=try? url.resourceValues(forKeys:keys)
            let stamp=meta?.addedToDirectoryDate ?? meta?.contentModificationDate
            var row:Record=["path":url.path,"name":url.lastPathComponent,"dir":meta?.isDirectory==true,"time":stamp?.timeIntervalSince1970 ?? 0]
            if meta?.isDirectory==false {row["bytes"]=meta?.fileSize}
            if let id=Self.identity(url),let item=known[id],URL(fileURLWithPath:item.destination).lastPathComponent==url.lastPathComponent {
                row["source"]=item.source;row["bytes"]=item.bytes;row["identity"]=item.identity
            }
            return row
        }.sorted{($0["time"] as? Double ?? 0)>($1["time"] as? Double ?? 0)}
    }
    func restore(_ row:Record) throws {
        guard let source=row["source"] as? String,let path=row["path"] as? String,
              let id=row["identity"] as? String else {throw CocoaError(.fileReadUnknown)}
        let from=URL(fileURLWithPath:path),to=URL(fileURLWithPath:source)
        guard from.deletingLastPathComponent().resolvingSymlinksInPath().path==trash.resolvingSymlinksInPath().path,
              Self.identity(from)==id,to.resolvingSymlinksInPath().path==source else {throw CocoaError(.fileReadNoSuchFile)}
        // EXCL refuses collisions atomically, including a recreated cache or dangling symlink.
        guard renamex_np(path,source,UInt32(RENAME_EXCL))==0 else {
            throw NSError(domain:NSPOSIXErrorDomain,code:Int(errno))
        }
        record("restore",note:source)
    }
}

extension Controller {
    func activityAction(_ op:String,_ key:String,_ data:Record)->Bool {
        switch op {
        case "activity":
            if key=="history" {
                let local=activity.history()
                DispatchQueue.global(qos:.utility).async {
                    let result=shell("/bin/bash",[root.appendingPathComponent("Vendor/bin/history.sh").path,"--json","--limit","100"])
                    let payload=try? JSONSerialization.jsonObject(with:Data(result.0.utf8)) as? Record
                    let response:Record=["local":local,"sessions":payload?["sessions"] ?? [],"deletions":payload?["deletions"] ?? [],"error":result.1 != 0 || payload==nil]
                    DispatchQueue.main.async {self.send("journal",response)}
                }
            } else if key=="trash" {
                guard diskAccessAvailable() else {send("bin",["permission":true]);return true}
                guard !busy.contains("bin") else {return true}
                busy.insert("bin")
                let log=activity,snapshot=activity.entries
                DispatchQueue.global(qos:.userInitiated).async {
                    let rows=try? log.inventory(snapshot:snapshot)
                    DispatchQueue.main.async {
                        self.busy.remove("bin")
                        self.catalogs["bin"]=rows ?? []
                        self.send("bin",["rows":rows ?? [],"error":rows==nil] as Record)
                    }
                }
            }
        case "openBin":
            if !test {NSWorkspace.shared.open(activity.trash)}
        case "restore":
            guard !test,!applying,diskAccessAvailable(),let i=(data["ids"] as? [Int])?.first,
                  let rows=catalogs["bin"],rows.indices.contains(i),let source=rows[i]["source"] as? String else {
                send("binError","Aggiorna il Cestino e riprova.");return true
            }
            let alert=NSAlert()
            alert.messageText=(appLanguage=="en" ? "Restore " : "Ripristinare ")+URL(fileURLWithPath:source).lastPathComponent+"?"
            alert.informativeText=(appLanguage=="en" ? "Original location\n" : "Posizione originale\n")+source+(appLanguage=="en" ? "\n\nExisting files will not be replaced." : "\n\nI file esistenti non verranno sostituiti.")
            alert.addButton(withTitle:appLanguage=="en" ? "Cancel" : "Annulla");alert.addButton(withTitle:appLanguage=="en" ? "Restore" : "Ripristina")
            guard alert.runModal() == .alertSecondButtonReturn else {return true}
            do {
                try activity.restore(rows[i])
                invalidateDisk()
                send("restored",URL(fileURLWithPath:source).lastPathComponent)
            } catch {
                send("binError",fm.fileExists(atPath:source) ? "Esiste già un elemento con lo stesso nome. Apri il Cestino nel Finder per scegliere un’altra posizione." : "Ripristino non riuscito. Controlla che la cartella originale sia disponibile. "+error.localizedDescription)
            }
        default:return false
        }
        return true
    }
}
