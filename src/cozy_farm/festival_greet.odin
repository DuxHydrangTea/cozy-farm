package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Festival_Greet :: struct {day:int,seen:[2]bool}

festival_greet_marks :: proc(s:^Session)->[2]bool {
    return s.festival_greet.seen if s.festival_greet.day==s.game.day else {}
}

festival_greet_person :: proc(s:^Session)->int {
    if s==nil {return -1}
    g:=&s.game;npc:=g.npc_selected
    if g.area!=.Town || g.panel!=.NPC || !g.guide.show_neighbor_story || !festival_active(g) ||
        s.practice.active || s.practice.preview || s.studio.active || s.window_pause.blocked || s.fade>0 ||
        npc<0 || npc>=len(QUEST_NPCS) {return -1}
    at:=festival_neighbor_point(npc)
    return npc if distance_sq(g.player,at)<=92*92 else -1
}

festival_greet_apply :: proc(s:^Session,key,pad,click:bool)->bool {
    if int(key)+int(pad)+int(click)!=1 {return false}
    npc:=festival_greet_person(s)
    if npc<0 {return false}
    seen:=festival_greet_marks(s)
    if seen[npc] {return false}
    seen[npc]=true
    s.festival_greet={s.game.day,seen}
    return true
}

festival_greet_rect :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-226,r.y+313,190,30}}

festival_greet_input :: proc(s:^Session,changed:bool)->bool {
    if changed || festival_greet_person(s)<0 {return false}
    r:=quest_panel_rect(false)
    left:=frame_mouse_pressed(.LEFT)
    p:=rl.GetMousePosition()
    // Leaving Stories or closing the panel always takes priority.
    if rl.IsKeyPressed(.H) || pad_press(.LEFT_TRIGGER_1) ||
        (left && (rl.CheckCollisionPointRec(p,quest_close_rect(r)) ||
            rl.CheckCollisionPointRec(p,neighbor_story_rect(r)))) {return false}
    key:=rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER)
    pad:=pad_press(.RIGHT_FACE_DOWN) && !pad_hold(.LEFT_TRIGGER_1) && !pad_hold(.RIGHT_TRIGGER_1) &&
        !pad_hold(.LEFT_TRIGGER_2) && !pad_hold(.RIGHT_TRIGGER_2)
    if left && (key || pad) {return false}
    return festival_greet_apply(s,key,pad,left && rl.CheckCollisionPointRec(p,festival_greet_rect(r)))
}

festival_greet_draw :: proc(s:^Session,r:rl.Rectangle) {
    npc:=festival_greet_person(s)
    if npc<0 {return}
    g:=&s.game
    marks:=festival_greet_marks(s)
    count:=int(marks[0])+int(marks[1])
    line:=fmt.ctprintf("Fair greetings %d/2",count)
    vi:=fmt.tprintf("Lời chào ngày hội %d/2",count)
    ink:=SCENERY_HC_INK if g.high_contrast else Q_INK
    locale_ui_text(g.vi_ui,line,vi,i32(r.x)+35,i32(r.y)+317,16,ink)
    en:cstring="Enter: Say hello"
    button_vi:="Enter: Gửi lời chào"
    if pad_hint_ready() {en,button_vi="A: Say hello","A: Gửi lời chào"}
    if marks[npc] {en,button_vi="Already greeted","Đã gửi lời chào"}
    map_button(g,festival_greet_rect(r),en,button_vi,!marks[npc])
}

test_festival_greet :: proc() {
    for first in 0..<2 {
        s:=Session{game=new_game()};g:=&s.game
        g.area=.Town;g.day=7;g.clock=FESTIVAL_OPEN;g.guide.pin=.Seeds;npc_update(g,0)
        g.player=festival_neighbor_point(first)
        npc_open(g,first)
        r:=rl.Rectangle{100,80,760,440}
        test_require(!festival_greet_apply(&s,true,false,false),
            "the fair hello cannot steal Confirm from the neighbor's requests")
        neighbor_story_toggle(g)
        snapshot:=g^
        test_require(festival_greet_marks(&s)==[2]bool{} &&
            !festival_greet_apply(&s,true,true,false) && !festival_greet_apply(&s,false,false,false),
            "reading stories and duplicate confirmation inputs never greet by themselves")
        s.practice.active=true
        test_require(!festival_greet_apply(&s,true,false,false),"a practice encounter never counts towards festival greetings")
        s.practice.active=false;g.player=TOWN_START
        test_require(!festival_greet_apply(&s,true,false,false),"the festival hello requires an actual nearby neighbor in Town")
        g.player=snapshot.player
        test_require(festival_greet_apply(&s,true,false,false) && festival_greet_marks(&s)[first] &&
            !festival_greet_apply(&s,false,true,false) && g^==snapshot,
            "one explicit hello is session-only, without accepting a request or paying anything")
        second:=1-first;g.player=festival_neighbor_point(second);npc_open(g,second);neighbor_story_toggle(g)
        test_require(festival_greet_apply(&s,false,false,true) &&
            festival_greet_marks(&s)=={true,true},"both neighbors can be greeted in either order, once each")
        g.clock=FESTIVAL_CLOSE
        test_require(festival_greet_person(&s)<0 && !festival_greet_apply(&s,true,false,false),
            "festival greeting button is no longer offered at closing")
        g.day=8;g.clock=FESTIVAL_OPEN
        test_require(!festival_greet_apply(&s,true,false,false) && festival_greet_marks(&s)=={},
            "ordinary days have no festival attendance and no carryover")
        g.day=14;npc_open(g,second);neighbor_story_toggle(g)
        test_require(festival_greet_marks(&s)=={} && festival_greet_apply(&s,false,true,false) &&
            festival_greet_marks(&s)[second] && !festival_greet_marks(&s)[first],
            "the next festival starts a fresh checklist in the same session")
        g.day=14;npc_update(g,0);g.player=festival_neighbor_point(second)
        neighbor_story_toggle(g)
        g.guide.quest_slot=0
        quest_conversation_input(g,r,false,true,false,{})
        test_require(g.quests.records[second][0].status==.Active && g.guide.pin==.Seeds,
            "leaving Stories keeps ordinary request acceptance and the separate route pin")
        g.inv[g.quests.records[second][0].item]=g.quests.records[second][0].qty
        quest_conversation_input(g,r,false,true,false,{})
        test_require(g.quests.records[second][0].status==.Complete &&
            festival_greet_marks(&s)[second],"request turn-in remains independent of greeting ritual")
        chip:=festival_greet_rect(r)
        test_require(chip.y>r.y+291 && chip.y+chip.height<r.y+350 &&
            vi_supported("Enter: Gửi lời chào") && vi_width("Enter: Gửi lời chào",14)<i32(chip.width),
            "the bilingual greeting affordance has its own space between the story rows and footer")
    }
}
