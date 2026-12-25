import AppKit

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16)/255, green: CGFloat(hex >> 8 & 255)/255, blue: CGFloat(hex & 255)/255, alpha: alpha)
}
func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> CGPath {
    CGPath(roundedRect: CGRect(x:x,y:y,width:w,height:h), cornerWidth:r, cornerHeight:r, transform:nil)
}
func tile(_ inset:CGFloat) -> CGPath {
    let a = 100 + inset, b = 1024 - a, r = 230 - inset
    let k:CGFloat = 0.31
    let p = CGMutablePath()
    p.move(to: CGPoint(x:a+r,y:a))
    p.addLine(to: CGPoint(x:b-r,y:a))
    p.addCurve(to: CGPoint(x:b,y:a+r), control1: CGPoint(x:b-r*k,y:a), control2: CGPoint(x:b,y:a+r*k))
    p.addLine(to: CGPoint(x:b,y:b-r))
    p.addCurve(to: CGPoint(x:b-r,y:b), control1: CGPoint(x:b,y:b-r*k), control2: CGPoint(x:b-r*k,y:b))
    p.addLine(to: CGPoint(x:a+r,y:b))
    p.addCurve(to: CGPoint(x:a,y:b-r), control1: CGPoint(x:a+r*k,y:b), control2: CGPoint(x:a,y:b-r*k))
    p.addLine(to: CGPoint(x:a,y:a+r))
    p.addCurve(to: CGPoint(x:a+r,y:a), control1: CGPoint(x:a,y:a+r*k), control2: CGPoint(x:a+r*k,y:a))
    p.closeSubpath()
    return p
}
func render(_ n:Int) -> Data {
    let scale = CGFloat(n)/1024
    let c = CGContext(data:nil,width:n,height:n,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.translateBy(x:0,y:CGFloat(n)); c.scaleBy(x:scale,y:-scale)
    func fill(_ p: CGPath,_ co: CGColor) {
        c.addPath(p); c.setFillColor(co); c.fillPath()
    }
    func shadow(_ y:CGFloat,_ radius:CGFloat,_ co:CGColor,_ draw: () -> Void) {
        c.saveGState(); c.setShadow(offset:CGSize(width:0,height:-y*scale),blur:radius*scale,color:co)
        draw(); c.restoreGState()
    }
    func gradient(_ p:CGPath,_ colors:[UInt32],_ x:CGFloat,_ y:CGFloat,_ x2:CGFloat,_ y2:CGFloat) {
        c.saveGState(); c.addPath(p); c.clip()
        let g = CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB)!,colors:colors.map{color($0)} as CFArray,locations:nil)!
        c.drawLinearGradient(g,start:CGPoint(x:x,y:y),end:CGPoint(x:x2,y:y2),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation]); c.restoreGState()
    }
    func radial(_ p:CGPath,_ col: UInt32,_ opacity:CGFloat,_ x:CGFloat,_ y:CGFloat,_ radius:CGFloat) {
        c.saveGState(); c.addPath(p); c.clip()
        let g = CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB)!,colors:[color(col,opacity),color(col,0)] as CFArray,locations:nil)!
        c.drawRadialGradient(g,startCenter:CGPoint(x:x,y:y),startRadius:0,endCenter:CGPoint(x:x,y:y),endRadius:radius,options:[])
        c.restoreGState()
    }
    shadow(14,26,color(0x000621,0.35)){fill(tile(0),color(0x0c2861))}
    gradient(tile(0),[0x92efff,0x2778c7,0x131d58],340,100,520,920)
    gradient(tile(5),[0x1089db,0x0a4eac,0x112f87,0x180d49],310,110,680,910)
    radial(tile(6),0x49fff7,0.65,250,70,520)
    radial(tile(5),0x5154ff,0.65,915,790,490)
    radial(tile(4),0x0782ff,0.55,146,882,400)
    // Drive enclosure
    let body = rounded(194,529,636,221,86)
    shadow(38,58,color(0x00042f,0.66)){fill(body,color(0x050f36))}
    shadow(10,12,color(0x000b36,0.5)){fill(body,color(0x051530))}
    gradient(body,[0x8195aa,0xcad4e4,0xe2e7f0,0xdce8fa,0xced7e5,0xb2c0d7,0x67738d],194,600,830,600)
    gradient(rounded(194,531,636,212,78),[0xb7c0d5,0xf7fcff,0xe7f0ff,0xd6e1f4,0xbac9dd,0xa2b2cf,0x798eae],194,600,830,600)
    let shell=CGMutablePath()
    shell.move(to:.init(x:195,y:576))
    shell.addLine(to:.init(x:246,y:332))
    shell.addCurve(to:.init(x:333,y:265),control1:.init(x:255,y:289),control2:.init(x:280,y:265))
    shell.addLine(to:.init(x:691,y:265))
    shell.addCurve(to:.init(x:778,y:332),control1:.init(x:744,y:265),control2:.init(x:769,y:289))
    shell.addLine(to:.init(x:829,y:576))
    shell.addLine(to:.init(x:829,y:628))
    shell.addLine(to:.init(x:195,y:628)); shell.closeSubpath()
    gradient(shell,[0xffffff,0xdce9f8,0x9daec8],300,273,613,640)
    let top=CGMutablePath()
    top.move(to:.init(x:201,y:572))
    top.addLine(to:.init(x:253,y:331))
    top.addCurve(to:.init(x:333,y:273),control1:.init(x:263,y:288),control2:.init(x:289,y:273))
    top.addLine(to:.init(x:691,y:273))
    top.addCurve(to:.init(x:771,y:331),control1:.init(x:735,y:273),control2:.init(x:761,y:288))
    top.addLine(to:.init(x:823,y:572))
    top.addQuadCurve(to:.init(x:740,y:606),control:.init(x:814,y:606))
    top.addLine(to:.init(x:284,y:606))
    top.addQuadCurve(to:.init(x:201,y:572),control:.init(x:210,y:606))
    gradient(top,[0xf9ffff,0xe1edfa,0xc9d7ea,0xeaf6ff],330,273,545,606)
    gradient(rounded(194,524,636,217,82),[0xffffff,0xceecff,0xa6b8d3],430,527,545,742)
    gradient(rounded(202,536,620,198,74),[0x44516e,0x111c32,0x2c425e],512,536,512,734)
    gradient(rounded(205,543,614,190,70),[0x1b2a4c,0x06132b,0x102843],512,543,512,733)
    // Slotted front
    for i in 0..<(n <= 32 ? 3 : 5) {
        let x = 266 + CGFloat(i)*(n <= 32 ? 58 : 35)
        let w:CGFloat = n <= 32 ? 27 : 16
        fill(rounded(x,614,w,58,w/2),color(0xffffff,0.16))
        fill(rounded(x,611,w,58,w/2),color(0x000718))
    }
    let d:CGFloat = n <= 32 ? 81:48
    let light = rounded(724-d/2,638-d/2,d,d,d/2)
    shadow(0,30,color(0x00fffb)){fill(light,color(0x00faf5))}
    fill(light,color(0x8affff))
    // Pulse
    let pulse = CGMutablePath()
    pulse.addLines(between:[CGPoint(x:335,y:403),CGPoint(x:408,y:403),CGPoint(x:458,y:340),CGPoint(x:531,y:460),CGPoint(x:585,y:384),CGPoint(x:615,y:403),CGPoint(x:690,y:403)])
    c.setLineJoin(.round); c.setLineCap(.round)
    func stroke(_ co:CGColor,_ size:CGFloat) {
        c.addPath(pulse); c.setStrokeColor(co); c.setLineWidth(size); c.strokePath()
    }
    shadow(3,3,color(0xffffff)){stroke(color(0xffffff,0.84),45)}
    stroke(color(0x123975),n <= 32 ? 55:42)
    if n>32 { stroke(color(0x0088c8),24); stroke(color(0x28f4ff),14) }
    return NSBitmapImageRep(cgImage:c.makeImage()!).representation(using:.png,properties:[:])!
}
for sz in [16,32,128,256,512] {
    for mult in [1,2] {
        let data = render(sz*mult)
        let suffix = mult == 2 ? "@2x":""
        try data.write(to:URL(fileURLWithPath:"Icon.iconset/icon_\(sz)x\(sz)\(suffix).png"))
        if sz*mult == 1024 {try data.write(to:URL(fileURLWithPath:"Icon.png"))}
    }
}
