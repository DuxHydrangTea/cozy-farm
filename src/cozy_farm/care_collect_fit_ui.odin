package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

// Only the exact quote and geometry the player last saw may authorize a
// pickup. Keep this sibling witness separate from permanent rehome consent.
Care_Collect_Fit_Painted :: struct {
    quote:Care_Collect_Fit_Quote,
    view:Capture_Viewport,
    rect:rl.Rectangle,
}

CARE_COLLECT_FIT_KEY :: rl.KeyboardKey.G
CARE_COLLECT_FIT_PAD :: rl.GamepadButton.RIGHT_THUMB

care_collect_fit_chip :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+r.width-252,r.y+414,210,25}}

care_collect_fit_exact_caption :: proc(q:Care_Collect_Fit_Quote,vi:bool)->string {
    if vi {
        return fmt.tprintf("Vừa %d/%d: +%d %s, +%d phân bón.",q.fit,q.ready,q.fit,chest_vi_item(q.product),q.fit)
    }
    return fmt.tprintf("%d/%d fit: +%d %s, +%d fertilizer.",q.fit,q.ready,q.fit,item_name(q.product),q.fit)
}

care_collect_fit_selected :: proc(s:^Session)->Beast {
    return Beast(clamp(s.care_index,0,int(Beast.Bee)-1)+1)
}

care_collect_fit_context :: proc(s:^Session)->bool {
    return s.game.panel==.Animal_Care && !s.rehome.open && !s.window_pause.blocked &&
        !s.studio.active && s.fade<=0 && !s.practice.active && !rl.IsWindowMinimized()
}

care_collect_fit_input_current :: proc()->(key,pad,click:bool) {
    return rl.IsKeyPressed(CARE_COLLECT_FIT_KEY),pad_press(CARE_COLLECT_FIT_PAD),frame_mouse_pressed(.LEFT)
}

care_collect_fit_conflicts_with_rehome :: proc(s:^Session)->bool {
    key,pad,_:=care_collect_fit_input_current()
    return (key || pad) && (s.rehome.collect_painted.quote.status==.Ready ||
        care_collect_fit_quote(&s.game,care_collect_fit_selected(s)).status==.Ready)
}

care_collect_fit_frame_conflict :: proc()->bool {
    return ui_up() || ui_down() || ui_left() || ui_right() || ui_back() || ui_accept() || ui_accept_held() ||
        rl.IsKeyPressed(.Y) || rl.IsKeyPressed(.H) || rl.IsKeyPressed(.P) || pad_press(READ_PANEL_PAD_MOD) ||
        rl.IsKeyPressed(.F2) || rl.IsKeyPressed(.F4) || rl.IsKeyPressed(.F11) || persistence_frame()!=.None
}

care_collect_fit_entry :: proc(s:^Session)->bool {
    shown:=s.rehome.collect_painted
    if !care_collect_fit_context(s) {
        s.rehome.collect_painted={}
        return false
    }
    key,pad,click:=care_collect_fit_input_current()
    hit:=shown.quote.status==.Ready && click && rl.CheckCollisionPointRec(rl.GetMousePosition(),shown.rect)
    if frame_pointer_guard {
        s.rehome.collect_painted={}
        // Consume an old keyboard/pad edge too; only the new frame can offer it.
        return (key || pad) && (shown.quote.status==.Ready ||
            care_collect_fit_quote(&s.game,care_collect_fit_selected(s)).status==.Ready)
    }
    if !key && !pad && !hit {return false}
    current:=care_collect_fit_quote(&s.game,care_collect_fit_selected(s))
    if shown.quote.status!=.Ready && current.status!=.Ready {return false}
    s.rehome.collect_painted={}
    if int(key)+int(pad)+int(hit)!=1 || (click && !hit) || care_collect_fit_frame_conflict() {return true}
    if shown.quote.status!=.Ready || shown.view!=capture_current_viewport() ||
        shown.rect!=care_collect_fit_chip(care_rect()) || shown.quote!=current {
        tell(&s.game,"Lượng có thể thu đã đổi. Xem lại; chưa thu gì." if s.game.vi_ui else
            "Pickup changed. Review the new amount; nothing collected.")
        return true
    }
    _=care_collect_fit_apply(s,shown.quote)
    return true
}

care_collect_fit_entry_draw :: proc(s:^Session,r:rl.Rectangle) {
    s.rehome.collect_painted={}
    if !care_collect_fit_context(s) {return}
    q:=care_collect_fit_quote(&s.game,care_collect_fit_selected(s))
    if q.status!=.Ready {return}
    b:=care_collect_fit_chip(r)
    palette:=save_ui_palette(s.game.high_contrast)
    art_round(b.x,b.y,b.width,b.height,0.28,palette.ink)
    key:="R3" if pad_hint_ready() else "G"
    field_draft_text(s.game.vi_ui,fmt.tprintf("Collect %d / %s",q.fit,key),fmt.tprintf("Thu %d / %s",q.fit,key),
        b.x+9,b.y+6,b.width-16,14,palette.paper)
    // This is a display witness, not a request from holding a control. After
    // a pause/minimize/resize or any held press, require a real neutral paint.
    if rl.IsKeyDown(CARE_COLLECT_FIT_KEY) || pad_hold(CARE_COLLECT_FIT_PAD) ||
        rl.IsMouseButtonDown(.LEFT) || ui_accept_held() {return}
    s.rehome.collect_painted={q,capture_current_viewport(),b}
}


// Exercised by the normal --test-animal-care game entry via test_rehome_native.
test_care_collect_fit_native :: proc() {
    g:=new_game();g.demo_mode=true;g.level=4;g.player=pen_pos(.Chicken)+{0,51}
    for &a,i in g.animals {if i<5 {a={kind=.Chicken,progress=1}}}
    g.inv[.Egg]=INV_LIMIT-3;g.inv[.Fertilizer]=INV_LIMIT-2
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.Y)
    shown:=s.rehome.collect_painted.quote
    test_require(s.game.panel==.Animal_Care && shown.status==.Ready && shown.ready==5 && shown.fit==2 &&
        shown.left==3 && s.game.inv==g.inv && s.game.animals==g.animals,
        "native Care paints exact 2 eggs plus 2 fertilizer while keeping 3 ready before any action")
    s.game.inv[.Egg]-=1
    unchanged:=s.game.inv
    qa_press_key(&s,.G)
    test_require(s.game.inv==unchanged && s.game.animals==g.animals && !s.rehome.open,
        "native exact partial collection rejects a stale product stack even when two still fit")
    qa_press_key(&s,.G)
    test_require(s.game.inv[.Egg]==INV_LIMIT-2 && s.game.inv[.Fertilizer]==INV_LIMIT &&
        s.game.animals[0].progress==0 && s.game.animals[1].progress==0 && s.game.animals[2]==g.animals[2] &&
        s.game.coins==g.coins && s.game.stash==g.stash && s.game.animal_roster_revision==g.animal_roster_revision &&
        s.rehome.collect_painted.quote.status!=.Ready && profile_entry_status(SAVE_FILE,false)==.Missing,
        "native Care explicit G atomically collects exactly the first two and leaves normal inventory, roster and saves scoped")
}
