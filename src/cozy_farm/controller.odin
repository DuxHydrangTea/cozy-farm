package cozy_farm_runtime
import rl "vendor:raylib"
import "core:math"
import "core:testing"

PAD_DEADZONE :: f32(0.20)
Controller_Frame :: struct {
    connected:bool,
    stick:rl.Vector2,
    pressed:[rl.GamepadButton]bool,
    down:[rl.GamepadButton]bool,
}
@(private) pad_frame:Controller_Frame
@(private) pad_enabled:=true
@(private) pad_mock:bool

@(private) pad_slot:i32=-1
@(private) pad_last_hint:bool
@(private) pad_previous:Controller_Frame
Pad_Handoff :: struct {blocked:[rl.GamepadButton]bool,axis:bool}
@(private) pad_handoff:Pad_Handoff

controller_slot :: proc(previous:i32,seats:[4]bool)->i32 {
    if previous>=0 && previous<4 && seats[previous] {return previous}
    for present,i in seats {if present {return i32(i)}}
    return -1
}
controller_mask_handoff :: proc(frame:^Controller_Frame,mask:^Pad_Handoff,changed:bool) {
    if changed {
        mask^={blocked=frame.down,axis=pad_shape(frame.stick)!={}}
        frame.pressed={}
    }
    for k in rl.GamepadButton {
        if !frame.down[k] {mask.blocked[k]=false}
        if mask.blocked[k] {frame.down[k]=false;frame.pressed[k]=false}
    }
    if pad_shape(frame.stick)=={} {mask.axis=false}
    if mask.axis {frame.stick={}}
}

Desktop_Hint_Motion :: struct {travel:rl.Vector2, started:f64, active:bool}
@(private) desk_hint_motion:Desktop_Hint_Motion

desktop_hint_motion :: proc(motion:^Desktop_Hint_Motion,delta:rl.Vector2,now:f64,hard_edge:bool)->bool {
    if hard_edge {motion^={};return true}
    if !(now>=0 && now<1e12) || !(abs(delta.x)<1e6 && abs(delta.y)<1e6) {motion^={};return false}
    if !motion.active || now<motion.started || now-motion.started>0.120 {
        motion^={started=now,active=delta!={}}
    }
    if !motion.active {return false}
    motion.travel+=delta
    // Treat net displacement as intent so alternating one-pixel noise cancels out.
    if distance_sq(motion.travel,{})>=16 {motion^={};return true}
    return false
}

desktop_input_edge :: proc()->bool {
    hard_edge:=rl.GetMouseWheelMove()!=0 || rl.IsMouseButtonPressed(.LEFT) ||
        rl.IsMouseButtonPressed(.RIGHT) || rl.IsMouseButtonPressed(.MIDDLE)
    // Do not consume either Raylib input queue: text-entry panels own them.
    if !hard_edge {
        for k in rl.KeyboardKey {if k!=.KEY_NULL && rl.IsKeyPressed(k) {hard_edge=true;break}}
    }
    return desktop_hint_motion(&desk_hint_motion,rl.GetMouseDelta(),rl.GetTime(),hard_edge)
}

// root-odin-test: controller_mouse_hint_test
controller_mouse_hint_test :: proc(t:^testing.T) {
    motion:Desktop_Hint_Motion
    shown_pad:=Controller_Frame{connected=true}
    shown_pad.pressed[.RIGHT_FACE_DOWN]=true
    for i in 0..<9 {
        x:=f32(1) if i%2==0 else -1
        desktop:=desktop_hint_motion(&motion,{x,0},f64(i)*0.012,false)
        testing.expect(t,!desktop && controller_hint_mode(true,{},shown_pad,desktop),
            "alternating sub-threshold mouse noise does not steal fresh controller hints")
    }
    motion={}
    testing.expect(t,!desktop_hint_motion(&motion,{2,0},1,false) &&
        desktop_hint_motion(&motion,{2,0},1.04,false),"intentional mouse movement switches hints")
    testing.expect(t,!desktop_hint_motion(&motion,{2,0},2,false) &&
        !desktop_hint_motion(&motion,{2,0},2.2,false),"old movement expires")
    testing.expect(t,desktop_hint_motion(&motion,{},2.21,true) && !motion.active &&
        !controller_hint_mode(true,shown_pad,shown_pad,true),"keyboard, click and wheel still switch immediately")
}
controller_hint_mode :: proc(prior:bool,old,now:Controller_Frame,desktop:bool)->bool {
    if !now.connected || desktop {return false}
    for k in rl.GamepadButton {
        if now.pressed[k] || (now.down[k] && !old.down[k]) {return true}
    }
    return prior || (pad_shape(now.stick)!={} && distance_sq(old.stick,now.stick)>0.0064)
}
pad_hint_ready :: proc()->bool {return pad_ready() && pad_last_hint}

