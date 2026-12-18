package cozy_farm_runtime

import rl "vendor:raylib"

READ_PANEL_PAD_MOD :: rl.GamepadButton.LEFT_TRIGGER_2

read_panel_world_pad :: proc(s:^Session)->bool {
    if s.game.panel!=.None || s.fade>0 || s.focus_active || s.studio.active ||
        !pad_hold(READ_PANEL_PAD_MOD) || persistence_frame()!=.None {return false}
    up,down,left,right:=pad_press(.LEFT_FACE_UP),pad_press(.LEFT_FACE_DOWN),
        pad_press(.LEFT_FACE_LEFT),pad_press(.LEFT_FACE_RIGHT)
    if !up && !down && !left {return false}
    // An ambiguous direction consumes the chord but never opens the wrong panel
    // or leaks into movement, crop/animal interaction, or tool selection.
    if int(up)+int(down)+int(left)+int(right)!=1 {return true}
    if up {s.game.panel=.Calendar}
    else if down {s.game.panel=.Pantry}
    else {s.game.panel=.Farm_Profile}
    return true
}
