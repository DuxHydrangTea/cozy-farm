package cozy_farm_runtime

import rl "vendor:raylib"

// This is a preview lens, never the active device for a lesson launch.
practice_guide_device :: proc(p:^Practice_UI)->Practice_Device {
    return p.guide_device if p.guide_override else p.device
}

practice_cycle_guide :: proc(p:^Practice_UI)->bool {
    if !p.preview {return false}
    p.guide_device=Practice_Device((int(practice_guide_device(p))+1)%len(Practice_Device))
    p.guide_override=true
    return true
}

practice_guide_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-255,r.y+20,184,32}
}

practice_guide_labels :: proc(device:Practice_Device,pad:bool)->(cstring,string) {
    switch device {
    case .Keyboard: return "L3: Keyboard" if pad else "H: Hint - Keyboard","L3: Bàn phím" if pad else "H: Bàn phím"
    case .Pad: return "L3: Gamepad" if pad else "H: Hint - Gamepad","L3: Tay cầm" if pad else "H: Tay cầm"
    case .Pointer: return "L3: Mouse" if pad else "H: Hint - Mouse","L3: Chuột" if pad else "H: Chuột"
    }
    return "Controls","Điều khiển"
}

test_practice_guide_device :: proc() {
    s:=Session{game=Game{demo_mode=true},practice_enabled=true,practice={device=.Keyboard}}
    test_require(!practice_cycle_guide(&s.practice) && practice_guide_device(&s.practice)==.Keyboard,
        "preview device selection never changes the initial practice board")
    practice_select(&s,0,.Keyboard)
    _=practice_cycle_guide(&s.practice)
    test_require(s.practice.preview && !s.practice.active && s.practice.device==.Keyboard &&
        practice_guide_device(&s.practice)==.Pad,
        "viewing the gamepad instructions does not confirm or switch the launch input")
    _=practice_cycle_guide(&s.practice)
    test_require(practice_guide_device(&s.practice)==.Pointer,"keyboard guide cycles through the three hints")
    r:=rl.Rectangle{90,48,778,504}
    center:=practice_guide_rect(r)
    p:=rl.Vector2{center.x+4,center.y+7}
    test_require(practice_hit(r,p,true)==.Guide_Device && practice_hit(r,p,false)==.None &&
        center.x+center.width<read_panel_close_rect(r).x,"preview button fits and is absent before choosing a lesson")
    practice_select(&s,0,.Keyboard)
    test_require(s.practice.active && s.practice.device==.Keyboard && !s.practice.guide_override &&
        s.game.notice==practice_first_action(.Field,false,.Keyboard),
        "confirming starts the lesson with actual input, not the preview lens")
    fit:=true
    for d in Practice_Device {
        _,vi:=practice_guide_labels(d,true)
        fit=fit && vi_supported(vi) && vi_width(vi,14)<=168
    }
    test_require(fit,"preview device label is localized and fits its compact button")
}
