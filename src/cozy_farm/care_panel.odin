package cozy_farm_runtime

import "core:fmt"
import "core:math"
import "core:strings"
import rl "vendor:raylib"

Care_Icon :: enum {Empty, Locked, Hungry, Working, Ready}

care_rect :: proc()->rl.Rectangle {
    return {f32(rl.GetScreenWidth()-828)*0.5,f32(rl.GetScreenHeight()-492)*0.5,828,492}
}
care_row :: proc(r:rl.Rectangle,i:int)->rl.Rectangle {
    return {r.x+26,r.y+94+40*f32(i),776,34}
}
care_select :: proc(s:^Session,delta:int) {
    s.care_index=(clamp(s.care_index,0,4)+delta+5)%5
}
care_update :: proc(s:^Session) {
    if ui_up() || ui_left() {care_select(s,-1)}
    if ui_down() || ui_right() {care_select(s,1)}
    if frame_mouse_pressed(.LEFT) {
        point:=rl.GetMousePosition();r:=care_rect()
        for i in 0..<5 {if rl.CheckCollisionPointRec(point,care_row(r,i)) {s.care_index=i;break}}
    }
}
care_status :: proc(summary:Care_Summary)->Care_Icon {
    if summary.capacity==0 {return .Locked}
    if summary.ready>0 {return .Ready}
    if summary.hungry>0 {return .Hungry}
    if summary.working>0 {return .Working}
    return .Empty
}
care_date_line :: proc(g:^Game,summary:Care_Summary)->cstring {
    if summary.capacity==0 {return fmt.ctprintf("Unlocks at farm level %d.",summary.unlock_level)}
    if summary.ready>0 {return fmt.ctprintf("%d %s ready. Collect at the enclosure.",summary.ready,item_name(beast_product(summary.kind)))}
    if summary.next_ready_work>=0 {
        if !summary.can_work_today && g.day==LAST_PLAYABLE_DAY {return "Not enough daylight left for the next product."}
        time:=max(1,int(math.ceil(summary.next_ready_work)))
        return fmt.ctprintf("Next: about %d daylight seconds%s.",time,"" if summary.can_work_today else " (continues after dawn)")
    }
    if summary.hungry>0 {return "Animals need feed before their next product."}
    return "No penned animals yet."
}
CARE_VI_TITLE :: "CHĂM SÓC VẬT NUÔI"
CARE_VI_SUBTITLE :: "Chỉ xem. Dùng E tại khu nuôi."
CARE_VI_SCOPE :: "Chỉ xem. Đến chuồng hoặc trại ong và dùng E để cho ăn hoặc thu sản phẩm."
CARE_VI_NAV :: "Lên/xuống hoặc nhấp: chọn loài | Y, Esc: đóng"
CARE_PAD_VI_NAV :: "D-pad: chọn loài | B: đóng"
CARE_PAD_VI_SCOPE :: "Chỉ xem. Đến chuồng hoặc trại ong và dùng A để cho ăn hoặc thu sản phẩm."
@(rodata) CARE_VI_COLS := [4]string{"Đang nuôi","Có sản phẩm","Đang đói","Chờ sản phẩm"}

care_date_line_vi :: proc(summary:Care_Summary,final_day:=false)->string {
    if summary.capacity==0 {return fmt.tprintf("Mở ở cấp nông trại %d.",summary.unlock_level)}
    if summary.ready>0 {
        return fmt.tprintf("Có %d sản phẩm (%s). Đến khu nuôi để lấy.",summary.ready,chest_vi_item(beast_product(summary.kind)))
    }
    if summary.next_ready_work>=0 {
        if !summary.can_work_today && final_day {return "Không còn đủ thời gian ban ngày để có sản phẩm."}
        time:=max(1,int(math.ceil(summary.next_ready_work)))
        return fmt.tprintf("Còn khoảng %d giây ban ngày%s.",time,"" if summary.can_work_today else " (tiếp tục sáng mai)")
    }
    if summary.hungry>0 {return "Cần cho ăn trước khi có sản phẩm tiếp theo."}
    return "Khu nuôi chưa có vật nuôi."
}

