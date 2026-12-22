import AppKit
func swash(_ x:C,_ y:C,_ w:C,_ color:Color){
    fill([x,y,x+w*0.2,y-9,x+w*0.77,y-12,x+w,y-6,
          x+w+4,y-4,x+w-1,y+5,x+w-3,y+7,
          x+w*0.69,y+2,x+w*0.23,y+5,x+1,y+10,
          x+4,y+4,x-2,y+5,x,y],color)
}
func homeB() {
    chrome()
    swash(96,193,151,hex(0xbcd6ff))
    txt("你遇到什麼事？",28,179,36,.semibold)
    for i in 0...3 {
        let y:C=303+104*C(i)
        sym(glyph[i],53,y,28,fg,.regular)
        txt(options[i],97,y,29,.medium)
        sym("arrow.right",350,y,21,blue,.medium)
    }
    tabs()
}
func answerB() {
    chrome(true,true)
    swash(23,216,210,hex(0xffdad3))
    txt("這是詐騙",24,191,50,.semibold,red)
    txt("不要點，不要回，先別刪掉。",24,261,23,.medium)
    proof(316,1,false)
    stroke([261,401,219,395,13,391,14,419, 15,451,284,451,281,420, 281,403,246,398,193,400],red,2.4)
    txt("這不是台電的官方網址。",24,496,22,.medium)
    button(24,588,354,"打給台電","phone.fill",green,white)
    button(24,664,354,"問家人","person.2.fill",soft,fg)
    txt("我已經付錢，或給了資料",24,788,19,.medium,blue)
    sym("chevron.right",362,788,16,blue)
}
// Side view, long white-tipped rectrices, black hood. The lifted wing shields the next line.
func magpie(_ x:C,_ y:C,_ scale:C,_ shelter:Bool) {
    at(x,y,scale) {
        let lapis=hex(0x204dde), sky=hex(0x557fff), midnight=hex(0x152253)
        fill([115,102,160,122,238,106,309,37,258,111,186,151,118,132],midnight)
        fill([115,101,191,121,276,68,324,16,258,116,196,140,119,126],lapis)
        fill([264,64,286,49,302,33,321,19,297,52,284,63,273,73],ink)
        stroke([99,137,99,137,103,154,108,159,106,158,94,159,91,160],ink,4)
        stroke([122,131,122,131,129,153,133,159,133,159,118,159,115,160],ink,4)
        fill([58,66,53,130,80,162,132,146,156,139,170,122,194,106,145,99,108,65,94,52],lapis)
        fill([22,65,34,60,48,55,63,56,58,61,55,68,54,74],ink)
        fill([53,85,36,61,44,24,76,23,106,21,111,46,121,64,105,69,87,97,65,108,57,101,55,96,53,85],ink)
        oval(65,54,19,22,white);oval(62,55,10,14,ink)
        if shelter {
            fill([111,107,78,70,146,2,235,6,226,19,216,29,200,35,
                213,32,226,29,231,31,218,48,204,57,187,60,
                200,60,210,57,218,58,203,76,179,86,158,88,
                179,90,182,88,193,88,163,118,124,122,111,107],sky)
            fill([113,107,92,87,129,39,199,27,163,43,134,71,128,91,150,67,171,58,194,52,166,74,165,91,140,105,129,111,120,112,113,107],lapis)
        } else {
            fill([102,78,132,64,168,117,224,99,209,116,178,132,148,131,108,132,78,97,102,78],sky)
            fill([114,96,151,118,180,117,211,108,187,127,146,132,114,96],midnight)
            fill([105,102,131,118,150,126,181,124,154,133,128,129,105,102],white)
        }
    }
}
func homeC() {
    chrome()
    magpie(49,96,0.93,false)
    txt("你遇到什麼事？",24,316,34,.semibold)
    for i in 0...3 {
        let x:C=24+183*C(i%2),y:C=379+167*C(i/2)
        rect(x,y,171,155,28,soft)
        sym(glyph[i]+".fill",x+85.5,y+55,35,blue)
        txt(options[i],x+85.5,y+110,22,.medium,fg,.mid)
    }
    tabs()
}
func answerC() {
    chrome(true,true)
    magpie(205,136,0.55,true)
    txt("這是詐騙",24,216,43,.semibold,red)
    txt("不要點，不要回，先別刪掉。",24,279,22,.medium)
    txt("這不是台電的官方網址。",24,379,21,.medium)
    proof(414)
    actions(632)
}
func board(_ screens:[NSBitmapImageRep],_ names:[String],_ file:String) {
    let w = 450*names.count+8,h=948*(screens.count/names.count)+4
    save(bitmap(w,h) {
        rect(0,0,C(w),C(h),0,hex(0xe3e4e7))
        for (i,b) in screens.enumerated() {
            let j=i%names.count
            let x:C=28+450*C(j),y:C=54+948*C(i/names.count)
            txt(names[j],x+201,y-27,17,.medium,ink,.mid)
            place(b,R(x:x,y:y,width:402,height:874),48)
        }
    },file)
}
func directions(){
    let home = screen(homeA), answerA = screen{answer()}
    save(home,"chosen-home");save(answerA,"chosen-verdict")
    let all = [home,screen(homeB),screen(homeC),answerA,screen(answerB),screen(answerC)]
    board(all,["舉手的對話泡泡","校對筆","臺灣藍鵲"],"directions")
    if CommandLine.arguments.contains("--inspect") {
        for i in [1,2,4,5] {save(all[i],"sources/check-\(i)")}
    }
}
