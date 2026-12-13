import Cocoa

typealias Record = [String:Any]

func runningNames() -> Set<String> {
    var found = Set<String>()
    for app in NSWorkspace.shared.runningApplications {
        for name in [app.bundleIdentifier,app.localizedName,app.bundleURL?.deletingPathExtension().lastPathComponent].compactMap({$0}) {
            found.insert(name.lowercased())
        }
    }
    return found
}
func active(_ row:Record, names:Set<String>) -> Bool {
    for k in ["name","display","bundle"] {
        if let n=row[k] as? String, names.contains(n.lowercased()) {return true}
    }
    return false
}

// Only exact, non-symlinked paths belonging to this installed bundle.
func relatedFiles(_ row:Record) -> [Record] {
    guard let id=row["bundle"] as? String,id.contains("."),
          id.range(of:"^[A-Za-z0-9][A-Za-z0-9._-]+$",options:.regularExpression) != nil,
          !id.contains(".."),let path=row["path"] as? String,Bundle(path:path)?.bundleIdentifier==id else {return []}
    let candidates=[("Caches","Cache",id),("Logs","Log",id),("Saved Application State","Stato salvato",id+".savedState"),
                    ("Application Scripts","Script dell’app",id),("Containers","Contenitore",id),
                    ("Application Support","Dati dell’app",id),("Preferences","Preferenze",id+".plist")]
    return candidates.compactMap { folder,label,file -> Record? in
        let u=home.appendingPathComponent("Library").appendingPathComponent(folder).appendingPathComponent(file)
        guard fm.fileExists(atPath:u.path), u.resolvingSymlinksInPath().path==u.path else {return nil}
        let (out,code)=shell("/usr/bin/du",["-skx",u.path])
        let size=Int64(out.split(separator:"\t").first ?? "") ?? 0
        return ["path":u.path,"label":label,"bytes":size*1024,"sensitive":!["Caches","Logs"].contains(folder),"accessible":code==0]
    }
}

func loginFiles() -> [Record] {
    let folders=[home.appendingPathComponent("Library/LaunchAgents"),URL(fileURLWithPath:"/Library/LaunchAgents")]
    return folders.flatMap { dir in
        ((try? fm.contentsOfDirectory(at:dir,includingPropertiesForKeys:nil,options:.skipsHiddenFiles)) ?? [])
            .filter{$0.pathExtension=="plist"}.map {["name":$0.deletingPathExtension().lastPathComponent,"path":$0.path] as Record}
    }
}
