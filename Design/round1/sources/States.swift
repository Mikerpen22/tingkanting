import AppKit

func choice(_ s:String,_ y:C,_ on:Bool=false) {
    rect(24,y,354,62,21,on ? hex(0xe4edff) : soft)
    if on {
        oval(54,y+31,23,23,blue)
        sym("checkmark",54,y+31,13,white,.bold)
    } else {sym("circle",54,y+31,22,sub)}
    txt(s,82,y+31,20,on ? .semibold:.medium)
}
func call(_ on:Bool) {
    chrome(true,on)
    palm(201,on ? 163:148,112,on ? .stop:.ocean,on ? 1:0,on ? 0:8,on ? 0:3,on ? 0:2)
    txt(on ? "現在就掛斷":"對方說了什麼？",on ? 201:209,257,on ? 40:34,.semibold,on ? red:fg,.mid)
    if on {txt("叫你不要告訴家人，就是詐騙。",206,312,20,.medium,fg,.mid)}
    let phrases=["說我的帳戶或證件涉案","要我把錢轉到安全帳戶","叫我不要告訴家人或行員","說要幫我轉接 165 或警察","要我給驗證碼或密碼","要我操作 ATM 或網銀解除設定","說是親友，換了號碼"]
    for (i,s) in phrases.prefix(on ? 5:7).enumerated(){ choice(s,361+C(i)*72,on && i==2) }
    if on {actions(754,"打 165 問",false)}
}
func neutral() {
    chrome(true,true)
    palm(201,145,122,.quiet,0,0,1,3)
    txt("沒找到詐騙特徵",201,257,34,.semibold,fg,.mid)
    txt("不代表安全。別給錢，別給密碼。",206,311,21,.medium,fg,.mid)
    rect(24,366,354,100,26,soft)
    fill([33,429,36,452,34,459,21,468,31,469,45,467,57,459],soft)
    txt("您的新信用卡已寄出，",44,401,20)
    txt("請留意掛號信",44,432,20)
    txt("他有要你做這些嗎？",24,522,22,.semibold)
    choice("要我給驗證碼或密碼",561)
    choice("要我交出提款卡或存摺",633)
    actions(754,"打 165 問",false)
}
func rescue(){
    chrome(true)
    palm(201,170,125,.help,0,-7,1,3)
    txt("還剩 3 步",201,280,24,.semibold,green,.mid)
    txt("打給你的銀行",201,359,36,.semibold,fg,.mid)
    txt("說你被騙了，",206,429,23,.regular,fg,.mid)
    txt("請他們幫忙攔下這筆錢。",206,465,23,.regular,fg,.mid)
    button(24,536,354,"找銀行電話","phone.fill",green,white,22)
    button(24,754,136,"上一步",nil,soft,fg)
    button(172,754,206,"做好了",nil,fg,white)
}
func risk() {
    chrome()
    txt("12/20，",24,117,25,.medium,sub)
    let width=txt("299",22,187,65,.semibold)
    txt("人報案說被騙",width+34,198,27,.semibold)
    txt("一天被騙走 1.3 億元。",24,257,22)
    txt("最近有人這樣被騙",24,346,26,.semibold)
    let cases=[["簡訊通知電子支付異常？","竟是連環匯款陷阱"],["佯稱個資外洩涉案，","假官員藉口監管帳戶騙錢"],["低價機票藏陷阱，","民眾預購被套牢"]]
    for (i,story) in cases.enumerated() {
        let y:C=410+C(i)*91
        txt(story[0],24,y,20,.medium)
        txt(story[1],24,y+29,20,.medium)
        sym("chevron.right",363,y+14,15,sub,.semibold)
    }
    txt("假投資最傷，",24,715,25,.semibold)
    txt("平均一個人被騙 192 萬元",24,749,25,.semibold)
    tabs(1)
}
func message() {
    chrome(true)
    palm(201,176,143,.ocean,0,-6,1,3)
    txt("把訊息給我看",201,303,33,.semibold,fg,.mid)
    button(24,387,354,"貼上","doc.on.clipboard",blue,white,22)
    button(24,465,354,"選截圖","photo",soft,fg,22)
    rect(24,563,354,163,26,soft)
    txt("貼上或輸入訊息",46,599,20,.regular,sub)
}
func states(){
    dark=true
    save(screen(homeA),"chosen-home-dark")
    save(screen{answer()},"chosen-verdict-dark")
    dark=false
    save(screen(neutral),"chosen-neutral")
    save(screen{call(true)},"chosen-call")
    save(screen(rescue),"chosen-rescue")
    save(screen(risk),"chosen-risk")
    save(screen(message),"chosen-message")
}
