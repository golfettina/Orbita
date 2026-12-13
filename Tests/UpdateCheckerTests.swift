import Foundation
@main struct UpdateCheckerTests {
    static func main() {
        let now=Date(timeIntervalSince1970:1_000_000)
        precondition(MoleUpdates.isDue(last:nil,now:now,automatic:true))
        precondition(!MoleUpdates.isDue(last:nil,now:now,automatic:false))
        precondition(!MoleUpdates.isDue(last:now-3599,now:now,automatic:true))
        precondition(MoleUpdates.isDue(last:now-21600,now:now,automatic:true))
        func payload(_ tag:String,draft:Bool=false,prerelease:Bool=false)->Data {
            (try? JSONSerialization.data(withJSONObject:["tag_name":tag,"draft":draft,"prerelease":prerelease])) ?? Data()
        }
        func compare(_ tag:String)->UpdateOutcome {
            MoleUpdates.interpret(payload(tag),status:200,host:"api.github.com",bundled:"1.77.0")
        }
        precondition(compare("V1.77.0") == .current("V1.77.0"))
        precondition(compare("v1.100.0") == .available("v1.100.0"))
        precondition(compare("V1.7.7") == .current("V1.7.7"))
        precondition(compare("V1.78.0-rc.1") == .unavailable)
        precondition(MoleUpdates.interpret(payload("V1.78.0",draft:true),status:200,host:"api.github.com",bundled:"1.77.0") == .unavailable)
        precondition(MoleUpdates.interpret(payload("V1.78.0",prerelease:true),status:200,host:"api.github.com",bundled:"1.77.0") == .unavailable)
        precondition(MoleUpdates.interpret(payload("V1.78.0"),status:200,host:"example.com",bundled:"1.77.0") == .unavailable)
        precondition(MoleUpdates.interpret(Data(),status:429,host:"api.github.com",bundled:"1.77.0") == .limited)
        print("OK · stable releases, latest vs installed, invalid tags, rate limits and automatic cadence")
    }
}
