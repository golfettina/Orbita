import Cocoa
import IOKit
import SystemConfiguration

@_silgen_name("usedPhysicalMemory") private func usedPhysicalMemory()->UInt64

func primaryInterface()->String? {
    for proto in ["IPv4","IPv6"] {
        if let route=SCDynamicStoreCopyValue(nil,"State:/Network/Global/\(proto)" as CFString) as? [String:Any],
           let name=route["PrimaryInterface"] as? String {return name}
    }
    return nil
}

func topMemory(_ raw:Substring)->Int? {
    let token=raw.filter{$0 != "+" && $0 != "-"}
    let units:[Character:Double]=["K":1024,"M":1048576,"G":1073741824,"B":1]
    guard let suffix=token.last,let factor=units[suffix],let n=Double(token.dropLast()),n>=0,n*factor<Double(Int.max) else {return nil}
    return Int(n*factor)
}


@_silgen_name("temperatures") private func temperatures(_ cpu:UnsafeMutablePointer<Double>,_ gpu:UnsafeMutablePointer<Double>,_ pmu:UnsafeMutablePointer<Double>)

func gpuLoad() -> Double? {
    var iterator:io_iterator_t = 0
    guard IOServiceGetMatchingServices(kIOMainPortDefault,IOServiceMatching("IOAccelerator"),&iterator)==KERN_SUCCESS else {return nil}
    defer {IOObjectRelease(iterator)}
    var peak:Double?
    while true {
        let service = IOIteratorNext(iterator)
        if service == 0 {break}
        defer {IOObjectRelease(service)}
        if let props = IORegistryEntryCreateCFProperty(service,"PerformanceStatistics" as CFString,kCFAllocatorDefault,0)?.takeRetainedValue() as? [String:Any],
           let usage = props["Device Utilization %"] as? NSNumber {peak=max(peak ?? 0,usage.doubleValue)}
    }
    return peak
}

func pngIcon(_ image:NSImage?) -> String {
    guard let image,let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:64,pixelsHigh:64,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0) else {return ""}
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:bitmap)
    image.draw(in:NSRect(x:0,y:0,width:64,height:64))
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using:.png,properties:[:])?.base64EncodedString() ?? ""
}

func processBundlePath(_ path: String) -> String? {
    guard path.hasPrefix("/") else {return nil}
    var components=[String]()
    for part in path.split(separator:"/") {
        components.append(String(part))
        if part.lowercased().hasSuffix(".app") {
            return "/"+components.joined(separator:"/")
        }
    }
    return nil
}

func processes() -> [[String:Any]] {
    let power = shell("/usr/bin/top",["-l","2","-s","1","-stats","pid,power,cpu,mem"]).0
    var watts = [Int:Double](),usage=[Int:Double](),footprints=[Int:Int]()
    for row in power.split(separator:"\n") {
        let cols=row.split(whereSeparator:{$0.isWhitespace})
        if cols.count == 4,let pid=Int(cols[0]),let p=Double(cols[1]) {
            watts[pid]=p;usage[pid]=Double(cols[2]);footprints[pid]=topMemory(cols[3])
        }
    }
    return shell("/bin/ps",["-A","-o","pid=,%cpu=,rss=,ppid=,comm=","-r"]).0.split(separator:"\n").compactMap {line -> [String:Any]? in
        let cols=line.split(maxSplits:4,whereSeparator:{$0.isWhitespace})
        guard cols.count==5,let pid=Int(cols[0]),let cpu=Double(cols[1]),let kb=Int(cols[2]) else {return nil}
        let path=String(cols[4]).trimmingCharacters(in:.whitespaces)
        return ["pid":pid,"parent":Int(cols[3]) ?? -1,"path":path,"cpu":usage[pid] ?? cpu,"memory":footprints[pid] ?? kb*1024,"power":watts[pid] ?? -1,"name":(path as NSString).lastPathComponent]
    }
}

