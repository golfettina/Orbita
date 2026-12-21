import Foundation
@main struct UpdateCheckerTests {
    @MainActor static func main() {
        let safeURL="https://updates.example.org/orbita/appcast.xml"
        let publicKey=Data(repeating:1,count:32).base64EncodedString()
        func accepts(_ url:String,_ key:String)->Bool {
            OrbitaUpdateConfiguration.trustedFeed(in:["SUFeedURL":url,"SUPublicEDKey":key]) != nil
        }
        precondition(accepts(safeURL,publicKey))
        for url in ["","appcast.xml","http://updates.example.org/appcast.xml","file:///tmp/appcast.xml","https://","https://account:password@updates.example.org/","https://updates.example.org/#fragment"] {
            precondition(!accepts(url,publicKey),url)
        }
        for key in ["","invalid!"," "+publicKey,Data(repeating:0,count:32).base64EncodedString(),Data(repeating:1,count:31).base64EncodedString()] {
            precondition(!accepts(safeURL,key),key)
        }
        precondition(OrbitaUpdateConfiguration.trustedFeed(in:["SUFeedURL":safeURL])==nil)
        precondition(OrbitaUpdateConfiguration.installedVersion(in:["CFBundleShortVersionString":"1.0","CFBundleVersion":"24"])=="1.0")
        precondition(OrbitaUpdateConfiguration.installedVersion(in:["CFBundleVersion":"24"])=="24")
        let json = Data(#"{"tag_name":"v0.25.0","draft":false,"prerelease":false}"#.utf8)
        precondition(OrbitaReleaseDiscovery.interpret(json,status:200,official:true,installed:"0.24.0") == .available("0.25.0"))
        precondition(OrbitaReleaseDiscovery.interpret(json,status:200,official:true,installed:"0.26.0") == .current)
        precondition(OrbitaReleaseDiscovery.interpret(nil,status:404,official:true,installed:"0.24.0") == .none)
        precondition(OrbitaReleaseDiscovery.interpret(json,status:200,official:false,installed:"0.24.0") == .failed)
        precondition(OrbitaReleaseDiscovery.interpret(nil,status:403,official:true,installed:"0.24.0") == .failed)
        precondition(OrbitaReleaseDiscovery.version("v0.26.0-beta")==nil)
        let updater=OrbitaUpdater(disabledForTests:true)
        updater.start()
        updater.setAutoCheck(true)
        updater.setAutoInstall(true)
        precondition(!updater.isConfigured && !updater.canCheck)
        precondition(updater.state()["autoInstall"] as? Bool == false)
        updater.check(nil)
        print("OK · requires HTTPS and bundled signing key; disabled updater does not start, network, or persist opt-in")
    }
}
