import Foundation

struct MoleVersion: Comparable {
    let parts: [Int]
    init?(_ tag:String) {
        guard tag.range(of: #"^[vV]?[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}$"#, options:.regularExpression) != nil else {return nil}
        let parts=tag.lowercased().trimmingCharacters(in:CharacterSet(charactersIn:"v")).split(separator:".").compactMap{Int($0)}
        guard parts.count==3 else {return nil}
        self.parts=parts
    }
    static func < (lhs:Self,rhs:Self)->Bool {lhs.parts.lexicographicallyPrecedes(rhs.parts)}
}
struct MoleRelease: Decodable {
    let tag_name: String
    let draft: Bool
    let prerelease: Bool
}
enum UpdateOutcome: Equatable {
    case current(String), available(String), limited, unavailable
    var tag:String? {
        switch self {case .current(let tag),.available(let tag):return tag;default:return nil}
    }
    var key:String {
        switch self {case .current:return "current";case .available:return "available";case .limited:return "limited";case .unavailable:return "unavailable"}
    }
}
enum MoleUpdates {
    static let bundled=(Bundle.main.object(forInfoDictionaryKey:"OrbitaMoleVersion") as? String) ?? "1.77.0"
    static let endpoint=URL(string:"https://api.github.com/repos/tw93/Mole/releases/latest")!
    static let releasePage=URL(string:"https://github.com/tw93/Mole/releases/latest")!
    static let allowedModes=["automatic","manual"]
    static func isDue(last:Date?, now:Date, automatic:Bool)->Bool {
        automatic && (last.map{now.timeIntervalSince($0)>=6*3600} ?? true)
    }
    static func interpret(_ data:Data,status:Int,host:String?,bundled:String)->UpdateOutcome {
        guard host=="api.github.com" else {return .unavailable}
        if status==403 || status==429 {return .limited}
        guard status==200,data.count<=512_000,
              let release=try? JSONDecoder().decode(MoleRelease.self,from:data),
              !release.draft,!release.prerelease,
              let actual=MoleVersion(release.tag_name),let installed=MoleVersion(bundled) else {return .unavailable}
        return actual>installed ? .available(release.tag_name) : .current(release.tag_name)
    }
    static func check(_ received:@escaping(UpdateOutcome)->Void) {
        let config=URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest=12;config.timeoutIntervalForResource=15
        config.httpShouldSetCookies=false;config.httpCookieAcceptPolicy = .never
        config.urlCredentialStorage=nil
        let session=URLSession(configuration:config)
        var req=URLRequest(url:endpoint)
        req.setValue("application/vnd.github+json",forHTTPHeaderField:"Accept")
        req.setValue("Orbita-Mole-Version-Check",forHTTPHeaderField:"User-Agent")
        session.dataTask(with:req) {data,response,_ in
            defer {session.finishTasksAndInvalidate()}
            guard let http=response as? HTTPURLResponse else {received(.unavailable);return}
            received(interpret(data ?? Data(),status:http.statusCode,host:http.url?.host,bundled:bundled))
        }.resume()
    }
}