care_draw :: proc(s:^Session) {
    if s.rehome.open {care_rehome_draw(s);return}
    g:=&s.game;r:=care_rect();x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,170})
    rl.DrawRectangleRounded(r,0.050,12,BAG_CREAM)
    if g.vi_ui {
        vi_draw(CARE_VI_TITLE,x+29,y+12,22,BAG_INK)
        vi_draw("Chỉ xem. Dùng A tại khu nuôi." if pad_hint_ready() else CARE_VI_SUBTITLE,x+29,y+49,13,BAG_DEEP)
        cols:=[4]i32{283,404,530,650}
        for label,i in CARE_VI_COLS {vi_draw(label,x+cols[i],y+68,13,BAG_INK)}
    } else {
        rl.DrawText("ANIMAL CARE",x+29,y+18,27,BAG_INK)
        rl.DrawText("Read-only overview of the five enclosures",x+29,y+54,17,BAG_DEEP)
        rl.DrawText("Housed",x+283,y+73,15,BAG_INK)
        rl.DrawText("Ready",x+404,y+73,15,BAG_INK)
        rl.DrawText("Hungry",x+530,y+73,15,BAG_INK)
        rl.DrawText("Working",x+650,y+73,15,BAG_INK)
    }
    idx:=clamp(s.care_index,0,4)
    for i in 0..<5 {
        b:=Beast(i+1);st:=care_summary(g,b);r0:=care_row(r,i);py:=i32(r0.y)+8
        active:=i==idx
        ink:=BAG_CREAM if active else BAG_INK
        rl.DrawRectangleRounded(r0,0.24,8,BAG_DEEP if active else BAG_SOFT)
        care_status_icon(r0.x+23,r0.y+17,24,care_status(st),active || g.high_contrast)
        locale_ui_text(g.vi_ui,beast_name(b),care_beast_vi(b),x+70,py-1,17,ink)
        if st.capacity==0 {
            if g.vi_ui {vi_draw(fmt.tprintf("Cấp nông trại %d",st.unlock_level),x+283,py-4,15,ink)}
            else {rl.DrawText(fmt.ctprintf("Farm level %d",st.unlock_level),x+283,py,17,ink)}
            continue
        }
        rl.DrawText(fmt.ctprintf("%d / %d",st.housed,st.capacity),x+283,py,17,ink)
        _=farm_care_nest_draw({f32(x+385),r0.y+17},st,g.high_contrast)
        rl.DrawText(fmt.ctprintf("%d",st.ready),x+404,py,17,ink)
        rl.DrawText(fmt.ctprintf("%d",st.hungry),x+530,py,17,ink)
        rl.DrawText(fmt.ctprintf("%d",st.working),x+650,py,17,ink)
    }
    beast:=Beast(idx+1);status:=care_summary(g,beast)
    rl.DrawRectangleRounded({r.x+26,r.y+297,776,143},0.13,8,BAG_SOFT)
    locale_ui_text(g.vi_ui,care_location_line(beast),care_location_line_vi(beast),x+44,y+306,17,BAG_INK)
    locale_ui_text(g.vi_ui,care_date_line(g,status),care_date_line_vi(status,g.day==LAST_PLAYABLE_DAY),x+44,y+330,15,BAG_DEEP)
    feed_en,feed_vi:=care_feed_line(g,beast),care_feed_line_vi(g,beast)
    if farm_care_hay_draw({f32(x+44),f32(y+349)},status,g.high_contrast) {
        field_draft_text(g.vi_ui,string(feed_en),feed_vi,f32(x+44+CARE_HAY_LABEL_GAP),f32(y+350),
            f32(CARE_HAY_LABEL_RAIL-CARE_HAY_LABEL_GAP),15,BAG_DEEP)
    } else {locale_ui_text(g.vi_ui,feed_en,feed_vi,x+44,y+350,15,BAG_DEEP)}
    favorite:=care_favorite_feed_copy(care_favorite_feed(g,beast),g.vi_ui)
    if favorite!="" {field_draft_text(g.vi_ui,favorite,favorite,f32(x+44),f32(y+369),735,14,BAG_INK)}
    batch:=care_batch_disposition(g,beast,selected_item(g))
    feed:=care_batch_disposition_copy(batch,g.vi_ui)
    if len(feed)>0 {field_draft_text(g.vi_ui,feed,feed,f32(x+44),f32(y+387),735,14,BAG_DEEP)}
    warning:=delivery_change_copy(batch.delivery,g.vi_ui)
    if warning!="" {field_draft_text(g.vi_ui,warning,warning,f32(x+44),f32(y+404),735,13,BAG_INK)}
    locale_ui_text(g.vi_ui,care_collection_line(g,beast),care_collection_line_vi(g,beast),x+44,y+421,15,BAG_DEEP)
    if g.vi_ui {
        pad:=pad_hint_ready()
        vi_draw(CARE_PAD_VI_SCOPE if pad else CARE_VI_SCOPE,x+29,y+441,12,BAG_INK)
        vi_draw(CARE_PAD_VI_NAV if pad else CARE_VI_NAV,x+29,y+465,12,BAG_DEEP)
    } else {
        pad:=pad_hint_ready()
        rl.DrawText("Read only. Use A at a pen or apiary to feed or collect." if pad else care_guide_footer(),
            x+29,y+451,16,BAG_INK)
        rl.DrawText("D-pad: species | B: close" if pad else "Up/down or click: species | Y/Esc: close",
            x+29,y+474,15,BAG_DEEP)
    }
    care_rehome_entry_draw(s,r)
    panel_pin_draw(s,r)
}
test_care_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.level=2;g.clock=450
    g.animals[0]={.Chicken,0,1};g.animals[1]={.Chicken,0,0};g.animals[2]={.Duck,45,0.3}
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.Y)
    test_require(s.game.panel==.Animal_Care && s.care_index==0,"Y opens read-only animal care")
    h:=care_summary(&s.game,.Chicken)
    test_require(h.ready==1 && h.hungry==1,"two chicken statuses are kept independent")
    qa_press_key(&s,.DOWN)
    st:=care_summary(&s.game,.Duck)
    test_require(s.care_index==1 && st.working==1 && !st.can_work_today,"second species shows paid work continuing after dawn")
    qa_press_key(&s,.UP)
    test_require(s.care_index==0 && s.game.animals==g.animals && s.game.inv==g.inv,"selection makes no feeding or collection")
    test_require(s.game.clock==g.clock && s.game.coins==g.coins,"viewing leaves time and coins fixed")
    qa_press_key(&s,.ESCAPE)
    test_require(s.game.panel==.None && profile_entry_status(SAVE_FILE,false)==.Missing,"close returns to world with no file")
    test_rehome_native()
    fmt.println("QA_TEST_PASS")
}
capture_care :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    if o.qa_livestock_assets {
        fmt.printf("QA_CARE_HAY=%v\n",farm_care_hay_assets_open())
        fmt.printf("QA_CARE_NEST=%v\n",farm_care_nest_assets_open())
    }
    defer farm_care_nest_assets_close()
    defer farm_care_hay_assets_close()
    g:=new_game();g.level=3;g.clock=449;g.day=12
    g.animals[0]={.Chicken,0,1};g.animals[1]={.Chicken,0,0};g.animals[2]={.Duck,57,0.25};g.animals[3]={.Cow,0,0.6}
    g.inv[.Wheat]=5;g.inv[.Melon]=4;g.inv[.Berry]=2
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3.4}
    s.game.panel=.Animal_Care
    qa_render_panel(&s,"qa-care-ready.png")
    if o.qa_livestock_assets {
        eggs:=s
        eggs.game.inv[.Egg]=INV_LIMIT
        qa_render_panel(&eggs,"qa-care-nest-blocked.png")
        eggs.game.level=4;eggs.care_index=2
        eggs.game.animals={}
        eggs.game.animals[0]={kind=.Cow,progress=1}
        eggs.game.animals[1]={kind=.Sheep,progress=1}
        eggs.game.animals[2]={kind=.Chicken,feed=20,progress=0.25}
        qa_render_panel(&eggs,"qa-care-nest-ineligible.png")
        eggs.game.level=0
        eggs.game.animals[3]={kind=.Duck,progress=1}
        qa_render_panel(&eggs,"qa-care-nest-locked.png")
    }
    s.care_index=1
    qa_render_panel(&s,"qa-care-dawn.png")
    s.care_index=4
    qa_render_panel(&s,"qa-care-locked.png")
    s.game.vi_ui=true; s.care_index=1
    qa_render_panel(&s,"qa-care-vi.png")
    s.care_index=2; s.game.inv[.Wheat]=0
    qa_render_panel(&s,"qa-care-vi-feed.png")
    s.game.animals[0]={kind=.Duck,progress=1};s.game.animals[1]={kind=.Duck,progress=1}
    s.game.animals[2]={kind=.Duck,progress=1};s.game.inv[.Duck_Egg]=INV_LIMIT-2
    s.care_index=1
    qa_render_panel(&s,"qa-care-vi-partial.png")
    capture_rehome_panels(&s)
    if o.qa_livestock_assets {
        s.rehome={}
        s.game.panel=.Animal_Care
        s.game.high_contrast=true
        qa_render_panel(&s,"qa-care-contrast.png")
    }
}


