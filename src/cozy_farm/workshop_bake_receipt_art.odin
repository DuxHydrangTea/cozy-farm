package cozy_farm_runtime

import rl "vendor:raylib"

WORKSHOP_BAKE_SHEET :: "assets/Buildings/House_Decor/Furnace_Anim.png"
WORKSHOP_BAKE_FRAME :: rl.Rectangle{32,0,16,32}
WORKSHOP_BAKE_SCALE :: f32(0.8)
WORKSHOP_BAKE_LABEL_GAP :: i32(18)
@(private) workshop_bake_atlas:Character_Atlas

workshop_bake_assets_open :: proc()->bool {
    return character_atlas_open(&workshop_bake_atlas,WORKSHOP_BAKE_SHEET,80,32)
}
workshop_bake_assets_close :: proc() {
    character_atlas_close(&workshop_bake_atlas)
}

workshop_bake_receipt_visible :: proc(g:^Game,view:^Trade_View)->bool {
    if g==nil || view==nil || g.high_contrast || g.panel!=.Processor || view.panel!=g.panel ||
        view.paired.active || view.refusal!="" {return false}
    return view.receipt.kind==.Craft && view.receipt.count>0 &&
        (view.receipt.item==.Bread || view.receipt.item==.Berry_Tart)
}

workshop_bake_receipt_draw :: proc(g:^Game,view:^Trade_View,p:rl.Vector2)->bool {
    if !workshop_bake_receipt_visible(g,view) {return false}
    return character_atlas_draw(&workshop_bake_atlas,WORKSHOP_BAKE_FRAME,p,WORKSHOP_BAKE_SCALE,false,{0,18})
}

test_workshop_bake_receipt :: proc() {
    g:=new_game();g.panel=.Processor;g.level=4
    g.inv[.Wheat]=4;g.inv[.Egg]=2
    v:=Trade_View{panel=.Processor,focus=-1}
    m:=trade_menu(&g,2)
    trade_dispatch(&g,&v,&m,6,2,true,false,false,0)
    test_require(v.receipt.kind==.Craft && v.receipt.item==.Bread && v.receipt.count==2 &&
        workshop_bake_receipt_visible(&g,&v) && !workshop_bake_receipt_draw(&g,&v,{}) &&
        WORKSHOP_BAKE_FRAME=={32,0,16,32} &&
        g.inv[.Wheat]==0 && g.inv[.Egg]==0 && g.inv[.Bread]==2,
        "Farm R5 bake badge supplements a successful bread-batch receipt without changing its costs or quantity")
    v.receipt.item=.Berry_Tart
    test_require(workshop_bake_receipt_visible(&g,&v),"Farm R5 berry tart uses the same authored oven identity")
    v.refusal="no ingredients"
    test_require(!workshop_bake_receipt_visible(&g,&v),"Farm R5 refusal cannot paint an older successful bake")
    v.refusal="";v.paired.active=true
    test_require(!workshop_bake_receipt_visible(&g,&v),"Farm R5 paired worksheet never paints the furnace receipt badge")
    v.paired.active=false;v.receipt.item=.Cheese
    test_require(!workshop_bake_receipt_visible(&g,&v),"Farm R5 cheese and other non-bakes keep their standard receipts")
    v.receipt.item=.Bread;v.receipt.kind=.Sell
    test_require(!workshop_bake_receipt_visible(&g,&v),"Farm R5 selling a loaf is not a fresh bake")
    v.receipt.kind=.Craft;g.panel=.Pantry
    test_require(!workshop_bake_receipt_visible(&g,&v),"Farm R5 stale Workshop receipts do not decorate a different panel")
    g.panel=.Processor;g.high_contrast=true
    test_require(!workshop_bake_receipt_visible(&g,&v),"Farm R5 keeps the existing full-width high-contrast receipt copy")
}
