import AppKit
typealias C = CGFloat
typealias Color = NSColor
typealias P = CGPoint
typealias R = CGRect
var g: CGContext { NSGraphicsContext.current!.cgContext }
func hex(_ n:Int)->Color { Color(srgbRed:C(n>>16)/255,green:C(n>>8&255)/255,blue:C(n&255)/255,alpha:1) }
let white = hex(0xffffff), black = hex(0), ink = hex(0x11172c)
var dark = false
var paper:Color { dark ? hex(0x101115) : hex(0xfdfcf9) }
var fg:Color { dark ? hex(0xf6f6f8) : hex(0x1a1b20) }
var sub:Color { dark ? hex(0xb5bac6) : hex(0x5d626d) }
var soft:Color { dark ? hex(0x22242b) : hex(0xf0f0f2) }
var blue:Color { dark ? hex(0x94baff) : hex(0x174fc8) }
var red:Color { dark ? hex(0xff827c) : hex(0xb92826) }
var green:Color { dark ? hex(0x79e4ac) : hex(0x087045) }
var contrast:Color { dark ? hex(0x101115) : white }
func state(_ draw:()->Void){ g.saveGState();draw();g.restoreGState() }
func at(_ x:C,_ y:C,_ scale:C=1,_ angle:C=0,_ draw:()->Void){
    state { g.translateBy(x:x,y:y);g.scaleBy(x:scale,y:scale);g.rotate(by:angle * .pi/180);draw() }
}
func bitmap(_ w:Int,_ h:Int,_ draw:()->Void)->NSBitmapImageRep {
    let b = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w*2,pixelsHigh:h*2,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:b)
    g.translateBy(x:0,y:C(h*2));g.scaleBy(x:2,y:-2)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return b
}
func save(_ b:NSBitmapImageRep,_ name:String) {
    let png = b.representation(using:.png,properties:[:])!
    try! png.write(to:URL(fileURLWithPath:name+".png"))
}
func place(_ b:NSBitmapImageRep,_ rect:R,_ radius:C=0){
    state {
        g.addPath(CGPath(roundedRect:rect,cornerWidth:radius,cornerHeight:radius,transform:nil));g.clip()
        g.translateBy(x:rect.minX,y:rect.maxY);g.scaleBy(x:1,y:-1);g.interpolationQuality = .high
        g.draw(b.cgImage!,in:R(origin:.zero,size:rect.size))
    }
}
func rect(_ x:C,_ y:C,_ w:C,_ h:C,_ r:C,_ color:Color){
    g.setFillColor(color.cgColor)
    g.addPath(CGPath(roundedRect:R(x:x,y:y,width:w,height:h),cornerWidth:r,cornerHeight:r,transform:nil));g.fillPath()
}
func oval(_ x:C,_ y:C,_ w:C,_ h:C,_ color:Color) {
    g.setFillColor(color.cgColor);g.fillEllipse(in:R(x:x-w/2,y:y-h/2,width:w,height:h))
}
func curve(_ nums:[C])->CGPath {
    let p = CGMutablePath();p.move(to:P(x:nums[0],y:nums[1]))
    for i in stride(from:2,to:nums.count,by:6){
        p.addCurve(to:P(x:nums[i+4],y:nums[i+5]),control1:P(x:nums[i],y:nums[i+1]),control2:P(x:nums[i+2],y:nums[i+3]))
    }
    return p
}
func fill(_ n:[C],_ color:Color){ g.setFillColor(color.cgColor);g.addPath(curve(n));g.fillPath() }
func stroke(_ n:[C],_ color:Color,_ w:C){ g.setStrokeColor(color.cgColor);g.setLineWidth(w);g.setLineCap(.round);g.addPath(curve(n));g.strokePath() }
func grad(_ a:Color,_ b:Color,_ x:C,_ y:C,_ X:C,_ Y:C) {
    let ramp = CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB),colors:[a.cgColor,b.cgColor] as CFArray,locations:[0,1])!
    g.drawLinearGradient(ramp,start:P(x:x,y:y),end:P(x:X,y:Y),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
}
func shadow(_ radius:C=12,_ dy:C=4,_ opacity:C=0.10){
    g.setShadow(offset:CGSize(width:0,height:-dy),blur:radius,color:ink.withAlphaComponent(opacity).cgColor)
}
enum Align { case left, mid, right }
func type(_ str:String,_ size:C,_ w:NSFont.Weight,_ color:Color)->NSAttributedString {
    let f = NSFont.systemFont(ofSize:size,weight:w)
    let t = NSMutableAttributedString(string:str,attributes:[.font:f,.foregroundColor:color])
    let face = w >= .semibold ? "Semibold" : w >= .medium ? "Medium" : "Regular"
    let tc = NSFont(name:"PingFangTC-"+face,size:size)!
    for (i,u) in str.utf16.enumerated() where u>255 { t.addAttribute(.font,value:tc,range:NSRange(location:i,length:1)) }
    return t
}
@discardableResult func txt(_ s:String,_ x:C,_ y:C,_ size:C,_ w:NSFont.Weight = .regular,_ color:Color?=nil,_ align:Align = .left)->C {
    let a = type(s,size,w,color ?? fg)
    let width = a.size().width
    let dx:C = align == .mid ? width/2 : align == .right ? width : 0
    let line = CTLineCreateWithAttributedString(a)
    state {
        g.translateBy(x:x-dx,y:y+size*0.369)
        g.scaleBy(x:1,y:-1);g.textMatrix = .identity;g.textPosition = .zero
        CTLineDraw(line,g)
    }
    return width
}
func sym(_ name:String,_ x:C,_ y:C,_ size:C,_ color:Color,_ weight:NSFont.Weight = .medium) {
    let a = NSImage(systemSymbolName:name,accessibilityDescription:nil)!
    let cfg = NSImage.SymbolConfiguration(pointSize:size,weight:weight).applying(.init(paletteColors:[color]))
    let im = a.withSymbolConfiguration(cfg)!
    let s = im.size
    state {
        g.translateBy(x:x,y:y);g.scaleBy(x:1,y:-1)
        im.draw(in:R(x:-s.width/2,y:-s.height/2,width:s.width,height:s.height),from:.zero,operation:.sourceOver,fraction:1)
    }
}
func glass(_ x:C,_ y:C,_ width:C,_ h:C) {
    state { shadow(14,3,0.15);rect(x,y,width,h,h/2,dark ? hex(0x2b2c31) : white) }
    state {
        g.addPath(CGPath(roundedRect:R(x:x+1,y:y+1,width:width-2,height:h-2),cornerWidth:h/2-1,cornerHeight:h/2-1,transform:nil));g.clip()
        grad(dark ? hex(0x37383e) : white,dark ? hex(0x232429) : hex(0xf5f5f5),x,y,x+6,y+h)
    }
}
func chrome(_ back:Bool=false,_ read:Bool=false) {
    rect(0,0,402,874,0,paper)
    rect(138,11,126,37,19,black)
    txt("9:41",70,30,17,.semibold,fg,.mid)
    sym("cellularbars",302,30,13,fg);sym("wifi",327,30,14,fg,.semibold);sym("battery.100percent",355,30,17,fg)
    if back { glass(18,62,46,46);sym("chevron.left",40,85,19,fg,.semibold) }
    if read { glass(249,62,135,46);sym("speaker.wave.2.fill",273,85,16,fg);txt("唸給我聽",294,85,17,.medium) }
}
func tabs(_ which:Int=0) {
    glass(59,782,284,66)
    for i in 0...2 {
        let x:C = 110+C(i)*91, selected = i==which
        if selected {rect(x-46,786,92,58,29,dark ? hex(0x46474e) : hex(0xe9e9eb))}
        let c = selected ? blue : fg
        sym(["hand.raised.fill","chart.bar.fill","person.2.fill"][i],x,805,20,c)
        txt(["檢查","風險","家人"][i],x,829,11,.semibold,c,.mid)
    }
}
func button(_ x:C,_ y:C,_ w:C,_ label:String,_ icon:String?,_ bg:Color,_ text:Color,_ size:C=20) {
    rect(x,y,w,62,31,bg)
    let tw = type(label,size,.semibold,text).size().width
    if let icon {sym(icon,x+(w-tw)/2-5,y+31,18,text,.semibold)}
    txt(label,x+w/2+(icon==nil ? 0 : 15),y+31,size,.semibold,text,.mid)
}
func actions(_ y:C=646,_ label:String="打給台電",_ help:Bool=true) {
    button(24,y,200,label,"phone.fill",green,contrast)
    button(236,y,142,"問家人","person.2.fill",soft,fg)
    if help {
        txt("我已經付錢，或給了資料",191,y+111,18,.medium,blue,.mid)
        sym("chevron.right",304,y+111,13,blue,.semibold)
    }
}
// The palm stays put. Only the finger arches and the thumb open above it.
enum Dye { case ocean,stop,quiet,help,ivory }
func palm(_ x:C,_ y:C,_ size:C,_ dye:Dye,_ open:C=1,_ angle:C=0,_ look:C=0,_ down:C=0) {
    at(x,y,size/180,angle) {
        g.translateBy(x:-84,y:-100)
        let o:C=1
        var outline:[C]=[22,135,
            16,121, 14-11*o,98-25*o, 14-11*o,86-20*o,
            14-11*o,69-22*o, 37-12*o,65-21*o, 39-11*o,83-21*o,
            41-9*o,86-14*o, 41-4*o,97-15*o, 44-6*o,94-10*o,
            46-4*o,91-11*o, 43-9*o,73-26*o, 43-10*o,72-37*o,
            43-10*o,50-36*o, 70-10*o,49-36*o, 70-10*o,72-39*o,
            70-9*o,81-36*o, 70-6*o,90-12*o, 73-7*o,90-13*o,
            78-7*o,90-12*o, 74-4*o,64-31*o, 74-4*o,63-40*o,
            74-4*o,40-39*o, 102-4*o,40-39*o, 102-4*o,63-40*o,
            102-4*o,71-32*o, 99-2*o,90-13*o, 104-3*o,89-12*o,
            108-3*o,89-13*o, 109+2*o,81-33*o, 109+2*o,75-37*o,
            110+2*o,54-35*o, 139+1*o,57-35*o, 136+1*o,79-37*o,
            135,91-33*o, 128-1*o,102-12*o, 131-3*o,105-7*o,
            135-3*o,108-6*o, 137+3*o,97-6*o, 145+2*o,93-8*o,
            159+5*o,86-14*o, 172+6*o,102-15*o, 163+5*o,115-10*o,
            153+4*o,132-8*o, 147,142, 134,154,
            120,168, 98,177, 73,173,
            61,180, 44,184, 31,181,
            27,180, 27,178, 30,175,
            37,169, 39,163, 40,157,
            32,151, 25,143, 22,135]
        // Distribute the same Bézier knots along an ellipse for the listening pose.
        let sweep:C = (364-157) * .pi/180/14
        let handle:C = 4/3*tan(sweep/4)
        for i in 0..<14 {
            let a = 157*C.pi/180+C(i)*sweep, b = a+sweep
            let segment:[C] = [
                89+73*(cos(a)-handle*sin(a)),111+62*(sin(a)+handle*cos(a)),
                89+73*(cos(b)+handle*sin(b)),111+62*(sin(b)-handle*cos(b)),
                89+73*cos(b),111+62*sin(b)]
            for j in 0..<6 {
                let k=2+i*6+j
                outline[k]=segment[j]+(outline[k]-segment[j])*open
            }
        }
        let p=curve(outline)
        let colors:(Int,Int) = switch dye {
        case .ocean: (0x487fff,0x183fd7)
        case .stop: (0xff6251,0xd52227)
        case .quiet: (0x838894,0x515561)
        case .help: (0x28a975,0x00704a)
        case .ivory: (0xffffff,0xfff9ed)
        }
        state {
            g.addPath(p);g.clip()
            grad(hex(colors.0),hex(colors.1),35,28,114,166)
        }
        for cx:C in [68,100] {
            let cy:C = 110+5*open
            if dye != .ivory {oval(cx,cy,27,36,white)}
            oval(cx+look,cy+down,dye == .ivory ? 17:14,dye == .ivory ? 30:24,ink)
        }
    }
}
let options=["收到訊息","接到電話","覺得怪怪的","已經付錢了"]
let glyph=["message","phone","questionmark.bubble","creditcard"]
func homeA() {
    chrome()
    palm(201,190,155,.ocean,1,-11,1,3)
    txt("你遇到什麼事？",209,321,33,.semibold,fg,.mid)
    for i in 0...3 {
        let y:C=385+C(i)*87
        rect(24,y,354,74,24,soft)
        sym(glyph[i],62,y+37,24,blue,.medium)
        txt(options[i],100,y+37,23,.medium)
        sym("chevron.right",348,y+37,15,sub,.semibold)
    }
    tabs()
}
func proof(_ y:C,_ amount:C=1,_ bubble:Bool=true) {
    if bubble {
        rect(24,y,354,140,26,soft)
        fill([33,y+103,36,y+126,34,y+133,21,y+142, 31,y+143,45,y+141,57,y+133],soft)
    }
    let x:C = bubble ? 44:24
    txt("【台電】您的電費逾期，",x-9,y+37,20)
    txt("今晚停電。請繳款",x,y+69,20)
    let prefix="https://",host="taipower-tw.top"
    let start=x+type(prefix,20,.medium,fg).size().width
    let length=type(host,20,.semibold,fg).size().width
    if amount>0 && bubble {
        state {
            g.clip(to:R(x:start-5,y:y+81,width:(length+10)*amount,height:48))
            fill([start-3,y+108,start+length*0.3,y+105,start+length*0.7,y+105,start+length+4,y+106,
                  start+length+3,y+109,start+length+3,y+113,start+length+2,y+114,
                  start+length*0.6,y+113,start+length*0.4,y+114,start-4,y+116,
                  start-3,y+112,start-3,y+110,start-3,y+108],dark ? hex(0x50272a) : hex(0xffdad3))
        }
    }
    txt(prefix,x,y+101,20,.medium)
    txt(host,start,y+101,20,.semibold,amount>=0 ? red : fg)
    txt("/pay",start+length,y+101,20,.medium)
}
func answer(_ amount:C=1,_ open:C=1,_ angle:C=0,_ look:C=0,_ down:C=0,_ phase:Int=1) {
    chrome(true,phase>0)
    palm(201,174,122,phase==0 ? .ocean:.stop,open,angle,look,down)
    if phase>0 {
        txt("這是詐騙",201,284,44,.semibold,red,.mid)
        txt("不要點，不要回，先別刪掉。",206,344,22,.medium,fg,.mid)
    } else {txt("把訊息給我看",201,284,33,.semibold,fg,.mid)}
    proof(397,phase>0 ? amount : -1)
    if phase>0 {
        txt("這不是台電的官方網址。",28,578,21,.medium)
        actions()
    }
}
func screen(_ draw:()->Void)->NSBitmapImageRep { bitmap(402,874,draw) }
