import Cocoa
import WebKit
import CoreServices
let fm = FileManager.default
let home = fm.homeDirectoryForCurrentUser
let root = Bundle.main.resourceURL!
let tasks = ["clean","optimize","purge","slim"]
#if SNAPSHOT
let test = true
#else
let test = false
#endif

func shell(_ path:String,_ args:[String],environment:[String:String]=[:],progress:((String)->Void)?=nil) -> (String,Int32) {
    let p = Process(), pipe = Pipe()
    p.executableURL = URL(fileURLWithPath:path)
    p.arguments = args
    p.standardInput = FileHandle.nullDevice
    p.standardOutput = pipe
    p.standardError = pipe
    p.environment = ["PATH":"/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin","HOME":home.path,"USER":NSUserName(),"TERM":"dumb","LANG":"en_US.UTF-8","MOLE_DRY_RUN":"1","NO_COLOR":"1"]
    p.environment?.merge(environment){_,new in new}
    do { try p.run() } catch {return (error.localizedDescription,1)}
    var output=Data()
    while true {
        let data=pipe.fileHandleForReading.availableData
        if data.isEmpty {break}
        output.append(data)
        if let progress {progress(String(decoding:output.suffix(1800),as:UTF8.self))}
    }
    p.waitUntilExit()
    return (String(decoding:output,as:UTF8.self),p.terminationStatus)
}

// A read-only open checks reachability. No database contents are read.
func diskAccessAvailable() -> Bool {
    let descriptor=open("/Library/Application Support/com.apple.TCC/TCC.db",O_RDONLY | O_CLOEXEC | O_NOFOLLOW)
    guard descriptor>=0 else {return false}
    close(descriptor)
    return true
}