care_vi_text_fits :: proc(text:string,size,available:i32)->bool {
    if vi_width(text,size)>available do return false
    for r in text {
        if !vi_decode(r).supported do return false
    }
    return true
}

test_locale_care :: proc() {
    test_require(care_vi_text_fits(CARE_VI_TITLE,22,770) && vi_line_height(22)<=37 &&
        care_vi_text_fits(CARE_VI_SUBTITLE,13,250),
        "localized care title and subtitle use supported glyphs inside existing header")
    columns_fit := vi_line_height(13)<=26
    limits:=[4]i32{111,116,110,142}
    for heading,i in CARE_VI_COLS {
        if !care_vi_text_fits(heading,13,limits[i]) do columns_fit=false
    }
    test_require(columns_fit && care_vi_text_fits("Cấp nông trại 4",15,500) && vi_line_height(15)<=30,
        "localized care column headings and locked row fit the fixed table")
    pending := Care_Summary{kind=.Sheep,capacity=4,working=1,next_ready_work=107.2}
    after_dawn := care_date_line_vi(pending)
    pending.can_work_today=true
    today := care_date_line_vi(pending)
    test_require(strings.contains(after_dawn,"108 giây ban ngày") && strings.contains(after_dawn,"tiếp tục sáng mai") &&
        strings.contains(today,"108 giây ban ngày") && !strings.contains(today,"sáng mai") &&
        care_vi_text_fits(after_dawn,15,740) && vi_line_height(15)<=30,
        "localized care timing preserves paid daylight seconds and next-dawn meaning")
    states:=[4]Care_Summary{{kind=.Bee,unlock_level=4},{kind=.Chicken,capacity=2,ready=1},
        {kind=.Cow,capacity=3,hungry=1,next_ready_work=-1},{kind=.Duck,capacity=3,next_ready_work=-1}}
    status_fit := true
    for state in states {
        if !care_vi_text_fits(care_date_line_vi(state),15,740) do status_fit=false
    }
    test_require(status_fit && strings.contains(care_date_line_vi(states[0]),"cấp nông trại 4") &&
        strings.contains(care_date_line_vi(states[1]),"1 sản phẩm") &&
        strings.contains(care_date_line_vi(states[2]),"Cần cho ăn") &&
        strings.contains(care_date_line_vi(states[3]),"chưa có vật nuôi"),
        "localized care differentiates locked, ready, hungry and empty states")
    test_require(care_vi_text_fits(CARE_VI_SCOPE,12,770) && care_vi_text_fits(CARE_VI_NAV,12,770) &&
        vi_line_height(12)<=24 && strings.contains(CARE_VI_SCOPE,"dùng E") &&
        strings.contains(CARE_VI_NAV,"Y, Esc") && strings.contains(CARE_PAD_VI_NAV,"B: đóng") &&
        !strings.contains(CARE_PAD_VI_NAV,"Y") && care_vi_text_fits(CARE_PAD_VI_SCOPE,12,770) &&
        care_vi_text_fits(CARE_PAD_VI_NAV,12,770),
        "localized care footer fits and preserves actual interaction and close keys")
    g:=new_game(); g.level=4
    for item in Item {if item!=.None {g.inv[item]=INV_LIMIT}}
    all_fit:=true
    for i in 1..=5 {
        b:=Beast(i)
        g.animals[0]={kind=b,progress=1}
        if !care_vi_text_fits(care_beast_vi(b),17,200) || !care_vi_text_fits(care_location_line_vi(b),17,740) ||
            !care_vi_text_fits(care_feed_line_vi(&g,b),15,740) || !care_vi_text_fits(care_collection_line_vi(&g,b),15,740) {
            all_fit=false
        }
    }
    test_require(all_fit,"all Vietnamese species, locations, feed and collection labels fit at full stock")
}

