package cozy_farm

import "core:fmt"
import rl "vendor:raylib"

test_field_draft_layout :: proc() {
    r:=field_draft_bounds(960,600)
    left,right:=field_draft_adjust_rect(field_draft_row_rect(r,0),0),field_draft_adjust_rect(field_draft_row_rect(r,0),3)
    last:=field_draft_row_rect(r,int(Crop.Moon_Plum)-1)
    chip:=field_draft_chip({51,59,858,482})
    test_require(r.x>=0 && r.y>=0 && r.x+r.width<=960 && r.y+r.height<=600 &&
        right.x>=left.x+left.width && last.y+last.height<=r.y+423 &&
        chip.x+chip.width<=909-233,
        "Draft controls and entry fit the compact viewport without intersecting the calendar pin")
    plot,tempo:=field_draft_when({plots=3,early_day=FIELD_DRAFT_LAST_DAY,late_day=FIELD_DRAFT_LAST_DAY+1,
        early_second=1,late_second=480},true),field_draft_when({plots=3,early_day=1,late_day=2,
        early_second=1,late_second=480},false)
    test_require(vi_supported(plot) && vi_width(plot,12)<=310 &&
        len(tempo)>0 && field_draft_when({plots=4,status=.Out_Of_Season},false)=="-",
        "Draft long dates fit the compact Vietnamese cell and invalid rows never show harvest dates")
}

field_draft_test_click :: proc(s:^Session,b:rl.Rectangle) {
    qa_click_screen(s,{b.x+b.width/2,b.y+b.height/2})
}

test_field_draft_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    old_enabled,old_mock,old_frame:=pad_enabled,pad_mock,pad_frame
    defer {pad_enabled,pad_mock,pad_frame=old_enabled,old_mock,old_frame}
    g:=new_game();g.panel=.Calendar;g.demo_mode=true;g.day=7;g.clock=DUSK-10
    g.inv[.Berry_Seed]=4;g.stash[.Wheat_Seed]=2;g.inv[.Fertilizer]=1
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    before,stat:=save_payload(&g);defer delete(before)

    qa_press_key(&s,.TAB)
    test_require(s.game.panel==.Field_Draft && s.field_draft.focus==.Wheat &&
        field_draft_view(&s.game,&s.field_draft).requested==0,"Calendar opens an empty draft with the Tab shortcut")
    qa_press_key(&s,.HOME)
    qa_press_key(&s,.DOWN)
    qa_press_key(&s,.RIGHT)
    test_require(s.field_draft.plots[.Wheat]==6 && s.field_draft.focus==.Berry && s.field_draft.plots[.Berry]==1,
        "Starter and keyboard actions change draft crop quantities but not the farm")
    bx:=field_draft_row_rect(field_draft_rect(),int(Crop.Berry)-1)
    field_draft_test_click(&s,field_draft_adjust_rect(bx,3))
    field_draft_test_click(&s,field_draft_stage(field_draft_rect(),0))
    test_require(s.field_draft.fertilized[.Berry]==1 && s.field_draft.tomorrow &&
        field_draft_view(&s.game,&s.field_draft).rows[.Berry].status==.Out_Of_Season,
        "Clicks change fertilizer and forecast date without planting any plot")

    pad_enabled=true;pad_mock=true
    qa_chord_frame(&s,.LEFT_FACE_UP)
    qa_chord_frame(&s,.LEFT_FACE_LEFT)
    qa_chord_frame(&s,.LEFT_FACE_RIGHT,.LEFT_TRIGGER_1)
    test_require(s.field_draft.focus==.Wheat && s.field_draft.plots[.Wheat]==5 &&
        s.field_draft.fertilized[.Wheat]==1,"Virtual D-pad and LB edit draft quantities through the production input loop")
    qa_chord_frame(&s,.RIGHT_FACE_LEFT)
    test_require(s.field_draft=={focus=.Wheat},"Controller Clear resets all draft quantities, date and focus")
    qa_chord_frame(&s,.RIGHT_FACE_RIGHT)
    pad_mock=false
    field_draft_test_click(&s,field_draft_chip(calendar_window()))
    test_require(s.game.panel==.Field_Draft && s.field_draft=={focus=.Wheat},
        "Controller back then mouse opener starts a fresh independent draft")

    qa_press_key(&s,.F5);qa_press_key(&s,.F6);qa_press_key(&s,.F8);qa_press_key(&s,.F9)
    qa_press_key(&s,.DELETE)
    field_draft_test_click(&s,field_draft_close_button(field_draft_rect()))
    after,state:=save_payload(&s.game);defer delete(after)
    test_require(s.game==g && stat==.OK && state==.OK && string(after)==string(before) &&
        profile_entry_status(SAVE_FILE,false)==.Missing,
        "Planning, resetting and closing preserve all game state and V5 bytes and write no save")
    fmt.println("QA_TEST_PASS")
}

capture_field_draft :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.panel=.Calendar;g.day=7;g.clock=DUSK-10
    g.inv[.Wheat_Seed]=1;g.stash[.Wheat_Seed]=2;g.inv[.Wheat]=998;g.inv[.Fertilizer]=2
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2.5}
    qa_render_panel(&s,"qa-field-calendar-entry.png")
    s.game.panel=.Field_Draft
    s.field_draft={focus=.Wheat}
    s.field_draft.plots[.Wheat]=4;s.field_draft.fertilized[.Wheat]=1;s.field_draft.plots[.Berry]=4
    qa_render_panel(&s,"qa-field-mixed-en.png")
    s.game.vi_ui=true;s.game.high_contrast=true;s.field_draft.tomorrow=true;s.field_draft.focus=.Melon
    s.field_draft.plots[.Melon]=2;s.field_draft.fertilized[.Melon]=2;s.field_draft.plots[.Sunflower]=1
    qa_render_panel(&s,"qa-field-season-vi.png")
}
