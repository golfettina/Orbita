import AppKit
let image = NSImage(size:NSSize(width:1024,height:1024))
image.lockFocus()
let bg = NSBezierPath(roundedRect:NSRect(x:95,y:95,width:834,height:834),xRadius:192,yRadius:192)
let dark=NSColor(srgbRed:0.09,green:0.12,blue:0.18,alpha:1)
NSGradient(starting:NSColor(srgbRed:0.20,green:0.27,blue:0.38,alpha:1),ending:dark)!.draw(in:bg,angle:-75)
func stroke(_ points:[NSPoint],width:CGFloat,color:NSColor) {
    let path=NSBezierPath()
    guard let first=points.first else {return}
    path.move(to:first)
    for point in points.dropFirst(){path.line(to:point)}
    path.lineWidth=width;path.lineCapStyle = .round;path.lineJoinStyle = .round
    color.setStroke();path.stroke()
}
let accent=NSColor(srgbRed:0.73,green:0.83,blue:1.0,alpha:1)
stroke([.init(x:310,y:650),.init(x:504,y:650),.init(x:608,y:734),.init(x:714,y:734)],width:58,color:accent)
stroke([.init(x:310,y:512),.init(x:714,y:512)],width:65,color:.white)
stroke([.init(x:310,y:374),.init(x:416,y:374),.init(x:520,y:290),.init(x:714,y:290)],width:58,color:accent)
image.unlockFocus()
let dir=FileManager.default.temporaryDirectory.appendingPathComponent("orbita-icon-"+UUID().uuidString)
defer {try? FileManager.default.removeItem(at:dir)}
try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
for size in [16,32,128,256,512] {
 for scale in [1,2] {
 let n=size*scale
 let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
 NSGraphicsContext.saveGraphicsState()
 NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep)
 image.draw(in:NSRect(x:0,y:0,width:n,height:n))
 NSGraphicsContext.restoreGraphicsState()
 try rep.representation(using:.png,properties:[:])!.write(to:dir.appendingPathComponent("icon_\(size)x\(size)"+(scale == 2 ? "@2x":"")+".png"))
 }
}
func chunk(_ type:String,_ data:Data)->Data {
 var len=UInt32(data.count+8).bigEndian
 return Data(type.utf8)+Data(bytes:&len,count:4)+data
}
var icons=Data()
for (type,size) in [("icp4",16),("icp5",32),("ic07",128),("ic08",256),("ic09",512),("ic10",1024)] {
 let name=size==1024 ? "icon_512x512@2x.png" : "icon_\(size)x\(size).png"
 icons.append(chunk(type,try Data(contentsOf:dir.appendingPathComponent(name))))
}
try chunk("icns",icons).write(to:URL(fileURLWithPath:"Orbita.icns"))
