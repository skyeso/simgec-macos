// Standalone build-time icon drawing. No application code is linked.
import AppKit
let dir = URL(fileURLWithPath:"AppIcon.iconset", isDirectory:true)
try FileManager.default.createDirectory(at:dir, withIntermediateDirectories:true)
func color(_ rgb:Int)->NSColor {NSColor(srgbRed:CGFloat(rgb >> 16)/255,green:CGFloat(rgb >> 8 & 255)/255,blue:CGFloat(rgb & 255)/255,alpha:1)}
for base in [16,32,128,256,512] {
 for scale in [1,2] {
 let n = base * scale
 let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
 let g = NSGraphicsContext(bitmapImageRep:bitmap)!
 NSGraphicsContext.saveGraphicsState()
 NSGraphicsContext.current = g
 g.cgContext.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
 func round(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ r:CGFloat)->NSBezierPath {NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:r,yRadius:r)}
 let tile = round(100,100,824,824,192)
 NSGradient(starting:color(0x17226e),ending:color(0x737efe))!.draw(in:tile,angle:70)
 NSColor.white.withAlphaComponent(0.32).setStroke()
 tile.lineWidth=6; tile.stroke()
 let bar = round(205,377,614,270,135)
 NSGradient(starting:color(0xdbedff),ending:.white)!.draw(in:bar,angle:90)
 color(0x28357f).setFill()
 round(256,427,169,170,84).fill()
 color(0xaab9e5).setFill()
 round(475,471,82,82,41).fill()
 color(0x4355c2).setFill()
 let slash = NSBezierPath()
 slash.move(to: .init(x:564,y:300)); slash.line(to:.init(x:797,y:724))
 slash.lineWidth=124; slash.lineCapStyle = .round
 color(0x3947ae).setStroke(); slash.stroke()
 slash.lineWidth=70; color(0x76ffeb).setStroke(); slash.stroke()
 NSGraphicsContext.restoreGraphicsState()
 let name="icon_\(base)x\(base)"+(scale==2 ? "@2x":"")+".png"
 try bitmap.representation(using:.png,properties:[:])!.write(to:dir.appendingPathComponent(name))
 }
}
func record(_ tag:String, _ bytes:Data) -> Data {
    var length = UInt32(bytes.count + 8).bigEndian
    return Data(tag.utf8) + Data(bytes:&length,count:4) + bytes
}
var root = Data()
for (tag,file) in zip(["icp4","icp5","icp6","ic07","ic08","ic09","ic10","ic11","ic12","ic13","ic14"], ["16x16","32x32","32x32@2x","128x128","256x256","512x512","512x512@2x","16x16@2x","32x32@2x","128x128@2x","256x256@2x"]) {
    root += record(tag, try Data(contentsOf:dir.appendingPathComponent("icon_\(file).png")))
}
try record("icns", root).write(to:URL(fileURLWithPath:#filePath).deletingLastPathComponent().appendingPathComponent("AppIcon.icns"))
