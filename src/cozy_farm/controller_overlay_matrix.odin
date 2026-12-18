package cozy_farm_runtime

import rl "vendor:raylib"

// Invoked inside the controller matrix's existing test window. It never
// injects A/F2 or calls Studio capture; each fixture stays in Demo mode.
test_controller_overlay_matrix :: proc() {
    previous_frame,previous_enabled,previous_mock:=pad_frame,pad_enabled,pad_mock
    pad_enabled=true
    pad_mock=true
    pad_frame={}
    defer {pad_frame=previous_frame;pad_enabled=previous_enabled;pad_mock=previous_mock}
    controller_overlay_subject_case()
    controller_overlay_light_case()
    controller_overlay_close_case()
    controller_overlay_disabled_case()
}

controller_overlay_fixture :: proc(area:Area) -> Session {
    g:=new_game()
    g.area=area
    if area==.Town {g.player=TOWN_START}
    g.demo_mode=true
    g.day=11
    g.clock=324
    g.slot=4
    g.tool_pin=.Pumpkin
    g.inv[.Wheat]=8
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    s.studio=Studio_State{active=true,overlay=true,camera=s.camera,anchor=-1}
    return s
}

controller_overlay_subject_case :: proc() {
    s:=controller_overlay_fixture(.Town)
    before:=s.game
    normal:=s.camera
    qa_chord_frame(&s,.RIGHT_TRIGGER_1)
    first:=s.studio.anchor
    qa_chord_frame(&s,.RIGHT_TRIGGER_1)
    anchors:=studio_anchors(&s.game)
    expected:=s.studio.camera
    expected.target=anchors[1].target
    studio_bound(&expected,f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
    test_require(first==0 && s.studio.anchor==1 && s.studio.active && s.studio.overlay &&
        s.studio.camera.target==expected.target && s.camera==normal &&
        s.game.slot==before.slot && s.game.tool_pin==before.tool_pin && s.game.inv==before.inv &&
        s.game.panel==.None && !s.studio.shot && !s.photo_requested,
        "pad-matrix/view/RB cycles two Studio subjects without changing the equipped tool")
}

controller_overlay_light_case :: proc() {
    s:=controller_overlay_fixture(.Farm)
    before:=s.game
    normal:=s.camera
    qa_chord_frame(&s,.LEFT_TRIGGER_1)
    first:=s.studio.light
    qa_chord_frame(&s,.LEFT_TRIGGER_1)
    test_require(first==1 && s.studio.light==2 && s.studio.anchor == -1 && s.studio.active &&
        s.game.clock==before.clock && s.game.day==before.day && s.game.player==before.player &&
        s.game.inv==before.inv && s.game.plots==before.plots && s.game.coins==before.coins &&
        s.game.slot==before.slot && s.camera==normal && !s.studio.shot && !s.photo_requested,
        "pad-matrix/view/LB changes preview illumination only, not farm time or stock")
}

controller_overlay_close_case :: proc() {
    s:=controller_overlay_fixture(.Farm)
    normal:=s.camera
    before:=s.game.player
    s.studio.camera.target={1110,710}
    s.studio.camera.zoom=2
    qa_chord_frame(&s,.RIGHT_FACE_RIGHT)
    test_require(!s.studio.active && s.game.panel==.None && s.camera==normal &&
        s.game.player==before && !s.window_pause.blocked && !s.studio.shot && !s.photo_requested,
        "pad-matrix/view/B closes Studio into the old camera without entering Pause")
}

controller_overlay_disabled_case :: proc() {
    s:=controller_overlay_fixture(.Town)
    before:=s.game
    normal:=s.camera
    pad_enabled=false
    defer {pad_enabled=true}
    qa_chord_frame(&s,.RIGHT_TRIGGER_1,.LEFT_TRIGGER_1)
    qa_chord_frame(&s,.RIGHT_FACE_RIGHT,.RIGHT_TRIGGER_1)
    qa_chord_frame(&s,.RIGHT_FACE_RIGHT)
    test_require(!pad_ready() && s.studio.active && s.studio.anchor==-1 && s.studio.light==0 &&
        s.camera==normal && s.game.clock==before.clock && s.game.slot==before.slot &&
        s.game.tool_pin==before.tool_pin && s.game.panel==.None &&
        !s.studio.shot && !s.photo_requested,
        "pad-matrix/view/disabled controller ignores bumper chords and plain B")
}