controller_begin :: proc() {
    if !pad_mock {
        pad_frame={}
        if !pad_enabled {pad_slot=-1;pad_last_hint=false;pad_previous={};desk_hint_motion={};return}
        seats:[4]bool
        if pad_slot>=0 && pad_slot<4 && rl.IsGamepadAvailable(pad_slot) {seats[pad_slot]=true}
        else {for i in 0..<4 {if rl.IsGamepadAvailable(i32(i)) {seats[i]=true;break}}}
        active:=controller_slot(pad_slot,seats)
        changed:=active!=pad_slot
        pad_slot=active
        if active>=0 {
            pad_frame.connected=true
            pad_frame.stick={rl.GetGamepadAxisMovement(active,.LEFT_X),rl.GetGamepadAxisMovement(active,.LEFT_Y)}
            for i in 1..=int(rl.GamepadButton.RIGHT_THUMB) {
                key:=rl.GamepadButton(i)
                pad_frame.pressed[key]=rl.IsGamepadButtonPressed(active,key)
                pad_frame.down[key]=rl.IsGamepadButtonDown(active,key)
            }
            controller_mask_handoff(&pad_frame,&pad_handoff,changed)
        }
        if changed {pad_previous={};pad_last_hint=false;desk_hint_motion={}}
    }
    if !pad_ready() {pad_last_hint=false;pad_previous={};desk_hint_motion={};return}
    wants_pad:=controller_hint_mode(pad_last_hint,pad_previous,pad_frame,false)
    pad_last_hint=wants_pad && !(rl.IsWindowReady() && desktop_input_edge())
    pad_previous=pad_frame
}
pad_ready :: proc() -> bool {return pad_enabled && pad_frame.connected}
pad_press :: proc(b:rl.GamepadButton) -> bool {return pad_ready() && pad_frame.pressed[b]}
pad_hold :: proc(b:rl.GamepadButton) -> bool {return pad_ready() && pad_frame.down[b]}
ui_up :: proc()->bool {return rl.IsKeyPressed(.UP) || pad_press(.LEFT_FACE_UP)}
ui_down :: proc()->bool {return rl.IsKeyPressed(.DOWN) || pad_press(.LEFT_FACE_DOWN)}
ui_left :: proc()->bool {return rl.IsKeyPressed(.LEFT) || pad_press(.LEFT_FACE_LEFT)}
ui_right :: proc()->bool {return rl.IsKeyPressed(.RIGHT) || pad_press(.LEFT_FACE_RIGHT)}
ui_accept :: proc()->bool {return rl.IsKeyPressed(.ENTER)||rl.IsKeyPressed(.KP_ENTER)||pad_press(.RIGHT_FACE_DOWN)}
ui_accept_held :: proc()->bool {return rl.IsKeyDown(.ENTER)||rl.IsKeyDown(.KP_ENTER)||pad_hold(.RIGHT_FACE_DOWN)}
ui_back :: proc()->bool {return rl.IsKeyPressed(.ESCAPE)||pad_press(.RIGHT_FACE_RIGHT)}
pad_shape :: proc(raw:rl.Vector2)->rl.Vector2 {
    if !(raw.x>=-2 && raw.x<=2 && raw.y>=-2 && raw.y<=2) {return {}}
    mag:=math.sqrt(raw.x*raw.x+raw.y*raw.y)
    if mag<=PAD_DEADZONE {return {}}
    step:=clamp((mag-PAD_DEADZONE)/(1-PAD_DEADZONE),0,1)
    return raw*(step/mag)
}
pad_motion :: proc() -> rl.Vector2 {
    if !pad_ready() {return {}}
    hat:=rl.Vector2{f32(int(pad_hold(.LEFT_FACE_RIGHT))-int(pad_hold(.LEFT_FACE_LEFT))),f32(int(pad_hold(.LEFT_FACE_DOWN))-int(pad_hold(.LEFT_FACE_UP)))}
    if hat.x!=0 || hat.y!=0 {
        if hat.x!=0 && hat.y!=0 {return hat*0.70710678}
        return hat
    }
    return pad_shape(pad_frame.stick)
}
test_pad_unit :: proc() {
    min_noise:=pad_shape({0.08,0.07})
    test_require(min_noise=={0,0},"controller dead zone rejects stick drift")
    mid:=pad_shape({0.6,0})
    test_require(mid.x>=0.4999 && mid.x<=0.5001 && mid.y==0,"stick magnitude expands smoothly after dead zone")
    diag:=pad_shape({1,1})
    test_require(distance_sq(diag,{0,0})<1.0001 && diag.x==diag.y,"stick diagonal cannot exceed maximum walking speed")
    pad_mock=true
    defer {pad_frame={};pad_mock=false;pad_enabled=true}
    pad_frame=Controller_Frame{connected=true,stick={1,0}}
    pad_frame.down[.LEFT_FACE_UP]=true
    test_require(pad_motion()=={0,-1},"D-pad takes precedence when pressed")
    pad_enabled=false
    test_require(!pad_ready() && pad_motion()=={0,0},"disable option ignores connected controller")
}

