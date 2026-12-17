package cozy_farm
import rl "vendor:raylib"
import "core:math"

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

controller_begin :: proc() {
    if pad_mock {return}
    pad_frame={}
    if !pad_enabled {return}
    active:=i32(-1)
    for i in 0..<4 {
        if rl.IsGamepadAvailable(i32(i)) {active=i32(i);break}
    }
    if active<0 {return}
    pad_frame.connected=true
    pad_frame.stick={rl.GetGamepadAxisMovement(active,.LEFT_X),rl.GetGamepadAxisMovement(active,.LEFT_Y)}
    for i in 1..=int(rl.GamepadButton.RIGHT_THUMB) {
        key:=rl.GamepadButton(i)
        pad_frame.pressed[key]=rl.IsGamepadButtonPressed(active,key)
        pad_frame.down[key]=rl.IsGamepadButtonDown(active,key)
    }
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

