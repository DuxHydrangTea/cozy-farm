package cozy_farm_runtime

import "core:fmt"
import "core:strings"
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
    plot,tempo:=field_draft_when({plots=3,early_day=LAST_PLAYABLE_DAY-1,late_day=LAST_PLAYABLE_DAY,
        early_second=1,late_second=480},true),field_draft_when({plots=3,early_day=1,late_day=2,
        early_second=1,late_second=480},false)
    test_require(vi_supported(plot) && vi_width(plot,12)<=310 &&
        len(tempo)>0 && field_draft_when({plots=4,status=.Out_Of_Season},false)=="-",
        "Draft long dates fit the compact Vietnamese cell and invalid rows never show harvest dates")
    viewports:=[2][2]i32{{960,720},{1280,720}}
    for dims in viewports {
        b:=field_draft_bounds(dims[0],dims[1])
        undo:=field_draft_stage(b,int(Field_Draft_Control.Undo))
        last_cell:=field_draft_adjust_rect(field_draft_row_rect(b,int(Crop.Moon_Plum)-1),3)
        test_require(undo.x+undo.width<b.x+709 && undo.x>=b.x && last_cell.y+last_cell.height<=b.y+423 &&
            b.x>=0 && b.y>=0 && b.x+b.width<=f32(dims[0]) && b.y+b.height<=f32(dims[1]),
            "Stage and row hitboxes sit inside both 4:3 and widescreen planner bounds")
    }
    test_require(field_draft_entry_copy(false,false)=="Sowing draft / Tab" &&
        field_draft_entry_copy(true,true)=="Nháp gieo / RB" &&
        strings.contains(field_draft_help_copy(true,false),"LB + left/right") &&
        strings.contains(field_draft_help_copy(false,true),"Shift + trái/phải"),
        "Calendar chip and fertilizer instructions expose only the current device's working bindings")
    test_require(field_draft_control_copy(.Date,false,false,false,true)=="Tomorrow / Enter" &&
        field_draft_control_copy(.Date,true,true,true,true)=="Hôm nay / A" &&
        field_draft_control_copy(.Date,true,false,false,false)=="Last playable day" &&
        field_draft_control_copy(.Undo,true,false,false,true)=="Undo reset / LT",
        "Date and undo labels name their actual effect and active input")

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

    stage_width:=i32(field_draft_stage(field_draft_rect(),0).width)-15
    fit:=true
    modes:=[2]bool{false,true}
    for op in Field_Draft_Control {
        for pad in modes {
            for tomorrow in modes {
                for enabled in modes {
                    en:=field_draft_control_copy(op,pad,false,tomorrow,enabled)
                    vi:=field_draft_control_copy(op,pad,true,tomorrow,enabled)
                    en_width,vi_rail:=rl.MeasureText(fmt.ctprintf("%s",en),12),vi_width(vi,12)
                    each:=en_width<=stage_width && vi_supported(vi) && vi_rail<=stage_width
                    if !each {fmt.println("Stage copy too wide or unsupported:",en,en_width,vi,vi_rail,stage_width)}
                    fit=fit && each
                }
            }
        }
    }
    test_require(fit,"Every device and locale's stage label fits at the renderer's minimum font size")
    s.calendar_index=int(Crop.Berry)-1
    qa_press_key(&s,.TAB)
    test_require(s.game.panel==.Field_Draft && s.field_draft.focus==.Berry &&
        field_draft_view(&s.game,&s.field_draft).requested==0,"Calendar opens an empty draft focused on the selected crop")
    qa_press_key(&s,.RIGHT)
    bx:=field_draft_row_rect(field_draft_rect(),int(Crop.Berry)-1)
    field_draft_test_click(&s,field_draft_adjust_rect(bx,3))
    field_draft_test_click(&s,field_draft_adjust_rect(bx,3))
    test_require(s.field_draft.plots[.Berry]==1 && s.field_draft.fertilized[.Berry]==1,
        "Shared pointer stepper cannot exceed an existing plot count for fertilizer")
    prior:=field_draft_snapshot(s.field_draft)
    qa_press_key(&s,.HOME)
    test_require(s.field_draft.plots[.Wheat]==6 && s.field_draft.plots[.Berry]==0 && s.field_draft.undo!=nil,
        "Starter replaces existing scratch quantities and exposes Undo")
    qa_press_key(&s,.Z)
    test_require(field_draft_snapshot(s.field_draft)==prior && s.field_draft.undo==nil,
        "Keyboard Undo restores previous rows, focus and fertilizer once")
    field_draft_test_click(&s,field_draft_stage(field_draft_rect(),0))
    test_require(s.field_draft.tomorrow &&
        field_draft_view(&s.game,&s.field_draft).rows[.Berry].status==.Out_Of_Season,
        "Date click forecasts tomorrow without planting any plot or clearing invalid rows")

    pad_enabled=true;pad_mock=true
    pad_frame={connected=true}
    pad_frame.pressed[.LEFT_FACE_UP]=true;pad_frame.pressed[.LEFT_FACE_RIGHT]=true
    pad_frame.down[.LEFT_FACE_UP]=true;pad_frame.down[.LEFT_FACE_RIGHT]=true
    qa_tick(&s,0.017)
    pad_frame={connected=true}
    qa_tick(&s,0.017)
    test_require(s.field_draft.focus==.Wheat && s.field_draft.plots[.Wheat]==0,
        "Simultaneous vertical and horizontal D-pad motion does not edit the newly focused crop")
    qa_chord_frame(&s,.LEFT_FACE_RIGHT)
    qa_chord_frame(&s,.LEFT_FACE_RIGHT,.LEFT_TRIGGER_1)
    test_require(s.field_draft.focus==.Wheat && s.field_draft.plots[.Wheat]==1 &&
        s.field_draft.fertilized[.Wheat]==1,"Virtual D-pad and LB edit draft quantities through the production loop")
    prior=field_draft_snapshot(s.field_draft)
    qa_chord_frame(&s,.RIGHT_FACE_LEFT)
    test_require(field_draft_snapshot(s.field_draft)=={focus=.Wheat},
        "Controller Clear resets all draft quantities, date and focus")
    qa_chord_frame(&s,FIELD_DRAFT_UNDO_PAD)
    test_require(field_draft_snapshot(s.field_draft)==prior && s.field_draft.undo==nil,
        "Controller LT only undoes the last overwrite and restores the prior date")
    qa_chord_frame(&s,.RIGHT_FACE_LEFT)
    qa_chord_frame(&s,.LEFT_FACE_RIGHT)
    test_require(s.field_draft.undo==nil && s.field_draft.plots[.Wheat]==1,
        "A new edit ends the prior undo rather than silently overwriting the new quantity")
    qa_chord_frame(&s,.RIGHT_FACE_RIGHT)
    pad_mock=false
    field_draft_test_click(&s,field_draft_chip(calendar_window()))
    test_require(s.game.panel==.Field_Draft && s.field_draft=={focus=.Berry},
        "Closing discards scratch and undo; mouse reopening still follows Calendar selection")
    s.game.day=LAST_PLAYABLE_DAY
    field_draft_test_click(&s,field_draft_stage(field_draft_rect(),0))
    qa_press_key(&s,.ENTER)
    test_require(!s.field_draft.tomorrow && !field_draft_control_available(&s.game,&s.field_draft,.Date),
        "The final playable date disables both pointer and keyboard toggling")
    s.game.day=g.day
    s.field_draft.plots[.Berry]=FIELD_DRAFT_CAP
    field_draft_test_click(&s,field_draft_adjust_rect(bx,1))
    field_draft_test_click(&s,field_draft_adjust_rect(bx,2))
    test_require(s.field_draft.plots[.Berry]==FIELD_DRAFT_CAP && s.field_draft.fertilized[.Berry]==0,
        "Disabled plus and minus steppers cannot exceed their own distinct limits")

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
    old_enabled,old_mock,old_frame,old_hint:=pad_enabled,pad_mock,pad_frame,pad_last_hint
    defer {pad_enabled,pad_mock,pad_frame,pad_last_hint=old_enabled,old_mock,old_frame,old_hint}
    pad_enabled,pad_mock,pad_last_hint=true,true,true
    pad_frame.connected=true
    qa_render_panel(&s,"qa-field-calendar-entry-pad.png")
    pad_last_hint=false
    s.game.panel=.Field_Draft
    s.field_draft={focus=.Wheat}
    s.field_draft.plots[.Wheat]=4;s.field_draft.fertilized[.Wheat]=1;s.field_draft.plots[.Berry]=4
    qa_render_panel(&s,"qa-field-mixed-en.png")
    s.game.vi_ui=true;s.game.high_contrast=true;s.field_draft.tomorrow=true;s.field_draft.focus=.Melon
    s.field_draft.plots[.Melon]=2;s.field_draft.fertilized[.Melon]=2;s.field_draft.plots[.Sunflower]=1
    qa_render_panel(&s,"qa-field-season-vi.png")
    s.game.day=LAST_PLAYABLE_DAY;s.game.clock=DUSK-70;s.field_draft.focus=.Wheat
    qa_render_panel(&s,"qa-field-final-day-vi.png")
    s.field_draft.tomorrow=false;s.game.day=LAST_PLAYABLE_DAY
    field_draft_replace(&s.field_draft,{focus=.Moon_Plum})
    pad_last_hint=true
    qa_render_panel(&s,"qa-field-last-day-pad-vi.png")
}