func stats() -> [String:Any] {
    let disk = try? fm.attributesOfFileSystem(forPath:home.path)
    let capacity=try? home.resourceValues(forKeys:[.volumeAvailableCapacityForImportantUsageKey])
    let free=(disk?[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
    let total=(disk?[.systemSize] as? NSNumber)?.int64Value ?? 0
    let available=min(total,max(free,capacity?.volumeAvailableCapacityForImportantUsage ?? 0))
    return ["total":total,"free":free,"available":available,
            "ram":ProcessInfo.processInfo.physicalMemory,"cores":ProcessInfo.processInfo.activeProcessorCount,
            "uptime":Int(ProcessInfo.processInfo.systemUptime),"os":ProcessInfo.processInfo.operatingSystemVersionString]
}
func inventory(_ kind:String, progress:((String)->Void)?=nil) -> [[String:Any]] {
    var rows = [[String:Any]]()
    var sources:[(URL,String)] = []
    switch kind {
    case "apps": sources = [(URL(fileURLWithPath:"/Applications"),"Applicazioni"),(home.appendingPathComponent("Applications"),"Personali")]
    default: sources = [(home.appendingPathComponent("Library/Caches"),"Cache"),(home.appendingPathComponent("Library/Logs"),"Log"),(home.appendingPathComponent("Downloads"),"Installer")]
    }
    let names = runningNames()
    for (folder,group) in sources {
        progress?(group+" · "+folder.lastPathComponent)
        let files=(try? fm.contentsOfDirectory(at:folder,includingPropertiesForKeys:[.isSymbolicLinkKey],options:.skipsHiddenFiles)) ?? []
        let selected = files.filter { url in
            if (try? url.resourceValues(forKeys:[.isSymbolicLinkKey]))?.isSymbolicLink != false {return false}
            if kind == "apps" {return url.pathExtension == "app"}
            if group == "Installer" {return ["dmg","pkg","mpkg"].contains(url.pathExtension.lowercased())}
            return !url.lastPathComponent.contains("\n")
        }
        var sizes = [String:Int64]()
        for start in stride(from:0,to:selected.count,by:250) {
            let slice=selected[start..<min(start+250,selected.count)]
            let raw=shell("/usr/bin/du",["-skx"]+slice.map{$0.path}).0
            for line in raw.split(separator:"\n") {
                let parts=line.split(separator:"\t",maxSplits:1)
                if parts.count==2,let kb=Int64(parts[0]),kb>=0,kb<Int64.max/1024 {
                    let name=String(parts[1])
                    sizes[name]=kb*1024
                }
            }
        }
        for u in selected {
            let bytes = sizes[u.path] ?? 0
            if kind != "apps" && bytes == 0 {continue}
            var row:[String:Any] = ["name":u.lastPathComponent,"path":u.path,"group":group,"bytes":bytes]
            row["dir"] = ((try? u.resourceValues(forKeys:[.isDirectoryKey]))?.isDirectory == true) && u.pathExtension != "app"
            if kind == "quick" {
                let name=u.lastPathComponent
                if name.split(separator:".").count >= 3 && !name.hasPrefix("com.apple.") && name.range(of:"^[A-Za-z0-9._-]+$",options:.regularExpression) != nil {
                    let app=NSWorkspace.shared.urlForApplication(withBundleIdentifier:name)
                    row["unmatched"] = (app == nil)
                    if let app {row["display"]=app.deletingPathExtension().lastPathComponent}
                }
            }
            if kind == "apps" {
                let bundle=Bundle(url:u)
                row["added"]=(try? u.resourceValues(forKeys:[.addedToDirectoryDateKey]))?.addedToDirectoryDate?.timeIntervalSince1970 ?? 0
                row["store"]=fm.fileExists(atPath:u.appendingPathComponent("Contents/_MASReceipt/receipt").path)
                row["version"]=bundle?.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? ""
                row["bundle"]=bundle?.bundleIdentifier ?? ""
                if let meta=MDItemCreate(kCFAllocatorDefault,u.path as CFString),let date=MDItemCopyAttribute(meta,kMDItemLastUsedDate) as? Date {
                    row["used"]=date.timeIntervalSince1970
                } else {row["used"]=0}
                row["icon"]=pngIcon(NSWorkspace.shared.icon(forFile:u.path))
            }
            row["running"]=active(row,names:names)
            rows.append(row)
        }
    }
    return rows.sorted{($0["bytes"] as! Int64) > ($1["bytes"] as! Int64)}
}

class Controller:NSObject,NSApplicationDelegate,NSWindowDelegate,WKScriptMessageHandler,WKNavigationDelegate {
    var window:NSWindow!
    var web:WKWebView!
    var catalogs = [String:[[String:Any]]]()
    var verified=Set<String>()
    var slimOptions=[Record]()
    var projectFolder:String?
    var trashReview:(token:String,request:Record,paths:[String],identities:[String])?
    var applying=false
    var busy = Set<String>()
    var diskIndex:DiskIndex?
    var diskRevision=0
    private var visitedDiskRoutes: [String:[URL]] = ["":[]]
    private var pageSwipe = PageSwipe()
    private var diskSwipeScope = false
    private var wheelMonitor: Any?
    private var swallowSwipeMomentum = false

    @discardableResult
    private func signalSwipe(_ signal: PageSwipe.Signal) -> Bool {
        let phase: String, value: Double
        switch signal {
        case .preview(let p): phase="preview";value=p
        case .finish(let delta): phase="finish";value=Double(delta)
        case .cancel: phase="cancel";value=0
        }
        web.evaluateJavaScript("window.orbitaPageSwipe?.('"+phase+"',"+String(value)+")")
        return true
    }

    private func navigateScroll(_ e: NSEvent) -> NSEvent? {
        guard e.window === window,window.isKeyWindow,window.attachedSheet==nil,
              e.hasPreciseScrollingDeltas,loaded,diskSwipeScope else { return e }
        if e.momentumPhase != [] { return swallowSwipeMomentum ? nil : e }
        if e.phase.contains(.mayBegin) { swallowSwipeMomentum=false;return e }
        if e.phase.contains(.began) {
            swallowSwipeMomentum=false
            pageSwipe.begin()
        }
        if e.phase.contains(.ended) || e.phase.contains(.cancelled) {
            guard let signal=pageSwipe.end(cancelled:e.phase.contains(.cancelled)) else { return e }
            signalSwipe(signal)
            return nil
        }
        guard e.phase.contains(.began) || e.phase.contains(.changed) else { return e }
        let x=e.scrollingDeltaX * (e.isDirectionInvertedFromDevice ? 1 : -1)
        if let signal=pageSwipe.move(x:x,y:e.scrollingDeltaY) {
            swallowSwipeMomentum=true
            signalSwipe(signal)
            return nil
        }
        return e
    }
    func invalidateDisk() {
        diskIndex=nil
        diskRevision+=1
    }
    func diskRows(_ index:DiskIndex, folder:URL?) -> [Record] {
        index.entries(in:folder).map { u,bytes,directory,identity in
            var row:Record=["name":u.lastPathComponent,"path":u.path,"group":u.deletingLastPathComponent().path,
                            "bytes":bytes,"dir":directory && u.pathExtension.lowercased() != "app"]
            row["restriction"]=diskRestriction(u,user:home,app:Bundle.main.bundleURL)
            row["fileID"]=identity
            return row
        }
    }
    var appGeneration=0
    let monitor=Monitor()
    lazy var menuBar=OrbitaMenuBar(self)
    var watchMain=false
    var latestStatus:Record?
    var latestStatusAt=Date.distantPast
    func refreshMonitor() {
        if test && ["--help-test","--language-test","--menu-test"].contains(where:{CommandLine.arguments.contains($0)}) {return}
        if (watchMain && window.isVisible) || menuBar.visible {
            monitor.start { [weak self] value in
                guard let self else {return}
                self.latestStatus=value;self.latestStatusAt=Date()
                if self.watchMain && self.window.isVisible {self.send("live",value)}
                if self.menuBar.visible {self.menuBar.send("live",value)}
            }
        } else {monitor.stop()}
    }
    func showMainWindow(_ route:String) {
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        if applying {return}
        let js:String
        switch route {
        case "scan": js="lastAIScope=false;page('clean');list('quick',true)"
        case "settings": js="showPreferences()"
        case "history": js="activityPanel('history')"
        default: js="page('status')"
        }
        web.evaluateJavaScript(js)
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        if !window.isVisible {showMainWindow("status")}
        return true
    }
    func windowWillClose(_ notification:Notification) {watchMain=false;refreshMonitor()}
    var processIcons=[String:String]()
    var folders=[URL]()
    let activity=ActivityLog(base:home.appendingPathComponent("Library/Application Support/Orbita"),trash:home.appendingPathComponent(".Trash"))
    var loaded=false
    func reportAccess(initial:Bool=false) {
        guard loaded else {return}
        let allowed=diskAccessAvailable()
        let defaults=UserDefaults.standard
        let first=initial && !allowed && !defaults.bool(forKey:"diskIntroShown")
        if initial && !test {defaults.set(true,forKey:"diskIntroShown")}
        send("access",["allowed":allowed,"intro":first,"path":Bundle.main.bundlePath] as Record)
    }
    lazy var orbitaUpdater = OrbitaUpdater(disabledForTests:test)
    func updateState() {
        var state=orbitaUpdater.state()
        if applying { state["canCheck"]=false }
        send("updateState",state)
    }
    @objc func checkOrbitaUpdates(_ sender:Any?) {
        guard !test,!applying else {return}
        if orbitaUpdater.isConfigured {
            if orbitaUpdater.canCheck {orbitaUpdater.check(sender)}
            else {send("notice",appLanguage=="en" ? "An Orbita update check is already in progress." : "È già in corso una verifica degli aggiornamenti di Orbita.")}
            return
        }
        guard orbitaUpdater.canDiscover else { return }
        orbitaUpdater.checkRelease { [weak self] release in self?.showOrbitaReleaseResult(release) }
    }
    private func showOrbitaReleaseResult(_ release:OrbitaReleaseDiscovery) {
        guard !applying else { return }
        let english=appLanguage=="en", alert=NSAlert()
        alert.messageText=english ? "Orbita updates" : "Aggiornamenti di Orbita"
        switch release {
        case .none: alert.informativeText=english ? "There are no stable Orbita releases on GitHub yet." : "Non ci sono ancora release stabili di Orbita su GitHub."
        case .current: alert.informativeText=english ? "No newer stable release is available." : "Non è disponibile una release stabile più recente."
        case .available(let version): alert.informativeText=english ? "Orbita "+version+" is available on GitHub. Nothing has been installed." : "Orbita "+version+" è disponibile su GitHub. Non è stato installato nulla."
        case .failed: alert.informativeText=english ? "The check did not succeed. You can open the official release page." : "Non sono riuscito a completare il controllo. Puoi aprire la pagina delle release ufficiali."
        }
        alert.addButton(withTitle:"OK")
        alert.addButton(withTitle:english ? "Official Releases…" : "Release ufficiali…")
        let handle: (NSApplication.ModalResponse) -> Void = { response in
            if response == .alertSecondButtonReturn {
                NSWorkspace.shared.open(URL(string:"https://github.com/golfettina/Orbita/releases")!)
            }
        }
        if window.isVisible && window.attachedSheet==nil {alert.beginSheetModal(for:window,completionHandler:handle)}
        else if window.attachedSheet==nil {handle(alert.runModal())}
    }
    func applicationDidBecomeActive(_ notification:Notification) {
        let first=accessAfterMenuSettings
        accessAfterMenuSettings=false
        reportAccess(initial:first)
    }
    func applicationWillTerminate(_ note:Notification) {
        if let wheelMonitor {NSEvent.removeMonitor(wheelMonitor)}
        monitor.stop();menuBar.releaseAwake()
    }
    static func chooseLanguage(preference:String,preferred:[String])->String {
        if preference=="en" || preference=="it" {return preference}
        let first=preferred.first?.lowercased().split(whereSeparator:{$0=="-" || $0=="_"}).first
        return first=="it" ? "it" : "en"
    }
    private var showingMenuBarIntro=false
    private var accessAfterMenuSettings=false
    private var previewMenuIntro=CommandLine.arguments.contains("--preview-menu-intro")
    private var needsMenuIntro:Bool {
        !test && (previewMenuIntro || OrbitaMenuBar.needsIntro(UserDefaults.standard))
    }
    func promptForMenuBarIfNeeded() {
        guard needsMenuIntro,!showingMenuBarIntro,window.isVisible,window.attachedSheet==nil else {return}
        previewMenuIntro=false
        showingMenuBarIntro=true
        let prompt=OrbitaMenuBar.firstLaunchAlert(english:appLanguage=="en")
        prompt.beginSheetModal(for:window) { [weak self] answer in
            guard let self else {return}
            self.showingMenuBarIntro=false
            let add=answer == .alertFirstButtonReturn
            OrbitaMenuBar.finishIntro(accepted:add,defaults:UserDefaults.standard) {
                self.menuBar.configure()
                self.accessAfterMenuSettings=true
                if !self.menuBar.openSystemMenuBarSettings() {
                    self.accessAfterMenuSettings=false
                    self.send("notice",self.appLanguage=="en" ? "Open System Settings → Menu Bar to finish." : "Per completare, apri Impostazioni di Sistema → Barra dei menu.")
                }
            }
            if !add {
                self.menuBar.configure()
                self.reportAccess(initial:true)
            }
        }
        if CommandLine.arguments.contains("--menu-intro-check") {
            DispatchQueue.main.asyncAfter(deadline:.now()+0.4) {
                print("Menu bar first-run sheet attached: \(self.window.attachedSheet != nil)")
                fflush(stdout)
            }
        }
    }
    var languagePreference="system"
    var appLanguage="it"
    var restorePage:String?
    var reopenPreferences=false
    var languageTestStage=0
    lazy var englishMessages:[String:String] = {
        guard let data=try? Data(contentsOf:root.appendingPathComponent("LocaleEN.json")) else {return [:]}
        return (try? JSONDecoder().decode([String:String].self,from:data)) ?? [:]
    }()
    func localeText(_ text:String)->String {
        guard appLanguage=="en" else {return text}
        if let translated=englishMessages[text] {return translated}
        for prefix in ["Indicizzazione · ","Ripristino non riuscito. Controlla che la cartella originale sia disponibile. "] where text.hasPrefix(prefix) {
            if let translated=englishMessages[prefix] {
                return translated+text.dropFirst(prefix.count)
            }
        }
        return text
    }
    @objc func showStatsPanel() {menuBar.togglePopover(nil)}
    @objc func openPreferences() {
        web.evaluateJavaScript("showPreferences()")
    }
    func configureMenus() {
        let eng=appLanguage=="en"
        let menu = NSMenu(), appMenu = NSMenu(), edit = NSMenu()
        menu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu = appMenu
        let settings=appMenu.addItem(withTitle:eng ? "Settings…" : "Impostazioni…",action:#selector(openPreferences),keyEquivalent:",")
        settings.target=self
        let updates=appMenu.addItem(withTitle:eng ? "Check for Updates…" : "Controlla aggiornamenti…",action:#selector(checkOrbitaUpdates(_:)),keyEquivalent:"")
        updates.target=self
        let panel=appMenu.addItem(withTitle:eng ? "Menu Bar Panel" : "Pannello barra dei menu",action:#selector(showStatsPanel),keyEquivalent:"")
        panel.target=self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle:eng ? "Quit Orbita" : "Esci da Orbita",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        edit.title = eng ? "Edit" : "Modifica"
        menu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu = edit
        for (title,key,action) in [(eng ? "Copy" : "Copia","c","copy:"),(eng ? "Paste" : "Incolla","v","paste:"),(eng ? "Select All" : "Seleziona tutto","a","selectAll:")] {
            edit.addItem(withTitle:title,action:Selector(action),keyEquivalent:key)
        }
        NSApp.mainMenu = menu
    }
    func loadLocalizedPage() {
        let cc=web.configuration.userContentController
        cc.removeAllUserScripts()
        let settings="window.orbitaLang='"+appLanguage+"';window.orbitaPreference='"+languagePreference+"';"
        cc.addUserScript(WKUserScript(source:settings,injectionTime:.atDocumentStart,forMainFrameOnly:true))
        let dir = root.appendingPathComponent("Web")
        web.loadFileURL(dir.appendingPathComponent("index.html"),allowingReadAccessTo:dir)
    }
    func applicationDidFinishLaunching(_ note:Notification) {
        let config = WKWebViewConfiguration()
        config.userContentController.add(self,name:"mac")
        web = WKWebView(frame:.zero,configuration:config)
        web.navigationDelegate = self
        wheelMonitor=NSEvent.addLocalMonitorForEvents(matching:.scrollWheel) { [weak self] event in
            guard let self else { return event }
            return self.navigateScroll(event)
        }
        window = NSWindow(contentRect:NSRect(x:0,y:0,width:1140,height:755),styleMask:[.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView],backing:.buffered,defer:false)
        window.titlebarAppearsTransparent = true
        window.delegate=self
        window.isReleasedWhenClosed=false
        window.titleVisibility = .hidden
        window.title = "Orbita"
        window.minSize = NSSize(width:880,height:635)
        window.contentView = web
        window.center()
        let saved=UserDefaults.standard.string(forKey:"OrbitaLanguage") ?? "system"
        languagePreference=["system","it","en"].contains(saved) ? saved : "system"
        if test {languagePreference=CommandLine.arguments.contains("--language-test") ? "en" : "it"}
        appLanguage=Self.chooseLanguage(preference:languagePreference,preferred:Locale.preferredLanguages)
        configureMenus()
        window.makeKeyAndOrderFront(nil)
        if !test {NSApp.activate(ignoringOtherApps:true)}
        orbitaUpdater.didChange={ [weak self] in self?.updateState() }
        orbitaUpdater.showDiscoveredRelease = { [weak self] version in
            guard let self, self.loaded, self.window.isKeyWindow, !self.applying else { return false }
            self.send("notice",self.appLanguage=="en" ? "Orbita "+version+" is available on GitHub." : "Orbita "+version+" è disponibile su GitHub.")
            return true
        }
        orbitaUpdater.start()
        orbitaUpdater.scheduleDiscovery()
        loadLocalizedPage()
        if !test {DispatchQueue.main.async{self.menuBar.configure()}}
        if !test && CommandLine.arguments.contains("--menu-placement-report") {
            DispatchQueue.main.asyncAfter(deadline:.now()+6){
                print("Menu item placed in production: \(self.menuBar.itemIsPlaced)")
                fflush(stdout)
            }
        }
    }
    func windowDidResignKey(_ notification: Notification) {
        if let signal=pageSwipe.end(cancelled:true) {signalSwipe(signal)}
        swallowSwipeMomentum=false
    }
    func windowShouldClose(_ sender:NSWindow)->Bool {
        if applying {send("notice","Attendi il completamento di Mole prima di chiudere.");return false}
        return true
    }
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply {
        if applying {send("notice","Attendi il completamento di Mole prima di uscire.");return .terminateCancel}
        return .terminateNow
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool { !menuBar.enabled }
    func send(_ key:String,_ value:Any) {
        var output=value
        if let text=value as? String,["notice","diskInvalidated","binError"].contains(key) {output=localeText(text)}
        if key=="progress",var fields=value as? [String],fields.count==2 {fields[1]=localeText(fields[1]);output=fields}
        if ["finished","trashed","removed"].contains(key),var result=value as? Record {
            let field=key=="finished" ? "output" : "error"
            if let message=result[field] as? String {result[field]=localeText(message)}
            output=result
        }
        if key=="disk",let rows=value as? [Record],appLanguage=="en" {
            output=rows.map { row -> Record in
                var item=row
                if let reason=row["restriction"] as? String {item["restriction"]=localeText(reason)}
                return item
            }
        }
        guard let data = try? JSONSerialization.data(withJSONObject:[key,output]) else {return}
        web.evaluateJavaScript("receive(..."+String(decoding:data,as:UTF8.self)+")")
        if menuBar.visible,["ps","icons","notice"].contains(key) {menuBar.send(key,output)}
    }
    func webView(_ webView:WKWebView,didFinish navigation:WKNavigation!) {
        if webView===menuBar.webView {
            menuBar.loaded()
            #if SNAPSHOT
            if CommandLine.arguments.contains("--menu-test") {runMenuTest(webView)}
            #endif
            return
        }
        loaded=true
        let needsMenuConsent = needsMenuIntro
        reportAccess(initial:!test && !needsMenuConsent)
        send("stats",stats())
        if needsMenuConsent {
            DispatchQueue.main.asyncAfter(deadline:.now()+0.35){[weak self] in self?.promptForMenuBarIfNeeded()}
        }
        updateState()
        if let page=restorePage {
            restorePage=nil
            web.evaluateJavaScript("page('"+page+"')")
        } else if !test && CommandLine.arguments.contains("--status") {web.evaluateJavaScript("page('status')")}
        if reopenPreferences {reopenPreferences=false;openPreferences()}
        #if SNAPSHOT
        if CommandLine.arguments.contains("--navigation-test") {
            runNavigationTest()
            return
        }
        if CommandLine.arguments.contains("--intro-test") {
            let suite="orbita.intro.test."+UUID().uuidString
            let defs=UserDefaults(suiteName:suite)!
            precondition(OrbitaMenuBar.needsIntro(defs))
            precondition(!defs.bool(forKey:OrbitaMenuBar.choiceKey))
            let it=OrbitaMenuBar.firstLaunchAlert(english:false),en=OrbitaMenuBar.firstLaunchAlert(english:true)
            precondition(it.buttons.map{$0.title}==["Aggiungi alla barra dei menu","Non ora"])
            precondition(en.buttons.map{$0.title}==["Add to Menu Bar","Not Now"])
            var openCount=0
            OrbitaMenuBar.finishIntro(accepted:false,defaults:defs){openCount+=1}
            precondition(!OrbitaMenuBar.needsIntro(defs)&&(!defs.bool(forKey:OrbitaMenuBar.choiceKey))&&openCount==0)
            OrbitaMenuBar.finishIntro(accepted:true,defaults:defs){
                precondition(defs.bool(forKey:OrbitaMenuBar.choiceKey));openCount+=1
            }
            precondition(!OrbitaMenuBar.needsIntro(defs)&&defs.bool(forKey:OrbitaMenuBar.choiceKey)&&openCount==1)
            defs.removePersistentDomain(forName:suite)
            print("OK · consent opens System Settings once; decline opens nothing")
            exit(0)
        }
        if CommandLine.arguments.contains("--status-item-probe") {
            menuBar.configure()
            DispatchQueue.main.asyncAfter(deadline:.now()+4){
                print("Menu item placed by the system: \(self.menuBar.itemIsPlaced)")
                exit(self.menuBar.itemIsPlaced ? 0 : 4)
            }
            return
        }
        if CommandLine.arguments.contains("--menu-test") {
            NSApp.activate(ignoringOtherApps:true)
            menuBar.configure()
            DispatchQueue.main.asyncAfter(deadline:.now()+0.3){self.menuBar.togglePopover(nil)}
            return
        }
        if CommandLine.arguments.contains("--language-test") {runLanguageTest();return}
        snapshot(CommandLine.arguments.contains("--apps-test") ? 2 : CommandLine.arguments.contains("--disk-test") ? 3 : CommandLine.arguments.contains("--selection-test") ? 1 : 0)
        #endif
    }
    #if SNAPSHOT
    func runNavigationTest() {
        window.setContentSize(NSSize(width:880,height:635))
        var g=PageSwipe()
        g.begin()
        precondition(g.move(x:6,y:18)==nil && g.move(x:110,y:2)==nil && g.end(cancelled:false)==nil)
        g.begin()
        precondition(g.move(x:22,y:3) != nil && g.end(cancelled:false)==PageSwipe.Signal.cancel)
        g.begin()
        precondition(g.move(x:92,y:2) != nil && g.end(cancelled:true)==PageSwipe.Signal.cancel)
        g.begin()
        precondition(g.move(x:92,y:2) != nil && g.end(cancelled:false)==PageSwipe.Signal.finish(-1))
        g.begin()
        precondition(g.move(x:-92,y:2) != nil && g.end(cancelled:false)==PageSwipe.Signal.finish(1))
        let temp=URL(fileURLWithPath:CommandLine.arguments.last!)
        diskIndex=DiskIndex(roots:[temp])
        precondition(diskIndex != nil)
        let script="""
        const wait = async (check) => {
         for (let n=0;n<100;n++){ if(check())return; await new Promise(r=>setTimeout(r,25)); }
         throw Error('Timed out: '+current+' / '+orbitaDiskRoute)
        };
        function gesture(delta) {
         window.orbitaPageSwipe('preview',delta===-1?1.05:-1.05);
         const badge=document.getElementById('pageSwipeBadge');
         if(!badge.classList.contains('ready')||badge.dataset.side!==(delta===-1?'left':'right'))throw Error('Missing arrow');
         window.orbitaPageSwipe('finish',delta);
         if(badge.classList.contains('visible'))throw Error('Stale arrow');
        }
        page('optimize');
        window.orbitaPageSwipe('preview',1.05);window.orbitaPageSwipe('finish',-1);
        if(current!=='optimize'||document.getElementById('pageSwipeBadge').classList.contains('visible'))throw Error('Gesture escaped Analizza');
        page('disk');
        await wait(()=>!!cache.disk&&!pending.has('disk'));
        const root=cache.disk.findIndex(x=>x.dir);
        if(root<0)throw Error('Missing fixture');
        openDisk(root);
        await wait(()=>orbitaDiskRoute.includes('fixture'));
        const one=orbitaDiskRoute;
        const folder=cache.disk.findIndex(x=>x.name==='Nested');
        if(folder<0)throw Error('Missing nested folder');
        openDisk(folder);
        await wait(()=>orbitaDiskRoute.endsWith('/Nested'));
        gesture(-1);
        await wait(()=>orbitaDiskRoute===one&&!pending.has('disk'));
        gesture(-1);
        await wait(()=>orbitaDiskRoute===''&&!pending.has('disk'));
        gesture(1);
        await wait(()=>orbitaDiskRoute===one&&!pending.has('disk'));
        gesture(1);
        await wait(()=>orbitaDiskRoute.endsWith('/Nested')&&!pending.has('disk'));
        gesture(-1);
        await wait(()=>orbitaDiskRoute===one&&!pending.has('disk'));
        goDisk(-10);
        await wait(()=>orbitaDiskRoute===''&&!pending.has('disk'));
        if(orbitaHistory.target(1)!==undefined)throw Error('Forward branch was not cleared');
        page('optimize');
        window.orbitaPageSwipe('preview',1.05);window.orbitaPageSwipe('finish',-1);
        if(current!=='optimize'||orbitaDiskRoute!=='')throw Error('Folder history opened another section');
        page('disk');
        await wait(()=>!!cache.disk&&!pending.has('disk'));
        document.getElementById('diskBack').click();
        await wait(()=>orbitaDiskRoute===one&&!pending.has('disk'));
        document.getElementById('diskForward').click();
        await wait(()=>orbitaDiskRoute===''&&!pending.has('disk'));
        openDisk(cache.disk.findIndex(x=>x.dir));
        await wait(()=>orbitaDiskRoute===one&&!pending.has('disk'));
        openDisk(cache.disk.findIndex(x=>x.name==='Nested'));
        await wait(()=>orbitaDiskRoute.endsWith('/Nested')&&!pending.has('disk'));
        const rows=[...document.querySelectorAll('.legend button[data-file]')];
        if(rows.length<3)throw Error('Need three fixture files');
        const click=(row,options={})=>row.dispatchEvent(new MouseEvent('click',{bubbles:true,cancelable:true,...options}));
        const item=row=>Number(row.dataset.file);
        click(rows[0],{metaKey:true});click(rows[2],{shiftKey:true});
        if(diskPicked.size!==3||!rows.every(r=>r.classList.contains('picked')))throw Error('Range selection');
        if(document.querySelector('.mapHead').scrollWidth>document.querySelector('.mapHead').clientWidth+1)throw Error('Selection toolbar overflow at minimum width');
        click(rows[1],{metaKey:true});
        if(diskPicked.size!==2||diskPicked.has(item(rows[1])))throw Error('Command deselection');
        rows[0].dispatchEvent(new MouseEvent('contextmenu',{bubbles:true,cancelable:true,clientX:240,clientY:180}));
        const trashButton=[...document.querySelectorAll('.popup button')].find(x=>x.textContent.includes('2 elementi')||x.textContent.includes('2 items'));
        if(!trashButton)throw Error('Missing selected-item context action');
        trashButton.click();
        await wait(()=>dialog.open);
        if(dialog.querySelector('.reviewList').children.length!==2)throw Error('Wrong native trash review');
        dialog.close();clearDiskSelection();
        rows[1].dispatchEvent(new MouseEvent('contextmenu',{bubbles:true,cancelable:true,clientX:240,clientY:180}));
        const selectButton=[...document.querySelectorAll('.popup button')].find(x=>x.textContent.includes('Seleziona elementi')||x.textContent.includes('Select items'));
        if(!selectButton)throw Error('Missing context selection');
        selectButton.click();click(rows[2]);
        if(!selecting||diskPicked.size!==2)throw Error('Context selection mode');
        clearDiskSelection();
        const tile=document.querySelector('.tree button[data-file]');
        if(tile.hasAttribute('title'))throw Error('Native sticky tooltip still present');
        const move=(x,y)=>tile.dispatchEvent(new PointerEvent('pointermove',{bubbles:true,clientX:x,clientY:y}));
        tile.style.width='200px';tile.style.height='85px';
        if(!diskDetailsFit(tile))throw Error('Readable tile fixture unexpectedly clipped');
        move(400,200);
        if(diskTooltip&&!diskTooltip.hidden)throw Error('Visible map labels have a duplicate tooltip');
        if(!tile.classList.contains('linked'))throw Error('Map highlight was lost');
        tile.style.width='10px';tile.style.height='6px';
        if(diskDetailsFit(tile))throw Error('Clipped map label reported visible');
        move(400,200);
        if(!diskTooltip||diskTooltip.hidden||!diskTooltip.innerText.includes(cache.disk[item(tile)].name))throw Error('Missing item tooltip');
        const first=diskTooltip.style.transform;
        move(innerWidth-2,innerHeight-2);
        await wait(()=>diskTooltip.style.transform!==first);
        const box=diskTooltip.getBoundingClientRect();
        if(box.left<0||box.top<0||box.right>innerWidth||box.bottom>innerHeight)throw Error('Tooltip escaped viewport');
        document.querySelector('.tree').dispatchEvent(new PointerEvent('pointerleave'));
        if(!diskTooltip.hidden)throw Error('Tooltip stayed after pointer left');
        const row=rows[0];
        if(row.hasAttribute('title'))throw Error('Native sticky tooltip still present on list');
        row.dispatchEvent(new PointerEvent('pointermove',{bubbles:true,clientX:120,clientY:245}));
        if(!diskDetailsFit(row)||!diskTooltip.hidden)throw Error('Visible list labels have a duplicate tooltip');
        const rowLabel=row.querySelector(':scope > span');
        rowLabel.style.flex='0 0 12px';
        row.dispatchEvent(new PointerEvent('pointermove',{bubbles:true,clientX:120,clientY:245}));
        if(diskTooltip.hidden||!diskTooltip.innerText.includes(cache.disk[item(row)].name))throw Error('Missing list item tooltip');
        const rowFirst=diskTooltip.style.transform;
        row.dispatchEvent(new PointerEvent('pointermove',{bubbles:true,clientX:145,clientY:247}));
        await wait(()=>diskTooltip.style.transform!==rowFirst);
        document.querySelector('.legend').dispatchEvent(new PointerEvent('pointerleave'));
        if(!diskTooltip.hidden)throw Error('List tooltip stayed after pointer left');
        return 'OK · isolated folder history, swipe arrows, toolbar controls, range/toggle/context selection, native two-item Trash review, and tooltip tracking/clipping';
        """
        Task { @MainActor in
            do {
                let value=try await web.callAsyncJavaScript(script,arguments:[:],in:nil,contentWorld:.page)
                print(value ?? "No result");exit(value == nil ? 1 : 0)
            } catch {print(error);exit(1)}
        }
    }
    func runMenuTest(_ surface:WKWebView) {
        let js="""
        (() => {
          receiveOrbitaMenu('stats',{total:500000000000,available:238000000000,free:220000000000,ram:24000000000,os:'27.2.1',uptime:91000})
          receiveOrbitaMenu('live',{health_score:94,hardware:{cpu_model:'Apple M4'},cpu:{usage:19,logical_cpu:10,per_core:[20,40,52,30,31,11,8,7,5,5]},memory:{used_percent:58,pressure:'normal',total:24000000000,used:13920000000},gpuLoad:29,sensors:[50,45,0],disk:{total:500000000000,available:238000000000,free:220000000000},network:[{name:'Wi-Fi',rx_rate_mbs:.15,tx_rate_mbs:.01}],batteries:[{percent:82,capacity:91,status:'charging',cycle_count:223}],bluetooth:[{name:'AirPods Pro',connected:true,battery:'Left 80%, Right 82%'}]})
          receiveOrbitaMenu('ps',Array.from({length:8},(_,i)=>({name:'Processo '+i,pid:20+i,parent:1,path:'/tmp/demo',cpu:i,memory:400000000*(8-i),power:1})))
          receiveOrbitaMenu('menuState',{login:'disabled',awake:true,bytes:13000000000,apps:2,optimize:3,camera:'idle',mic:'active'})
          if(document.querySelectorAll('#tiles .tile').length!==8)throw Error('Missing metrics')
          if(document.querySelectorAll('.proc').length!==5)throw Error('Process limit')
          if(document.querySelector('.tile.ram').getBoundingClientRect().top!==document.querySelector('.tile.disk').getBoundingClientRect().top)throw Error('Metrics gap')
          if(document.querySelector('.tile.power').getBoundingClientRect().bottom>=document.querySelector('.menuProcesses').getBoundingClientRect().top)throw Error('Layout overlap')
          if(document.getElementById('menuAwake').getAttribute('aria-pressed')!=='true')throw Error('Awake indicator')
          if(document.getElementById('menuMic').dataset.activity!=='active')throw Error('Privacy indicator')
          if(!document.getElementById('menuTotal_bytes').textContent.includes('13 GB'))throw Error('History totals')
          if(!document.getElementById('menuGo_scan').getAttribute('onclick').includes('menuRoute'))throw Error('Scan action')
          sortOrbitaMenu('cpu')
          if(!document.querySelector('.proc').textContent.includes('Processo 7'))throw Error('Process sort')
          return true
        })()
        """
        surface.evaluateJavaScript(js){result,error in
            if let error {print(error);exit(1)}
            guard result as? Bool == true,self.menuBar.visible else {print("Menu test result: \(String(describing: result)), visible: \(self.menuBar.visible)");exit(1)}
            if let path=ProcessInfo.processInfo.environment["ORBITA_MENU_PREVIEW"]{
                surface.takeSnapshot(with:nil) { image,_ in
                    if let data=image?.tiffRepresentation {
                        try? NSBitmapImageRep(data:data)?.representation(using:.png,properties:[:])?.write(to:URL(fileURLWithPath:path))
                    }
                    print("OK · native popover, eight tiles, five processes, sorting, privacy states and controls")
                    exit(0)
                }
            } else {
                print("OK · native popover, eight tiles, five processes and controls")
                exit(0)
            }
        }
    }
    func runLanguageTest() {
        precondition(Self.chooseLanguage(preference:"system",preferred:["it-IT","en-GB"])=="it")
        precondition(Self.chooseLanguage(preference:"system",preferred:["fr-FR","it-IT"])=="en")
        precondition(Self.chooseLanguage(preference:"system",preferred:[])=="en")
        precondition(Self.chooseLanguage(preference:"en",preferred:["it-IT"])=="en")
        let switching=languageTestStage==0
        languageTestStage+=1
        let js=switching ? """
            (()=>{if(document.documentElement.lang!=='en'||!document.querySelector('nav').innerText.includes('Cleanup'))throw Error('English navigation');
            page('status');if(!document.querySelector('.tile.health').innerText.includes('Health')||document.querySelector('.toolbar').dataset.title!=='Processes')throw Error('English status')
            page('clean');showPreferences();
            const p=dialog.querySelector('select');if(p.value!=='en'||!dialog.innerText.includes('App language'))throw Error('English settings');return true})()
            """ : """
            (()=>{if(document.documentElement.lang!=='it'||!document.querySelector('nav').innerText.includes('Pulizia'))throw Error('Italian navigation');if(!dialog.open||dialog.querySelector('select').value!=='it')throw Error('Italian settings not restored');return true})()
            """
        web.evaluateJavaScript(js) { value,error in
            if let error {print(error);exit(1)}
            guard value as? Bool == true else {print("Missing language result");exit(1)}
            if switching {
                self.web.evaluateJavaScript("dialog.querySelector('select').value='it';dialog.querySelector('select').dispatchEvent(new Event('change'))")
            } else {
                print("OK · OS default, English interface, settings switch and Italian interface")
                exit(0)
            }
        }
    }
    func snapshot(_ i:Int) {        if CommandLine.arguments.contains("--updates-ui-test") {
                let item=NSApp.mainMenu?.items.first?.submenu?.items.first(where: {$0.action == #selector(checkOrbitaUpdates(_:))})
            precondition(item?.title=="Controlla aggiornamenti…" && item?.target === self)
            precondition(!orbitaUpdater.isConfigured && !orbitaUpdater.canCheck)
            let js="""
            (()=>{showPreferences();
              const autoCheck=document.getElementById('orbitaAutoCheck'),autoInstall=document.getElementById('orbitaAutoInstall'),check=document.getElementById('checkOrbitaNow');
              if(!autoCheck||!autoInstall||!check||!autoCheck.disabled||!autoInstall.disabled||check.disabled)throw Error('Missing fail-closed controls');
              receiveUpdateSettings({configured:true,canCheck:true,autoCheck:true,autoInstall:false,canAutoInstall:true,version:'24'});
              if(autoCheck.disabled||!autoCheck.checked||autoInstall.disabled||autoInstall.checked||check.disabled)throw Error('Expected opt-in to be available but off');
              if(!document.getElementById('orbitaInstalledVersion').textContent.includes('24'))throw Error('Version label missing');
              receiveUpdateSettings({configured:true,canCheck:false,autoCheck:false,autoInstall:false,canAutoInstall:false,version:'24'});
              if(autoCheck.checked||!autoInstall.disabled||!check.disabled)throw Error('Manual/busy state incorrect');
              receiveUpdateSettings({configured:false,canCheck:false,autoCheck:false,autoInstall:false,canAutoInstall:false,version:'24'});
              if(!autoCheck.disabled||!autoInstall.disabled||check.disabled||document.getElementById('orbitaUpdateState').hidden)throw Error('Fail-closed state incorrect');
              receiveUpdateSettings({configured:false,discovery:true,discoveryStatus:'available',latestVersion:'0.29.0',canCheck:true,autoCheck:true,autoInstall:false,canAutoInstall:false,version:'0.25.0'});
              if(autoCheck.disabled||!autoCheck.checked||!autoInstall.disabled||check.disabled||!document.getElementById('orbitaUpdateState').textContent.includes('0.29.0'))throw Error('Release discovery independence');
              if(dialog.innerText.includes('Mole'))throw Error('Upstream update UI remains');
              dialog.close();info();
              const owner=[...dialog.querySelectorAll('button')].find(x=>x.textContent.includes('golfettina'));
              if(!owner||!owner.getAttribute('onclick').includes('openAuthorGithub'))throw Error('Missing author link');
              return true
            })()
            """
            web.evaluateJavaScript(js) { value,error in
                if let error {print(error);exit(1)}
                guard value as? Bool == true else {exit(1)}
                print("OK · native Orbita menu, opt-in and fail-closed update preferences, and About")
                exit(0)
            }
            return
        }

        if CommandLine.arguments.contains("--help-test") {
            window.setContentSize(NSSize(width:880,height:635))
            let script="""
            (() => {
              page('status')
              receive('live',{health_score:74,health_score_msg:'Good: High CPU',cpu:{usage:92},memory:{used_percent:72}})
              receive('ps',[{name:'WindowServer',pid:99,parent:1,path:'/System/Library/PrivateFrameworks/SkyLight.framework/Resources/WindowServer',cpu:12,memory:400,power:1},{name:'launchd',pid:1,parent:0,path:'/sbin/launchd',cpu:0,memory:200,power:0}])
              document.querySelector('.proc button').click()
              const item=[...document.querySelectorAll('.popup button')].find(x=>x.textContent.includes('Perché'))
              if(!item)throw Error('Missing process action')
              item.click()
              if(!dialog.open||!dialog.innerText.includes('Compone finestre')||!dialog.innerText.includes('launchd'))throw Error('Process explanation')
              dialog.close()
              document.querySelector('aside button:last-child').click()
              if(!document.getElementById('pageGuide').open||!document.getElementById('guideSignals').textContent.includes('CPU alta'))throw Error('Health guide')
              live.moleHealthInput={cpu:92,ram:72,pressure:'normal',disks:[],temperature:0,io:0,batteries:[],uptime:0}
              live.health_score=73
              document.getElementById('guideDetails').open=true
              paintGuide()
              if(!document.getElementById('guideDetailRows').textContent.includes('Detrazioni del campione:'))throw Error('Missing live calculation')
              if(!document.getElementById('guideDetailRows').textContent.includes('SMART'))throw Error('Missing thresholds')
              for(let i=0;i<statusGuide.length;i++){
                if(i)document.getElementById('guideNext').click()
                const card=document.getElementById('guideCard').getBoundingClientRect()
                if(card.left<0||card.top<0||card.right>innerWidth||card.bottom>innerHeight)throw Error('Guide clipped: '+i)
                if(!document.getElementById('guideArrow').getAttribute('d'))throw Error('Arrow missing: '+i)
              }
              if(!document.getElementById('guideTitle').textContent.includes('PID'))throw Error('Missing PID')
              document.getElementById('guideBack').click()
              if(document.getElementById('guideTitle').textContent!=='Temperatura')throw Error('Back did not work')
              guideStep(1);guideStep(1)
              if(document.getElementById('pageGuide').open)throw Error('End did not close')
              page('clean')
              document.querySelector('aside button:last-child').click()
              if(!dialog.open||!dialog.innerText.includes('Guida · Pulizia'))throw Error('Contextual help')
              return 'OK · menu, process explanation, nine anchored steps, back, close, and contextual help'
            })();
            """
            web.evaluateJavaScript(script) { result,error in
                if let error { print(error); exit(1) }
                print(result ?? "Missing result"); exit(result == nil ? 1 : 0)
            }
            return
        }
        if CommandLine.arguments.contains("--reports-test") {
            if i==0,let path=CommandLine.arguments.last,let id=ActivityLog.identity(URL(fileURLWithPath:path)){
                catalogs["disk"]=[["path":path,"fileID":id,"bytes":0]]
            }
            let steps=[
             "loading('Analisi in corso…');if(!document.querySelector('.scanVisual'))throw Error('Indicatore mancante')",
             "projectStart()",
             "projectPath='';reportScreen('purge',{code:0,output:'✓ [DRY RUN] ~/Progetti/Studio/.build, 717.0MB\\n✓ [DRY RUN] ~/Progetti/Studio/scripts/__pycache__, 115KB\\nWould free approximately: 717.1MB'})",
             "reportScreen('clean',{code:0,output:'○ Chrome cache · 1.40GB dry\\n○ Chrome GPU cache · 6 items, 561KB dry\\n○ Xcode cache · 6.0MB dry\\n○ Spotify cache · 364MB dry\\nPotential space: 1.77GB · 9 items'});document.querySelector('.topic summary').click()",
             "cache.slim={code:0,apps:[{path:'/Applications/Arc.app',bytes:361300000},{path:'/Applications/Google Chrome.app',bytes:295200000}],output:''};reportScreen('slim',cache.slim);document.querySelector('.slimChoice').click()",
             "page('optimize');reportScreen('optimize',{code:0,output:'ORBITA_RESULT spotlight_index_optimize unchanged\\nORBITA_RESULT launch_agents_cleanup unchanged\\nORBITA_RESULT sqlite_vacuum applied\\nORBITA_RESULT network_optimization skipped'})",
             "cache.disk=[{dir:true,name:'Crest',path:'/Users/test/Library/Application Support/Crest',bytes:18000000}];page('disk');diskOptions({clientX:480,clientY:270,preventDefault(){}},0)",
             "closeMenu();reviewTrash({items:cache.disk,category:'disk',token:'sample'})",
             "dialog.close();page('clean');document.body.classList.add('light');reportScreen('slim',cache.slim)",
             "void mac('trash','disk',[0])",
             "if(!dialog.open||!dialog.innerText.includes('OrbitaTest-'))throw Error('Percorso errato');dialog.close()"
            ]
            if i>=steps.count {NSApp.terminate(nil);return}
            window.setContentSize(NSSize(width:900,height:640))
            web.evaluateJavaScript(steps[i]){_,err in if let err {print(err)}}
            capture(i,0);return
        }
        if CommandLine.arguments.contains("--activity-test") {
            let steps=[
             "activityPanel('history')",
             "if(!journal||journal.error)throw Error('Registro Mole');activityPanel('trash')",
             "bin={rows:[{name:'Video.dmg',path:'/test',source:'/Users/prova/Downloads/Video.dmg',bytes:183000000,time:Date.now()/1000},{name:'Progetto',path:'/test2',dir:true,time:Date.now()/1000-90000}]};renderActivity()",
             "drawer.close();cache.quick=[{name:'Safari',path:'/test1',bytes:500000000,group:'Cache'},{name:'App.dmg',path:'/test2',bytes:180000000,group:'Installer'}];list('quick');bulk('safe')",
             "page('optimize');page('clean');if(view!=='quick'||!cleanChosen.size)throw Error('Selezione');activityPanel('history')",
             "journal.local=[{time:Date.now()/1000,kind:'quick',items:[{path:'/Users/prova/Library/Caches/Maps',bytes:5300000}]}];renderActivity();document.querySelector('.drawerList summary').click()",
             "drawer.close();if(view!=='quick'||!cleanChosen.size)throw Error('Pannello');document.body.classList.add('light');syncTheme()"
            ]
            if i>=steps.count {NSApp.terminate(nil);return}
            web.evaluateJavaScript(steps[i]){_,err in if let err {print(err)}}
            capture(i,0);return
        }
        if CommandLine.arguments.contains("--access-test") {
            let steps=["diskIntro()","dialog.close();page('disk')","page('status')","if(!live.disk||!live.memory)throw Error('Dati mancanti');document.querySelector('.tile.disk').click()"]
            if i>=steps.count {NSApp.terminate(nil);return}
            web.evaluateJavaScript(steps[i]){_,err in if let err {print(err)}}
            capture(i,0);return
        }
        if CommandLine.arguments.contains("--motion-test") {
            window.setContentSize(NSSize(width:880,height:635))
            let steps=[
             "page('clean');if(!document.querySelector('.workbench')||document.querySelector('canvas'))throw Error('Home nuova mancante');window.first=document.querySelector('.scopeMac')",
             "document.querySelector('.scopeAI').click();if(!aiOnly||document.activeElement!==document.querySelector('.scopeAI'))throw Error('Selezione IA');if(!matchMedia('(prefers-reduced-motion: reduce)').matches&&!document.querySelector('.workbenchCopy').getAnimations().length)throw Error('Ingresso immobile')",
             "document.querySelector('.scopeMac').click();if(aiOnly||document.querySelector('.scopeMac').getAttribute('aria-pressed')!=='true')throw Error('Torna al Mac');loading('Analisi in corso…');window.bar=document.querySelector('.scanSlats i');window.barStart=getComputedStyle(bar).transform",
             "if(!matchMedia('(prefers-reduced-motion: reduce)').matches&&(!bar.getAnimations().length||barStart===getComputedStyle(bar).transform))throw Error('Scansione immobile');page('optimize');if(!document.querySelector('.scopePanel')||document.querySelector('canvas'))throw Error('Ottimizza');projectStart();if(!document.querySelector('.reportGlyph'))throw Error('Report');"
            ]
            if i>=steps.count {print("OK · clean and AI scope, focus, animation, scan feedback and reports");exit(0)}
            web.evaluateJavaScript(steps[i]+";true"){_,err in
                if let err {print(err);exit(1)}
                DispatchQueue.main.asyncAfter(deadline:.now()+0.24){
                    if i==0,let path=ProcessInfo.processInfo.environment["ORBITA_PREVIEW_PATH"] {
                        self.web.takeSnapshot(with:nil) { image,_ in
                            if let data=image?.tiffRepresentation {
                                try? NSBitmapImageRep(data:data)?.representation(using:.png,properties:[:])?.write(to:URL(fileURLWithPath:path))
                            }
                            self.snapshot(i+1)
                        }
                    } else {self.snapshot(i+1)}
                }
            }
            return
        }
        if CommandLine.arguments.contains("--flow-test") {
            let steps=["page('clean')","window.prev=document.querySelector('.workbench');document.querySelector('.scopeAI').click()","if(!aiOnly||!document.querySelector('.workbench'))throw Error('Ambito IA');document.querySelector('.scopeMac').click()","if(aiOnly||!document.querySelector('.workbench'))throw Error('Ambito Mac');page('optimize');preview('optimize',true)","if(!cache.optimize||cache.optimize.code)throw Error('Verifica');document.querySelector('.maint .primary').click()","if(applying||!main.innerText.includes('applicate · 2'))throw Error('Applicazione');tool('installer')","tool('slim')","tool('purge')","void mac('chooseProject')","if(!projectPath||cache.purge.code)throw Error('Progetto');page('clean')"]
            if i>=steps.count {NSApp.terminate(nil);return}
            web.evaluateJavaScript(steps[i]){_,err in if let err {print(err)}}
            capture(i,0);return
        }
        if CommandLine.arguments.contains("--apps-test") && i==8 {NSApp.terminate(nil);return}
        if CommandLine.arguments.contains("--selection-test") && i == 7 {NSApp.terminate(nil);return}
        if CommandLine.arguments.contains("--ux-test") {
            let steps=["page('status')","document.querySelector('.proc button').click()","page('clean');list('quick',true)","hero('clean')","document.querySelector('.scopeAI').click()","list('quick')","page('apps')","{let i=Number(document.querySelector('.appRow input:not(:disabled)').dataset.index);chooseApp(i,true);document.querySelector('.picked').scrollIntoView()}","document.querySelector('.detailSize').click()","document.querySelector('.brand').click()","page('clean');openAIGroup();document.querySelector('.scopeMac').click();if(aiOnly)throw Error('Terra')","page('optimize')","page('clean');list('quick');bulk('safe');if(aiChosen.size)throw Error('Selezione IA')","page('apps');if(!appsChosen.size||opened.size)throw Error('Selezione app')"]
            if i==13 {window.setContentSize(NSSize(width:880,height:635))}
            if i>=steps.count {NSApp.terminate(nil);return}
            web.evaluateJavaScript(steps[i]){_,err in if let err {print(err)}}
            capture(i,0);return
        }
        let pages = ["status","quick","apps","disk","optimize","clean","expanded","small","home","library","back"]
        if i >= pages.count {NSApp.terminate(nil);return}
        let action = i == 1 ? "page('clean');list('quick',true)" : i == 6 ? "preview('history')" : "page('\(pages[i])')"
        let js = i == 6 ? "page('clean');list('quick');toggleGroup(0);bulk('safe')" : i == 7 ? "page('apps');{let idx=Number(document.querySelector('.appRow input:not(:disabled)').dataset.index);chooseApp(idx,true);document.querySelector('.application.picked')?.scrollIntoView()}" : i == 5 ? "delete cache.quick;page('clean')" : action
        let actual = i==5 ? "page('clean');{const rows=cache.quick;delete cache.quick;hero('clean');cache.quick=rows}" : js
        if i==7 && !CommandLine.arguments.contains("--disk-test") {window.setContentSize(NSSize(width:880,height:635))}
        let drilling = ["page('disk');openDisk(cache.disk.findIndex(r=>r.path.startsWith('/Users/')))","openDisk(cache.disk.findIndex(r=>r.name==='Library'))","goDisk(-10)"]
        web.evaluateJavaScript(i>=8 ? drilling[i-8] : actual){_,err in if let err {print(err)} }
        capture(i,0)
    }
    func capture(_ i:Int,_ count:Int) {
        DispatchQueue.main.asyncAfter(deadline:.now()+1) {
            let access=CommandLine.arguments.contains("--access-test")
            if access && i==2 && count<8 {self.capture(i,count+1);return}
            let activityTest=CommandLine.arguments.contains("--activity-test")
            if activityTest && [0,4].contains(i) && count<2 {self.capture(i,count+1);return}
            let flow=CommandLine.arguments.contains("--reports-test") || activityTest || access || CommandLine.arguments.contains("--flow-test") || CommandLine.arguments.contains("--motion-test")
            if flow && count<150 && !self.busy.isEmpty {self.capture(i,count+1);return}
            let ux=flow || CommandLine.arguments.contains("--ux-test")
            if !flow && ux && count<100 && ((i==0 && count<6) || (i==2 && self.catalogs["quick"]==nil) || (i==6 && self.catalogs["apps"]==nil) || (i==7 && count<2)) {
                self.capture(i,count+1);return
            }
            if !ux && ((i>=8 && (count<1 || self.busy.contains("disk")) && count<60) || (i==0 && count<9 || i==7 && count<3) || ([1,2,3].contains(i) && self.catalogs[["","quick","apps","disk"][i]] == nil && count < 120)) {
                self.capture(i,count+1)
                return
            }
            if !CommandLine.arguments.contains("--motion-test") {self.web.evaluateJavaScript("document.getAnimations().forEach(a=>{if(a.effect.getTiming().iterations===1)a.finish()})")}
            self.web.takeSnapshot(with:nil) { img,err in
                if let data = img?.tiffRepresentation {
                    try? NSBitmapImageRep(data:data)?.representation(using:.png,properties:[:])?.write(to:URL(fileURLWithPath:"/private/tmp/orb14-\(i).png"))
                }
                self.snapshot(CommandLine.arguments.contains("--apps-test") && i==2 ? 7 : CommandLine.arguments.contains("--disk-test") && i==3 ? 8 : CommandLine.arguments.contains("--selection-test") && i==1 ? 6 : i+1)
            }
        }
    }
    #endif
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage) {
        guard message.frameInfo.isMainFrame,message.frameInfo.request.url?.isFileURL == true,
              let input=message.body as? Record else {return}
        var data=input
        let confirmation=input["op"] as? String=="confirmTrash"
        let review=trashReview
        if confirmation {
            trashReview=nil
            guard let review,input["key"] as? String==review.token else {return}
            data=review.request
        }
        guard let op=data["op"] as? String else {return}
        let key = data["key"] as? String ?? ""
        if message.webView===menuBar.webView {
            if menuBar.handle(op,key) {return}
            guard ["ps","process"].contains(op),menuBar.visible else {return}
        }
        if op=="diskSwipeScope" {
            diskSwipeScope=key=="on"
            if !diskSwipeScope {pageSwipe=PageSwipe();swallowSwipeMomentum=false}
            return
        }
        if op=="openSystemMenuBarSettings" {if !test {menuBar.openSystemMenuBarSettings()};return}
        if op=="queryMenuBarEnabled" {send("menuBarEnabled",["enabled":menuBar.enabled,"placed":menuBar.itemIsPlaced]);return}
        if op=="setMenuBarEnabled" {
            guard ["on","off"].contains(key),!test else {return}
            OrbitaMenuBar.saveChoice(key=="on",in:UserDefaults.standard)
            menuBar.configure()
            send("menuBarEnabled",["enabled":menuBar.enabled,"placed":menuBar.itemIsPlaced])
            return
        }
        if test && CommandLine.arguments.contains("--help-test") && op=="ps" {return}
        if op=="queryUpdateState" {updateState();return}
        if op=="setOrbitaAutoCheck" || op=="setOrbitaAutoInstall" {
            guard !test,!applying,["on","off"].contains(key) else {return}
            if op=="setOrbitaAutoCheck" {orbitaUpdater.setAutoCheck(key=="on")}
            else {orbitaUpdater.setAutoInstall(key=="on")}
            updateState()
            return
        }
        if op=="checkOrbitaUpdates" {checkOrbitaUpdates(nil);return}
        if op=="openAuthorGithub" {
            if !test,let url=URL(string:"https://github.com/golfettina") {NSWorkspace.shared.open(url)}
            return
        }
        if op=="setLanguage" {
            guard !applying,["system","it","en"].contains(key) else {return}
            let next=Self.chooseLanguage(preference:key,preferred:Locale.preferredLanguages)
            languagePreference=key
            if !test {UserDefaults.standard.set(key,forKey:"OrbitaLanguage")}
            if next==appLanguage {
                web.evaluateJavaScript("window.orbitaPreference='"+key+"';showPreferences()")
                return
            }
            let pages=["clean","apps","optimize","disk","status"]
            let index=(data["ids"] as? [Int])?.first ?? 0
            restorePage=pages.indices.contains(index) ? pages[index] : "clean"
            reopenPreferences=true
            watchMain=false
            loaded=false
            appLanguage=next
            menuBar.refreshLanguage()
            refreshMonitor()
            configureMenus()
            loadLocalizedPage()
            return
        }
        if activityAction(op,key,data){return}
        if op=="diskPermission" {
            if !test,let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
                NSWorkspace.shared.open(url)
            }
            return
        }
        if op=="revealOrbita" {
            if !test {NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])}
            return
        }
        if op=="checkAccess" {reportAccess();return}
        let needsDisk=(op=="list" && ["quick","disk"].contains(key)) || (op=="preview" && tasks.contains(key)) || op=="apply" || op=="related"
        if needsDisk && !diskAccessAvailable() && !(test && CommandLine.arguments.contains("--navigation-test") && key=="disk" && op=="list") {
            if op=="related",let i=(data["ids"] as? [Int])?.first {
                send("related",[i,[]] as [Any])
                reportAccess()
            } else if op=="apply" {
                send("finished",["code":1,"output":"Accesso completo al disco non disponibile. Ripeti la verifica."])
            } else {send("blocked",key)}
            return
        }
        if op=="defaultProject",!applying,!busy.contains("purge") {
            projectFolder=nil;verified.remove("purge");send("project","");return
        }
        if op=="chooseProject",!applying,!busy.contains("purge") {
            #if SNAPSHOT
            guard let idx=CommandLine.arguments.firstIndex(of:"--sample"),CommandLine.arguments.indices.contains(idx+1) else {return}
            let folder=URL(fileURLWithPath:CommandLine.arguments[idx+1])
            #else
            let picker=NSOpenPanel()
            picker.canChooseFiles=false
            picker.canChooseDirectories=true
            picker.allowsMultipleSelection=false
            picker.prompt=appLanguage=="en" ? "Analyze" : "Analizza"
            picker.title="File generati dai progetti"
            picker.message=appLanguage=="en" ? "Choose the project folder. Orbita looks for caches and build files inside it. Scanning does not delete anything." : "Scegli la cartella che contiene il codice del progetto. Orbita cercherà nelle sottocartelle cache e file di compilazione. Questa analisi non elimina file."
            if let folder=projectFolder {picker.directoryURL=URL(fileURLWithPath:folder)}
            guard picker.runModal() == .OK,let folder=picker.url else {return}
            #endif
            let path=folder.resolvingSymlinksInPath().standardizedFileURL.path
            guard path != "/",path != home.path,!path.contains("\n") else {
                send("notice","Scegli una cartella di progetto più specifica.");return
            }
            projectFolder=path
            verified.remove("purge")
            send("project",path)
            return
        }
        if op == "drag",let event = NSApp.currentEvent {window.performDrag(with:event);return}
        if op=="stop" {watchMain=false;refreshMonitor();return}
        if op=="watch" {watchMain=true;refreshMonitor();return}
        if op=="settings",!test {
            let links=["startup":"x-apple.systempreferences:com.apple.LoginItems-Settings.extension","storage":"x-apple.systempreferences:com.apple.settings.Storage"]
            if let link=links[key],let url=URL(string:link){NSWorkspace.shared.open(url)}
            return
        }
        if op=="process",!test,let pid=(data["ids"] as? [Int])?.first,
           let row=catalogs["ps"]?.first(where:{$0["pid"] as? Int == pid}),let name=row["name"] as? String {
            if key=="finder" {
                guard let path=row["path"] as? String,path.hasPrefix("/"),FileManager.default.fileExists(atPath:path) else {
                    send("notice","Percorso non disponibile");return
                }
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath:path)])
            } else if key=="name" || key=="pid" {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(key=="pid" ? String(pid) : name,forType:.string)
                send("notice",key=="pid" ? "PID copiato" : "Nome copiato")
            }
            return
        }
        if op=="login" {
            let rows=loginFiles()
            catalogs["login"]=rows;send("login",rows);return
        }
        if op=="related",let i=(data["ids"] as? [Int])?.first,let rows=catalogs["apps"],rows.indices.contains(i) {
            let generation=appGeneration
            DispatchQueue.global(qos:.utility).async {
                let items=relatedFiles(rows[i])
                DispatchQueue.main.async {
                    guard generation==self.appGeneration else {return}
                    self.catalogs["extra-\(i)"]=items
                    self.send("related",[i,items] as [Any])
                }
            }
            return
        }
        if op=="summary",let rows=catalogs["quick"],let ids=data["ids"] as? [Int],!test {
            let paths=ids.filter{rows.indices.contains($0)}.compactMap{rows[$0]["path"] as? String}
            if !paths.isEmpty {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(paths.joined(separator:"\n"),forType:.string)
                send("notice","Percorsi copiati")
            }
            return
        }
        if op == "store",!test {NSWorkspace.shared.open(URL(string:"macappstore://showUpdatesPage")!);return}
        if op == "stats" {send("stats",stats());return}
        if op == "reveal" || op == "trash" || op == "copy" {
            guard let ids = data["ids"] as? [Int],let rows = catalogs[key] else {return}
            var urls = ids.compactMap { i -> URL? in
                guard rows.indices.contains(i),let path = rows[i]["path"] as? String else {return nil}
                return URL(fileURLWithPath:path)
            }
            if op == "copy",let url=urls.first {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(url.path,forType:.string)
                send("notice","Percorso copiato")
                return
            }
            if op == "reveal" {NSWorkspace.shared.activateFileViewerSelecting(urls);return}
            guard !applying,["quick","apps","disk"].contains(key),!urls.isEmpty,urls.count==ids.count,!busy.contains(key) else {return}
            if key=="disk" {
                for (i,u) in zip(ids,urls) {
                    if let reason=diskRestriction(u,user:home,app:Bundle.main.bundleURL) {send("notice",reason);return}
                    guard let id=rows[i]["fileID"] as? String,ActivityLog.identity(u)==id else {send("notice","Elemento cambiato. Aggiorna la mappa.");return}
                }
            }
            if key=="quick" {
                let activeNames=runningNames()
                if ids.contains(where:{!rows.indices.contains($0) || active(rows[$0],names:activeNames)}) {
                    send("notice","Chiudi le app in uso e aggiorna la scansione.");return
                }
            }
            if key=="apps" {
                let running=Set(NSWorkspace.shared.runningApplications.compactMap{$0.bundleURL?.standardizedFileURL.path})
                if urls.contains(where:{running.contains($0.standardizedFileURL.path) || $0.pathExtension != "app"}) {
                    send("notice","Chiudi le app selezionate prima di continuare.")
                    return
                }
            }
            var sizes=[String:Int64]()
            for i in ids where rows.indices.contains(i) {
                if let path=rows[i]["path"] as? String {sizes[path]=(rows[i]["bytes"] as? NSNumber)?.int64Value}
            }
            if key=="apps",let extra=data["extras"] as? [[Int]] {
                for pair in extra {
                    guard pair.count==2,ids.contains(pair[0]),let parts=catalogs["extra-\(pair[0])"],parts.indices.contains(pair[1]),
                          let path=parts[pair[1]]["path"] as? String,parts[pair[1]]["accessible"] as? Bool==true else {return}
                    let u=URL(fileURLWithPath:path)
                    guard u.resolvingSymlinksInPath().path==path, fm.fileExists(atPath:path) else {send("notice","Aggiorna l’elenco delle app.");return}
                    sizes[path]=(parts[pair[1]]["bytes"] as? NSNumber)?.int64Value
                    if !urls.contains(u){urls.append(u)}
                }
            }
            let paths=urls.map{$0.path}
            let identities=urls.compactMap{ActivityLog.identity($0)}
            guard identities.count==urls.count,urls.allSatisfy({$0.path==$0.resolvingSymlinksInPath().path}) else {
                send("notice","Percorso cambiato o non disponibile. Ripeti la scansione.");return
            }
            if !confirmation {
                let token=UUID().uuidString
                trashReview=(token,data,paths,identities)
                let items=paths.map{["path":$0,"bytes":sizes[$0] ?? 0] as Record}
                send("reviewTrash",["token":token,"items":items,"category":key] as Record)
                return
            }
            guard !test,review?.paths==paths,review?.identities==identities else {
                send("notice","Selezione cambiata. Ripeti la scansione.");return
            }
            busy.insert(key)
            self.applying=true
            self.send("recycling",urls.count)
            let snapshot=sizes
            NSWorkspace.shared.recycle(urls) { result,error in
                DispatchQueue.main.async {
                    self.busy.remove(key)
                    self.invalidateDisk()
                    self.applying=false
                    let moved=result.map { from,to in
                        RecycledItem(source:from.path,destination:to.path,identity:ActivityLog.identity(to) ?? "",bytes:snapshot[from.path] ?? 0)
                    }
                    let message=error?.localizedDescription ?? ""
                    let saved=self.activity.record(key,note:message,items:moved,failed:error != nil)
                    self.send(key=="apps" ? "removed" : "trashed",["count":moved.count,"error":message,"saved":saved,"category":key] as Record)
                }
            }
            return
        }
        let apply = op=="apply"
        let list = op == "list" && ["quick","apps","disk"].contains(key)
        let preview = op=="preview" && (tasks.contains(key) || key=="history")
        guard !busy.contains(key),list || preview || (op=="ps" && key=="ps") || (apply && tasks.contains(key)) else {return}
        var options=["ORBITA_GUI":"1","MOLE_DELETE_MODE":"trash"]
        if key=="purge" {options["ORBITA_PROJECT"]=projectFolder}
        if preview {verified.remove(key)}
        if apply {
            guard !applying,verified.remove(key) != nil else {
                send("finished",["code":1,"output":"Ripeti la verifica prima di procedere."]);return
            }
            if key=="slim" {
                let paths=Set(data["ids"] as? [Int] ?? []).compactMap {i in
                    slimOptions.indices.contains(i) ? slimOptions[i]["path"] as? String : nil
                }
                guard !paths.isEmpty else {send("finished",["code":1,"output":"Nessuna app selezionata."]);return}
                options["ORBITA_APPS"]=paths.map{Data($0.utf8).base64EncodedString()}.joined(separator:",")
                options["ORBITA_COUNT"]=String(paths.count)
            }
            applying=true
            options["MOLE_DRY_RUN"]="0"
        }
        let environment=options
        if key=="disk",let ids=data["ids"] as? [Int],let action=ids.first {
            if action == -3 {invalidateDisk()}
            else if action <= -10 {folders=Array(folders.prefix(-10-action))}
            else if action == -1 {folders.removeAll()}
            else if action == -2 {if !folders.isEmpty {folders.removeLast()}}
            else if let rows=catalogs["disk"],rows.indices.contains(action),rows[action]["dir"] as? Bool == true,let path=rows[action]["path"] as? String {
                folders.append(URL(fileURLWithPath:path))
            }
        }
        if key=="disk",let route=data["diskLocation"] as? String {
            guard let saved=visitedDiskRoutes[route],
                  saved.allSatisfy({ (try? $0.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey])).map { $0.isDirectory==true && $0.isSymbolicLink != true } == true }) else {
                send("diskNavigationUnavailable","");return
            }
            folders=saved
        }
        let folder=folders.last
        if key=="disk" {
            send("location",folders.map{$0.lastPathComponent})
            let revision=diskRevision, old=diskIndex
            let roots=[home,URL(fileURLWithPath:"/Applications"),URL(fileURLWithPath:"/Library")]
            busy.insert(key)
            DispatchQueue.global(qos:.userInitiated).async {
                let index=old ?? DiskIndex(roots:roots) { target in
                    DispatchQueue.main.async {self.send("progress",["disk","Indicizzazione · "+target])}
                }
                let rows=index.map {self.diskRows($0,folder:folder)} ?? []
                DispatchQueue.main.async {
                    self.busy.remove(key)
                    if revision != self.diskRevision {
                        self.catalogs.removeValue(forKey:key)
                        self.send("diskInvalidated","Il disco è cambiato durante l’analisi. Aggiorna per ripetere la scansione.")
                        return
                    }
                    self.diskIndex=index
                    if index == nil {
                        self.catalogs.removeValue(forKey:key)
                        self.send("diskInvalidated","Non è stato possibile creare l’indice del disco.")
                        return
                    }
                    let route=folder?.path ?? ""
                    if self.visitedDiskRoutes.count>=160,!self.visitedDiskRoutes.keys.contains(route),
                       let old=self.visitedDiskRoutes.keys.first(where:{$0 != ""}) {
                        self.visitedDiskRoutes.removeValue(forKey:old)
                    }
                    self.visitedDiskRoutes[route]=self.folders
                    self.send("diskRoute",route)
                    self.catalogs[key]=rows
                    self.send(key,rows)
                }
            }
            return
        }
        if key=="apps" {
            appGeneration+=1
            catalogs=catalogs.filter{!$0.key.hasPrefix("extra-")}
        }
        busy.insert(key)
        DispatchQueue.global(qos:.userInitiated).async {
            var value:Any
            let progress:(String)->Void = { text in
                DispatchQueue.main.async {self.send("progress",[key,text])}
            }
            if list {value = inventory(key,progress:progress)}
            else if key == "ps" {value = processes()}
            else {
                let flags=apply ? (key=="purge" ? ["--yes"] : []) : (key=="history" ? [] : ["--dry-run"])
                let script=root.appendingPathComponent("Vendor/bin/"+key+".sh").path
                let (out,code):(String,Int32)
                #if SNAPSHOT
                if apply {
                    (out,code)=shell("/bin/bash",["-c","[[ $MOLE_DRY_RUN == 0 && $ORBITA_GUI == 1 && $# == 0 ]] || exit 1; echo 'Simulazione · Applied 2 optimizations'","snapshot"]+flags,environment:environment,progress:progress)
                } else {
                    (out,code)=shell("/bin/bash",[script]+flags,environment:environment,progress:progress)
                }
                #else
                (out,code)=shell("/bin/bash",[script]+flags,environment:environment,progress:progress)
                #endif
                var apps=[Record]()
                let report=out.components(separatedBy:"\n").filter {line in
                    guard key=="slim",line.hasPrefix("ORBITA_APP ") else {return true}
                    let cols=line.split(separator:" ")
                    if cols.count==3,let bytes=Int(cols[2]),let raw=Data(base64Encoded:String(cols[1])),let path=String(data:raw,encoding:.utf8){
                        apps.append(["path":path,"bytes":bytes,"icon":pngIcon(NSWorkspace.shared.icon(forFile:path))])
                    }
                    return false
                }.joined(separator:"\n")
                value = ["output":String(report.suffix(90000)).replacingOccurrences(of:"\u{1B}\\[[0-9;?]*[a-zA-Z]",with:"",options:.regularExpression),"code":code,"apps":apps] as Record
            }
            DispatchQueue.main.async {
                self.busy.remove(key)
                if apply {
                    self.applying=false
                    self.verified.removeAll()
                    self.invalidateDisk()
                    let outcome=value as? Record
                    self.activity.record(key,failed:(outcome?["code"] as? Int32) != 0)
                    self.send("finished",value)
                    return
                }
                if preview,let result=value as? Record,result["code"] as? Int32 == 0 {
                    self.verified.insert(key)
                    if key=="slim" {self.slimOptions=result["apps"] as? [Record] ?? []}
                }
                if list || key=="ps" {self.catalogs[key] = value as? [[String:Any]]}
                if key=="ps",let rows=value as? [Record] {
                    let running=Dictionary(uniqueKeysWithValues:NSWorkspace.shared.runningApplications.compactMap { app in
                        app.bundleURL.map {(Int(app.processIdentifier),$0.path)}
                    })
                    let prior=Set(self.processIcons.keys)
                    let enriched=rows.map { row -> Record in
                        var entry=row
                        guard let pid=row["pid"] as? Int,let path=row["path"] as? String else { return entry }
                        if let bundle=running[pid] ?? processBundlePath(path) {
                            entry["iconKey"]=bundle
                            if self.processIcons[bundle] == nil {
                                self.processIcons[bundle]=pngIcon(NSWorkspace.shared.icon(forFile:bundle))
                            }
                        }
                        return entry
                    }
                    let keys=Set(enriched.compactMap {$0["iconKey"] as? String})
                    self.processIcons=self.processIcons.filter {keys.contains($0.key)}
                    self.catalogs[key]=enriched
                    if prior != keys {self.send("icons",self.processIcons)}
                    self.send(key,enriched)
                    return
                }
                self.send(key,value)
            }
        }
    }
}
let app = NSApplication.shared
let delegate = Controller()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
