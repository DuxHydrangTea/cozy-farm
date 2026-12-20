package cozy_farm_runtime

import rl "vendor:raylib"

Neighbor_Story :: struct {title,body:cstring,title_vi,body_vi:string}

@(rodata) NPC_STORIES := [2][2]Neighbor_Story{
    {
        {"The fountain bench","I plan tomorrow's garden by the fountain after lunch.",
         "Ghế bên đài phun nước","Sau bữa trưa, mình ngồi bên đài phun nước tính việc vườn."},
        {"Kitchen windows","On my way home, I look for warm lights in the windows.",
         "Ánh đèn bếp","Trên đường về, mình thích nhìn ánh đèn qua cửa sổ."},
    },
    {
        {"Workshop trail","The farmhouse and workshop are on the Farm side of town.",
         "Đường đến xưởng","Nhà và xưởng đều ở phía nông trại, bên kia cổng."},
        {"Quiet pens","Before I head home, I pause to listen by the pens.",
         "Chuồng nhỏ yên tĩnh","Trước khi về, mình dừng lại nghe tiếng động bên chuồng."},
    },
}

neighbor_story_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-224,r.y+20,154,34}
}

neighbor_story_toggle :: proc(g:^Game) {
    if g.panel==.NPC && g.npc_selected>=0 && g.npc_selected<len(QUEST_NPCS) {
        g.guide.show_neighbor_story=!g.guide.show_neighbor_story
    }
}

neighbor_story_button :: proc(g:^Game,r:rl.Rectangle) {
    pad:=pad_hint_ready()
    if g.guide.show_neighbor_story {
        map_button(g,neighbor_story_rect(r),"LB: Requests" if pad else "H: Requests","LB: Đơn hàng" if pad else "H: Đơn hàng")
    } else {
        map_button(g,neighbor_story_rect(r),"LB: Stories" if pad else "H: Stories","LB: Chuyện phố" if pad else "H: Chuyện phố")
    }
}

neighbor_story_draw :: proc(g:^Game,r:rl.Rectangle,npc:int) {
    if g==nil || npc<0 || npc>=len(NPC_STORIES) {return}
    rows:=NPC_STORIES[npc]
    x:=i32(r.x)+35
    for story,i in rows {
        y:=r.y+123+91*f32(i)
        fill,ink,detail:=Q_PARCHMENT,Q_INK,Q_MUTED
        if g.high_contrast {fill,ink,detail=SCENERY_HC_WHITE,SCENERY_HC_INK,SCENERY_HC_INK}
        rl.DrawRectangleRounded({r.x+20,y,r.width-40,77},0.19,6,fill)
        locale_ui_text(g.vi_ui,story.title,story.title_vi,x,i32(y)+8,20,ink)
        locale_ui_text(g.vi_ui,story.body,story.body_vi,x,i32(y)+38,16,detail)
    }
    detail,ink:=Q_MUTED,Q_INK
    if g.high_contrast {detail,ink=SCENERY_HC_INK,SCENERY_HC_INK}
    locale_ui_text(g.vi_ui,"Just stories. No items or requests change.",
        "Chỉ kể chuyện. Không đổi đồ hay đơn hàng.",x,i32(r.y)+350,16,detail)
    en,vi:=neighbor_story_controls(pad_hint_ready())
    locale_ui_text(g.vi_ui,en,vi,x,i32(r.y)+401,16,ink)
}

neighbor_story_controls :: proc(pad:bool)->(cstring,string) {
    if pad {return "LB: Requests     B: Close","LB: Đơn hàng     B: Đóng"}
    return "H: Requests     Esc: Close","H: Đơn hàng     Esc: Đóng"
}

test_neighbor_stories :: proc() {
    kb,kvi:=neighbor_story_controls(false)
    pad,pvi:=neighbor_story_controls(true)
    test_require(string(kb)=="H: Requests     Esc: Close" && string(pad)=="LB: Requests     B: Close" &&
        vi_supported(kvi) && vi_supported(pvi) && vi_width(kvi,16)<400 && vi_width(pvi,16)<400,
        "story navigation uses only the current input device and supported Vietnamese labels")
    g:=new_game()
    g.area=.Town
    npc_update(&g,0)
    npc_open(&g,0)
    r:=rl.Rectangle{100,80,760,440}
    g.guide.quest_slot=1
    pin:=g.guide.pin
    quests:=g.quests
    coins,stock:=g.coins,g.inv
    quest_conversation_input(&g,r,false,false,false,{},true)
    second:=quest_button_rect(r,1)
    quest_conversation_input(&g,r,true,true,true,{second.x+4,second.y+4})
    test_require(g.guide.show_neighbor_story && g.guide.quest_slot==1 && g.quests==quests &&
        g.guide.pin==pin && g.coins==coins && g.inv==stock,"stories ignore quest keyboard and pointer activation")
    story:=neighbor_story_rect(r)
    quest_conversation_input(&g,r,false,false,true,{story.x+4,story.y+4})
    test_require(!g.guide.show_neighbor_story && g.guide.quest_slot==1 && g.quests==quests,
        "clicking Requests restores the same focused quest")
    quest_conversation_input(&g,r,false,true,false,{})
    test_require(g.quests.records[0][1].status==.Active,
        "real request acceptance still uses original focus after leaving stories")
    neighbor_story_toggle(&g)
    npc_open(&g,1)
    test_require(!g.guide.show_neighbor_story && g.npc_selected==1,
        "reopening conversation starts on Requests for the next neighbor")
    fit:=true
    for rows in NPC_STORIES {
        for story in rows {
            fit=fit && vi_supported(story.title_vi) && vi_supported(story.body_vi) &&
                vi_width(story.title_vi,20)<685 && vi_width(story.body_vi,16)<685
        }
    }
    test_require(fit && NPC_STORIES[0][0].title_vi!=NPC_STORIES[1][0].title_vi &&
        story.x+story.width<quest_close_rect(r).x,"stories are neighbor-specific and fit VI at 960x600")
}
