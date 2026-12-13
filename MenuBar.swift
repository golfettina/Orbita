import Cocoa
import WebKit
import ServiceManagement
import IOKit.pwr_mgt
import CoreAudio
import CoreMediaIO

final class OrbitaMenuBar:NSObject,NSPopoverDelegate,NSWindowDelegate {
    unowned let app:Controller
    private var item:NSStatusItem?
    private let popover=NSPopover()
    private var fallback:NSPanel?
    private var viewController:NSViewController?
    private(set) var webView:WKWebView?
    private var ready=false
    private var loadedLanguage=""
    private var awake:IOPMAssertionID=0
    private var awakeTimer:Timer?
    private var privacyBusy=false
    private var privacy:Record=[:]
    var visible:Bool {popover.isShown || fallback?.isVisible==true}
    static let choiceKey="OrbitaMenuBar"
    static let introKey="OrbitaMenuBarIntroAnswered"
    var enabled:Bool { UserDefaults.standard.bool(forKey:Self.choiceKey) }
    static func needsIntro(_ defaults:UserDefaults) -> Bool {
        !defaults.bool(forKey:introKey)
    }
    static func saveChoice(_ enabled:Bool,in defaults:UserDefaults) {
        defaults.set(enabled,forKey:choiceKey)
        defaults.set(true,forKey:introKey)
    }
    static func finishIntro(accepted:Bool,defaults:UserDefaults,openSettings:()->Void) {
        saveChoice(accepted,in:defaults)
        if accepted {openSettings()}
    }
    static func firstLaunchAlert(english:Bool)->NSAlert {
        let prompt=NSAlert()
        prompt.messageText=english ? "Add Orbita to the menu bar?" : "Aggiungere Orbita alla barra dei menu?"
        prompt.informativeText=english
          ? "See CPU, memory and battery at a glance, even with the Orbita window closed. You can change this anytime in Settings."
          : "Vedi CPU, memoria e batteria anche quando la finestra di Orbita è chiusa. Puoi cambiare idea in Impostazioni."
        prompt.addButton(withTitle:english ? "Add to Menu Bar" : "Aggiungi alla barra dei menu")
        prompt.addButton(withTitle:english ? "Not Now" : "Non ora").keyEquivalent="\u{1B}"
        prompt.alertStyle = .informational
        return prompt
    }
    init(_ app:Controller) {
        self.app=app
        super.init()
        popover.behavior = test ? .applicationDefined : .transient
        popover.delegate=self
    }
    func configure() {
        if enabled && item==nil {
            let item=NSStatusBar.system.statusItem(withLength:24)
            item.autosaveName="OrbitaStatusPanel"
            self.item=item
            let icon=NSImage(systemSymbolName:"waveform.path",accessibilityDescription:"Orbita")?
                .withSymbolConfiguration(.init(pointSize:13,weight:.semibold,scale:.medium))
            icon?.isTemplate=true
            if let button=item.button {
                if let icon {button.image=icon;button.imagePosition = .imageOnly}
                else {button.title="O"}
                button.toolTip="Orbita"
                button.setAccessibilityLabel("Orbita")
                button.target=self
                button.action=#selector(togglePopover(_:))
            }
            item.isVisible=true
        } else if !enabled,let item {
            closePanel()
            NSStatusBar.system.removeStatusItem(item)
            self.item=nil
        }
    }
    var itemIsPlaced:Bool {
        guard let item,let w=item.button?.window else {return false}
        return item.isVisible && w.frame.height>0 && w.frame.width>0 && w.screen?.frame.intersects(w.frame)==true
    }
    @discardableResult
    func openSystemMenuBarSettings() -> Bool {
        guard let url=URL(string:"x-apple.systempreferences:com.apple.ControlCenter-Settings.extension") else {return false}
        return NSWorkspace.shared.open(url)
    }
    func refreshLanguage() {
        if loadedLanguage != app.appLanguage {
            if visible {closePanel()}
            ready=false;popover.contentViewController=nil;fallback?.contentViewController=nil;viewController=nil;webView=nil
        }
    }
    private func makeWeb() {
        guard webView==nil else {return}
        let config=WKWebViewConfiguration()
        let content=config.userContentController
        loadedLanguage=app.appLanguage
        content.addUserScript(WKUserScript(source:"window.orbitaLang='"+loadedLanguage+"';window.orbitaSurface='menu';",injectionTime:.atDocumentStart,forMainFrameOnly:true))
        content.add(app,name:"mac")
        let view=WKWebView(frame:.zero,configuration:config)
        let vc=NSViewController()
        vc.view=view;viewController=vc;popover.contentViewController=vc
        webView=view;view.navigationDelegate=app
        let dir=root.appendingPathComponent("Web")
        view.loadFileURL(dir.appendingPathComponent("index.html"),allowingReadAccessTo:dir)
    }
    @objc func togglePopover(_ sender:Any?) {
        if visible {closePanel();return}
        refreshLanguage();makeWeb()
        let button=item?.button
        let screen=button?.window?.screen ?? NSScreen.main
        let usable=screen?.visibleFrame ?? NSRect(x:0,y:0,width:1200,height:850)
        let size=NSSize(width:368,height:min(748,max(280,usable.height-48)))
        if let button,let anchor=button.window,anchor.frame.height>0,let vc=viewController {
            fallback?.contentViewController=nil
            popover.contentViewController=vc
            popover.contentSize=size
            popover.show(relativeTo:button.bounds,of:button,preferredEdge:.minY)
        }
        if !popover.isShown,let vc=viewController {
            // macOS may hide the status item when space is tight. The app menu can still open the panel.
            popover.contentViewController=nil
            let frame=NSRect(x:usable.maxX-size.width-12,y:usable.maxY-size.height-8,width:size.width,height:size.height)
            let panel=fallback ?? NSPanel(contentRect:frame,styleMask:[.titled,.fullSizeContentView,.nonactivatingPanel],backing:.buffered,defer:false)
            fallback=panel
            panel.isReleasedWhenClosed=false
            panel.delegate=self;panel.level = .popUpMenu
            panel.titlebarAppearsTransparent=true;panel.titleVisibility = .hidden
            for b in [NSWindow.ButtonType.closeButton,.miniaturizeButton,.zoomButton] {panel.standardWindowButton(b)?.isHidden=true}
            panel.contentViewController=vc
            panel.setFrame(frame,display:true)
            panel.makeKeyAndOrderFront(nil)
        }
        app.refreshMonitor()
        if ready {sync(true)}
    }
    private func closePanel() {
        if popover.isShown {popover.close()}
        if let fallback,fallback.isVisible {fallback.orderOut(nil);sync(false);app.refreshMonitor()}
    }
    func windowDidResignKey(_ notification:Notification) {
        if let panel=notification.object as? NSWindow,panel===fallback,panel.isVisible,!test {closePanel()}
    }
    func popoverDidClose(_ notification:Notification) {
        sync(false)
        app.refreshMonitor()
    }
    func loaded() {
        ready=true
        sync(visible)
    }
    private func sync(_ visible:Bool) {
        guard ready else {return}
        send("menuActive",visible)
        guard visible else {return}
        send("stats",stats())
        send("icons",app.processIcons)
        if let frame=app.latestStatus,Date().timeIntervalSince(app.latestStatusAt)<6 {send("live",frame)}
        send("menuState",state())
        inspectPrivacy()
    }
    func send(_ key:String,_ value:Any) {
        guard ready,let webView,let data=try? JSONSerialization.data(withJSONObject:[key,value]) else {return}
        webView.evaluateJavaScript("receiveOrbitaMenu(..."+String(decoding:data,as:UTF8.self)+")")
    }
    private func state()->Record {
        var login="unavailable"
        if #available(macOS 13.0,*) {
            switch SMAppService.mainApp.status {
            case .enabled: login="enabled"
            case .requiresApproval: login="approval"
            case .notRegistered: login="disabled"
            default: break
            }
        }
        let entries=app.activity.entries
        var seen=Set<String>()
        var bytes:Int64=0,removed=0,optimized=0
        for e in entries {
            if e.kind=="optimize" && !e.failed {optimized+=1}
            for f in e.items where ["quick","apps","disk"].contains(e.kind) {
                guard seen.insert(f.destination).inserted else {continue}
                if f.bytes>0&&f.bytes<=Int64.max-bytes {bytes+=f.bytes}
                if e.kind=="apps",f.source.lowercased().hasSuffix(".app"){removed+=1}
            }
        }
        return ["awake":awake != 0,"login":login,"bytes":bytes,"apps":removed,"optimize":optimized,
                "camera":privacy["camera"] ?? "unknown","mic":privacy["mic"] ?? "unknown"]
    }
    private func inspectPrivacy() {
        guard !privacyBusy,visible else {return}
        privacyBusy=true
        DispatchQueue.global(qos:.utility).async { [weak self] in
            let privacy=Self.privacyStatus()
            DispatchQueue.main.async {
                guard let self else {return}
                self.privacyBusy=false
                self.privacy=privacy
                if self.visible {self.send("menuState",self.state())}
            }
        }
    }
    func handle(_ action:String,_ key:String)->Bool {
        guard visible else {return true}
        switch action {
        case "menuPoll":
            inspectPrivacy()
        case "menuRoute":
            guard ["status","scan","settings","history"].contains(key) else {return true}
            closePanel()
            app.showMainWindow(key)
        case "menuPrivacy":
            let section=key=="camera" ? "Privacy_Camera" : key=="mic" ? "Privacy_Microphone" : ""
            if !section.isEmpty,let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?"+section) {
                NSWorkspace.shared.open(url)
            }
        case "menuLogin":
            if #available(macOS 13.0,*) {
                do {
                    if SMAppService.mainApp.status == .enabled {try SMAppService.mainApp.unregister()}
                    else if SMAppService.mainApp.status == .requiresApproval {SMAppService.openSystemSettingsLoginItems()}
                    else {
                        try SMAppService.mainApp.register()
                        if SMAppService.mainApp.status == .requiresApproval {SMAppService.openSystemSettingsLoginItems()}
                    }
                } catch {
                    send("menuError",app.appLanguage=="en" ? "macOS did not change the login setting." : "macOS non ha cambiato l’impostazione di avvio.")
                }
            }
            send("menuState",state())
        case "menuAwake":
            if awake != 0 {releaseAwake()}
            else {
                let rc=IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                                             IOPMAssertionLevel(kIOPMAssertionLevelOn),"Orbita: keep display awake" as CFString,&awake)
                if rc==kIOReturnSuccess {
                    awakeTimer=Timer.scheduledTimer(withTimeInterval:3600,repeats:false){[weak self] _ in
                        guard let self else {return}
                        self.releaseAwake()
                        if self.visible {self.send("menuState",self.state())}
                    }
                } else {
                    awake=0
                    send("menuError",app.appLanguage=="en" ? "macOS did not enable Keep Awake." : "macOS non ha attivato Schermo acceso.")
                }
            }
            send("menuState",state())
        case "menuQuit":
            NSApp.terminate(nil)
        default:return false
        }
        return true
    }
    func releaseAwake() {
        awakeTimer?.invalidate();awakeTimer=nil
        if awake != 0 {IOPMAssertionRelease(awake);awake=0}
    }
    private static func privacyStatus()->Record {
        // Query device/process activity only. No stream is opened and nothing is recorded.
        var cameras=CMIOObjectPropertyAddress(mSelector:CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices),
                    mScope:CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),mElement:CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
        var bytes:UInt32=0
        var camera="unknown",mic="unknown"
        if CMIOObjectGetPropertyDataSize(CMIOObjectID(kCMIOObjectSystemObject),&cameras,0,nil,&bytes)==noErr,
           bytes <= 64_000 {
            var ids=Array(repeating:CMIOObjectID(0),count:Int(bytes)/MemoryLayout<CMIOObjectID>.size)
            var used:UInt32=0
            let size=bytes
            let rc=ids.withUnsafeMutableBytes {p in CMIOObjectGetPropertyData(CMIOObjectID(kCMIOObjectSystemObject),&cameras,0,nil,size,&used,p.baseAddress)}
            if rc==noErr {
                var known=0
                for device in ids.prefix(Int(used)/MemoryLayout<CMIOObjectID>.size) {
                    var q=CMIOObjectPropertyAddress(mSelector:CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere),
                                mScope:CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),mElement:CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
                    var flag:UInt32=0,sz:UInt32=0
                    if CMIOObjectGetPropertyData(device,&q,0,nil,4,&sz,&flag)==noErr {
                        known+=1
                        if flag != 0 {camera="active";break}
                    }
                }
                if camera != "active",known>0,known==ids.count {camera="idle"}
            }
        }
        if #available(macOS 14.2,*) {
            var q=AudioObjectPropertyAddress(mSelector:kAudioHardwarePropertyProcessObjectList,mScope:kAudioObjectPropertyScopeGlobal,mElement:kAudioObjectPropertyElementMain)
            var sz:UInt32=0
            if AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject),&q,0,nil,&sz)==noErr,sz<=64_000 {
                var ids=Array(repeating:AudioObjectID(0),count:Int(sz)/MemoryLayout<AudioObjectID>.size)
                let rc=ids.withUnsafeMutableBytes {p -> OSStatus in
                    guard let buffer=p.baseAddress, p.count>0 else {return noErr}
                    return AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject),&q,0,nil,&sz,buffer)
                }
                if rc==noErr {
                    var known=0
                    for process in ids.prefix(Int(sz)/MemoryLayout<AudioObjectID>.size) {
                        var input=AudioObjectPropertyAddress(mSelector:kAudioProcessPropertyIsRunningInput,mScope:kAudioObjectPropertyScopeGlobal,mElement:kAudioObjectPropertyElementMain)
                        var flag:UInt32=0,n:UInt32=4
                        if AudioObjectGetPropertyData(process,&input,0,nil,&n,&flag)==noErr {
                            known+=1
                            if flag != 0 {mic="active";break}
                        }
                    }
                    if mic != "active",known==ids.count {mic="idle"}
                }
            }
        }
        return ["camera":camera,"mic":mic]
    }
}
