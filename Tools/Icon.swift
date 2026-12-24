import Foundation
import CoreGraphics
import ImageIO
for points in [16,32,128,256,512] {
    for scale in 1...2 {
        let pixels = scale * points, s = CGFloat(pixels)
        let space = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(data:nil,width:pixels,height:pixels,bitsPerComponent:8,bytesPerRow:0,space:space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x:s/1024,y:s/1024)
        let outer = CGPath(roundedRect:CGRect(x:94,y:94,width:836,height:836),cornerWidth:198,cornerHeight:198,transform:nil)
        ctx.setShadow(offset:CGSize(width:0,height:-14),blur:24,color:CGColor(gray:0,alpha:0.3))
        ctx.addPath(outer)
        ctx.fillPath()
        ctx.setShadow(offset:.zero,blur:0,color:nil)
        ctx.addPath(outer)
        ctx.clip()
        let gradient = CGGradient(colorsSpace:space,colors:[CGColor(red:0.10,green:0.78,blue:0.69,alpha:1),
             CGColor(red:0.02,green:0.42,blue:0.50,alpha:1),CGColor(red:0.025,green:0.15,blue:0.26,alpha:1)] as CFArray,
             locations:[0,0.56,1])!
        ctx.drawLinearGradient(gradient,start:CGPoint(x:170,y:935),end:CGPoint(x:780,y:80),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        for (i,y) in [510,648,414].enumerated() {
            let x = 310+i*202
            ctx.setLineCap(.round)
            ctx.setLineWidth(76)
            ctx.move(to:CGPoint(x:x,y:282)); ctx.addLine(to:CGPoint(x:x,y:742))
            ctx.setStrokeColor(CGColor(gray:0,alpha:0.24)); ctx.strokePath()
            ctx.move(to:CGPoint(x:x,y:282)); ctx.addLine(to:CGPoint(x:x,y:y))
            ctx.setStrokeColor(CGColor(gray:1,alpha:0.94)); ctx.strokePath()
            ctx.setFillColor(i == 1 ? CGColor(red:1,green:0.80,blue:0.32,alpha:1) : CGColor(gray:1,alpha:1))
            ctx.fillEllipse(in:CGRect(x:x-71,y:y-71,width:142,height:142))
        }
        let path = CommandLine.arguments[1]+"/icon_\(points)x\(points)"+(scale==2 ? "@2x" : "")+".png"
        let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath:path) as CFURL,"public.png" as CFString,1,nil)!
        CGImageDestinationAddImage(dest,ctx.makeImage()!,nil)
        precondition(CGImageDestinationFinalize(dest))
    }
}
// ICNS chunks store a big-endian length followed by a PNG payload.
func chunk(_ tag: String, _ payload: Data) -> Data {
    var size = UInt32(payload.count+8).bigEndian
    return Data(tag.utf8) + withUnsafeBytes(of:&size) { Data($0) } + payload
}
var body = Data()
for (tag, name) in [("icp4","16x16"),("ic11","16x16@2x"),("icp5","32x32"),("ic12","32x32@2x"),
                    ("ic07","128x128"),("ic13","128x128@2x"),("ic08","256x256"),("ic14","256x256@2x"),
                    ("ic09","512x512"),("ic10","512x512@2x")] {
    let url = URL(fileURLWithPath:CommandLine.arguments[1]+"/icon_\(name).png")
    body += chunk(tag,try Data(contentsOf:url))
}
try chunk("icns",body).write(to:URL(fileURLWithPath:CommandLine.arguments[2]))