final class Monitor {
    private var child:Process?
    func stop(){
        if let p=child,p.isRunning {p.terminate()}
        child=nil
    }
    func start(_ receive:@escaping ([String:Any])->Void){
        guard child==nil else {return}
        let p=Process(),pipe=Pipe()
        p.executableURL=root.appendingPathComponent("Vendor/bin/status-go")
        p.arguments=["--watch","--interval","1s"]
        p.standardOutput=pipe
        p.standardError=FileHandle.nullDevice
        p.standardInput=FileHandle.nullDevice
        do {try p.run()} catch {receive(["error":error.localizedDescription]);return}
        child=p
        let gpuSamples=GPUSamples()
        gpuSamples.start()

        DispatchQueue.global(qos:.utility).async {
            defer {gpuSamples.stop()}
            var lastDisk=stats(),diskTime=ProcessInfo.processInfo.systemUptime
            var buffer=Data()
            while p.isRunning {
                let part=pipe.fileHandleForReading.availableData
                if part.isEmpty {break}
                buffer.append(part)
                while let idx=buffer.firstIndex(of:10) {
                    let line=Data(buffer[..<idx])
                    buffer.removeSubrange(...idx)
                    guard let obj=try? JSONSerialization.jsonObject(with:line) as? [String:Any] else {continue}
                    var out=obj.filter{["cpu","gpu","batteries","thermal","memory","hardware","health_score","health_score_msg","uptime_seconds","network","disk_io","bluetooth"].contains($0.key)}
                    // Preserve Mole's inputs before Orbita replaces or enriches display readings.
                    if let cpu=obj["cpu"] as? Record,let memory=obj["memory"] as? Record,
                       let usage=cpu["usage"],let ram=memory["used_percent"],
                       let uptime=obj["uptime_seconds"] {
                        let thermal=obj["thermal"] as? Record,io=obj["disk_io"] as? Record
                        let disks=(obj["disks"] as? [Record] ?? []).map {$0.filter {["used_percent","smart_status"].contains($0.key)}}
                        let batteries=(obj["batteries"] as? [Record] ?? []).map {$0.filter {["capacity","cycle_count","health"].contains($0.key)}}
                        out["moleHealthInput"]=["cpu":usage,"ram":ram,"pressure":memory["pressure"] ?? "",
                                                "disks":disks,"batteries":batteries,
                                                "temperature":thermal?["cpu_temp"] ?? 0,
                                                "io":(io?["read_rate"] as? Double ?? 0)+(io?["write_rate"] as? Double ?? 0),
                                                "uptime":uptime] as Record
                    }
                    var c=0.0,g=0.0,m=0.0
                    temperatures(&c,&g,&m)
                    out["sensors"]=[c,g,m]
                    out["thermalState"]=ProcessInfo.processInfo.thermalState.rawValue
                    out["gpuLoad"]=gpuSamples.average() ?? gpuLoad()
                    out["interface"]=primaryInterface()
                    let used=usedPhysicalMemory(),total=ProcessInfo.processInfo.physicalMemory
                    if var memory=out["memory"] as? Record,used>0,used<=total {
                        memory["used"]=used
                        memory["total"]=total
                        memory["used_percent"]=100*Double(used)/Double(total)
                        out["memory"]=memory
                    }
                    let now=ProcessInfo.processInfo.systemUptime
                    if now-diskTime>10 {lastDisk=stats();diskTime=now}
                    out["disk"]=lastDisk
                    let frame=out
                    DispatchQueue.main.async {if self.child===p {receive(frame)}}
                }
            }
            DispatchQueue.main.async {
                if self.child===p {self.child=nil;receive(["error":"Monitor interrotto"])}
            }
        }
    }
}

private final class GPUSamples {
    private let queue=DispatchQueue(label:"local.orbita.gpu",qos:.utility)
    private lazy var timer=DispatchSource.makeTimerSource(queue:queue)
    private var samples=[Double]()
    func start(){
        timer.schedule(deadline:.now(),repeating:.milliseconds(250),leeway:.milliseconds(30))
        timer.setEventHandler { [weak self] in
            guard let self,let load=gpuLoad(),(0...100).contains(load) else {return}
            self.samples.append(load)
            if self.samples.count>8 {self.samples.removeFirst()}
        }
        timer.resume()
    }
    func average()->Double? {
        queue.sync {
            defer {samples.removeAll(keepingCapacity:true)}
            return samples.isEmpty ? nil : samples.reduce(0,+)/Double(samples.count)
        }
    }
    func stop(){timer.cancel()}
}
