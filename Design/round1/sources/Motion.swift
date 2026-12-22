import AppKit
func iconStudy(){
    let master=bitmap(512,512){
        grad(hex(0x5286ff),hex(0x1436ce),60,0,435,512)
        palm(253,264,402,.ivory,1,-11)
    }
    save(master,"chosen-icon")
    save(bitmap(780,576){
        rect(0,0,780,576,0,paper)
        place(master,R(x:32,y:32,width:512,height:512))
        for (i,n) in [60,40,29].enumerated(){
            let y:C=103+105*C(i),d=C(n)
            place(master,R(x:618-d/2,y:y-d/2,width:d,height:d),d*0.224)
            txt("\(n) pt",683,y,15,.medium,sub)
        }
        palm(618,442,24,.ocean,1,-11)
        palm(652,442,24,.stop)
        palm(686,442,24,.quiet,0)
        txt("24 pt",652,484,15,.medium,sub,.mid)
    },"chosen-sizes")
}
func pose(_ t:C)->(C,C,C,C){
    let p=max(0,min(1,t/320))
    let q = 1-(1+7*p)*exp(-7*p)
    let o = min(1,q/(1-8*exp(-7)))
    let gaze = max(0,min(1,(t+130)/130))
    return (o,-6*(1-o),(-4+8*gaze)*(1-o),4*(1-o))
}
func motion(){
    let times:[C]=[-130,0,40,80,140,220,320]
    save(bitmap(1344,268){
        rect(0,0,1344,268,0,paper)
        for (i,t) in times.enumerated() {
            let x:C=96+C(i)*192
            let (o,a,gaze,v)=pose(t)
            palm(x,120,149,t<0 ? .ocean:.stop,o,a,gaze,v)
            txt("\(Int(t)) ms",x,228,15,.medium,sub,.mid)
        }
    },"chosen-gesture")
    let frames:[C]=[-65,0,80,160,320]
    save(bitmap(2106,576){
        rect(0,0,2106,576,0,hex(0xe3e4e7))
        for (i,t) in frames.enumerated() {
            let x:C = 16+C(i)*418
            let (o,a,gaze,v)=pose(t)
            let p = max(0,min(1,(t-60)/160))
            let b=screen{answer(p*p*(3-2*p),o,a,gaze,v,t<0 ? 0:1)}
            let crop=b.cgImage!.cropping(to:R(x:0,y:210,width:804,height:1016))!
            state {
                g.translateBy(x:x,y:524);g.scaleBy(x:1,y:-1)
                g.draw(crop,in:R(x:0,y:0,width:402,height:508))
            }
            txt("\(Int(t)) ms",x+201,550,15,.medium,ink,.mid)
        }
    },"chosen-arrival")
}
