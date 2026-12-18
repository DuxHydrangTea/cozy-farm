package cozy_farm_runtime

import "core:fmt"
import "core:math"
import "core:testing"
import rl "vendor:raylib"

Studio_State :: struct {
    active, overlay, shot: bool,
    camera, entry_camera, toggle_bookmark: rl.Camera2D,
    toggle_bookmark_valid:bool,
    anchor, anchor_next, light: int,
    anchor_label:cstring,
    sky:Studio_Weather,
    feedback, weather_elapsed,window_refused: f32,
}

STUDIO_LABELS :: [5]cstring{"Live light","Dawn","Noon","Dusk","Night"}
STUDIO_CLOCKS :: [5]f32{0,16,258,463,550}
STUDIO_ZOOM_MIN :: f32(0.8)
STUDIO_ZOOM_MAX :: f32(2.8)

studio_bound :: proc(c: ^rl.Camera2D, w,h: f32) {
    c.offset={w*0.5,h*0.5}
    c.zoom=clamp(c.zoom,STUDIO_ZOOM_MIN,STUDIO_ZOOM_MAX)
    half_w:=min(WORLD_W*0.5,w/(2*c.zoom))
    half_h:=min(WORLD_H*0.5,h/(2*c.zoom))
    c.target.x=clamp(c.target.x,half_w,WORLD_W-half_w)
    c.target.y=clamp(c.target.y,half_h,WORLD_H-half_h)
}

studio_anchors :: proc(g:^Game)->[4]Photo_Anchor {
    return photo_farm_anchors(g) if g.area==.Farm else photo_town_anchors(g)
}

studio_begin :: proc(s:^Session) {
    s.photo_requested=false
    s.studio=Studio_State{active=true,overlay=true,camera=s.camera,entry_camera=s.camera,anchor=-1,weather_elapsed=s.elapsed}
    studio_bound(&s.studio.camera,f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
}

studio_step :: proc(s:^Session,dt:f32) {
    q:=&s.studio
    if rl.IsKeyPressed(.O) || ui_back() {q.shot=false;q.active=false;return}
    fresh_shot:=rl.IsKeyPressed(.F2) || pad_press(.RIGHT_FACE_DOWN)
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    if rl.IsKeyPressed(.F11) {
        if !capture_window_toggle(s) {
            q.window_refused=3.8
            q.shot=false
            return
        }
        q.window_refused=0
        if q.toggle_bookmark_valid {q.camera=q.toggle_bookmark;q.toggle_bookmark_valid=false}
        else {q.toggle_bookmark=q.camera;q.toggle_bookmark_valid=true}
        studio_bound(&q.camera,f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
        // This F11 may defer a fresh F2 into its expected viewport. A request
        // waiting for an earlier framing never crosses a second explicit toggle.
        q.shot=fresh_shot
        return
    }
    before:=q.camera
    studio_bound(&before,w,h) // Passive resize is not a composition edit.
    old_light,old_sky,old_anchor:=q.light,q.sky,q.anchor
    if rl.IsKeyPressed(.H) || pad_press(.RIGHT_THUMB) {q.overlay=!q.overlay}
    if rl.IsKeyPressed(.Y) || pad_press(.RIGHT_FACE_LEFT) {studio_weather_cycle(s,1)}
    if rl.IsKeyPressed(.T) || pad_press(.LEFT_TRIGGER_1) {q.light=(q.light+1)%len(STUDIO_LABELS)}
    if rl.IsKeyPressed(.TAB) || pad_press(.RIGHT_TRIGGER_1) {
        q.anchor=q.anchor_next
        q.anchor_next=(q.anchor+1)%4
        chosen:=studio_anchors(&s.game)[q.anchor]
        q.camera.target=chosen.target
        q.anchor_label=chosen.label
    }
    if rl.IsKeyPressed(.HOME) {
        studio_restore_entry(q,w,h)
        studio_capture_intent(q,fresh_shot,true)
        studio_tick_ui(q,dt,s.reduced_motion)
        return
    }
    slip:=pad_motion()
    keyboard:=rl.Vector2{
        f32(int(rl.IsKeyDown(.D)||rl.IsKeyDown(.RIGHT))-int(rl.IsKeyDown(.A)||rl.IsKeyDown(.LEFT))),
        f32(int(rl.IsKeyDown(.S)||rl.IsKeyDown(.DOWN))-int(rl.IsKeyDown(.W)||rl.IsKeyDown(.UP))),
    }
    if keyboard.x!=0 || keyboard.y!=0 {slip=keyboard}
    mag:=math.sqrt(slip.x*slip.x+slip.y*slip.y)
    if mag>1 {slip/=mag}
    pan:=slip*(290*dt/q.camera.zoom)
    trigger:=int(pad_hold(.RIGHT_TRIGGER_2))-int(pad_hold(.LEFT_TRIGGER_2))
    inward:=rl.IsKeyPressed(.EQUAL) || rl.IsKeyPressed(.KP_ADD)
    outward:=rl.IsKeyPressed(.MINUS) || rl.IsKeyPressed(.KP_SUBTRACT)
    q.camera.zoom+=studio_zoom_delta(rl.GetMouseWheelMove(),trigger,dt,inward,outward)
    studio_pan_anchor(q,pan,w,h)
    reframed:=q.camera!=before || q.anchor!=old_anchor
    if reframed {q.toggle_bookmark_valid=false}
    studio_capture_intent(q,fresh_shot,reframed || q.light!=old_light || q.sky!=old_sky)
    studio_tick_ui(q,dt,s.reduced_motion)
}

studio_tick_ui :: proc(q:^Studio_State,dt:f32,reduced_motion:bool) {
    q.feedback=max(0,q.feedback-dt)
    q.window_refused=max(0,q.window_refused-dt)
    q.weather_elapsed=studio_weather_tick(q.weather_elapsed,dt,reduced_motion)
}

studio_restore_entry :: proc(q:^Studio_State,w,h:f32) {
    q.camera=q.entry_camera
    studio_bound(&q.camera,w,h)
    q.anchor=-1
    q.anchor_label=nil
    q.toggle_bookmark_valid=false
}

// root-odin-test: studio_restore_entry_test
studio_restore_entry_test :: proc(t:^testing.T) {
    entry:=rl.Camera2D{target={660,460},offset={480,300},zoom=1.1}
    q:=Studio_State{active=true,overlay=false,light=3,sky=.Rain,anchor=2,anchor_label="Pond",
        camera={target={1000,700},zoom=2.3},entry_camera=entry,toggle_bookmark_valid=true,shot=true}
    studio_restore_entry(&q,1280,720)
    studio_capture_intent(&q,false,true)
    testing.expect(t,q.camera.target==entry.target && q.camera.zoom==entry.zoom && q.camera.offset=={640,360},
        "Home restores the opening composition using the current viewport")
    testing.expect(t,q.active && !q.overlay && q.light==3 && q.sky==.Rain && q.anchor<0 &&
        q.anchor_label==nil && !q.toggle_bookmark_valid && !q.shot,
        "only composition changes, and a pending shot or fullscreen bookmark is not retained")
    studio_restore_entry(&q,2600,1600)
    testing.expect(t,q.camera.target=={800,500} && q.camera.offset=={1300,800} && q.entry_camera==entry,
        "large viewports safely clamp restored framing without modifying the saved entry view")
}

STUDIO_ZOOM_NOTCH :: f32(0.13)

studio_zoom_delta :: proc(wheel:f32,trigger:int,dt:f32,inward,outward:bool)->f32 {
    return (wheel+f32(int(inward)-int(outward)))*STUDIO_ZOOM_NOTCH+f32(trigger)*dt*0.8
}

// root-odin-test: studio_keyboard_zoom_test
studio_keyboard_zoom_test :: proc(t:^testing.T) {
    testing.expect(t,studio_zoom_delta(0,0,0.016,true,false)==STUDIO_ZOOM_NOTCH &&
        studio_zoom_delta(0,0,0.016,false,true)==-STUDIO_ZOOM_NOTCH &&
        studio_zoom_delta(0,0,0.016,true,true)==0,
        "keyboard zoom steps once per press and opposite presses cancel")
    original_inputs:=2*STUDIO_ZOOM_NOTCH+f32(0.5)*f32(0.8)
    testing.expect(t,studio_zoom_delta(2,1,0.5,false,false)==original_inputs &&
        studio_zoom_delta(2,1,0.5,true,true)==original_inputs,
        "wheel and gamepad retain their existing zoom rates")
    low:=rl.Camera2D{target={800,500},zoom=STUDIO_ZOOM_MIN+studio_zoom_delta(0,0,0,false,true)}
    high:=rl.Camera2D{target={800,500},zoom=STUDIO_ZOOM_MAX+studio_zoom_delta(0,0,0,true,false)}
    studio_bound(&low,960,600);studio_bound(&high,960,600)
    testing.expect(t,low.zoom==STUDIO_ZOOM_MIN && high.zoom==STUDIO_ZOOM_MAX,
        "keyboard zoom respects the same range as wheel and triggers")
}

studio_capture_intent :: proc(q:^Studio_State,fresh,changed:bool) {
    if fresh {q.shot=true}
    else if changed {q.shot=false}
}

studio_pan_anchor :: proc(q:^Studio_State,pan:rl.Vector2,w,h:f32) {
    if q.anchor>=0 && pan!={} {
        // Compare at the same zoom and viewport: a clamp/zoom on its own does
        // not disengage the selected composition.
        unpanned:=q.camera
        studio_bound(&unpanned,w,h)
        q.camera.target+=pan
        studio_bound(&q.camera,w,h)
        if q.camera.target!=unpanned.target {q.anchor=-1;q.anchor_label=nil}
        return
    }
    q.camera.target+=pan
    studio_bound(&q.camera,w,h)
}

studio_weather_tick :: proc(phase,dt:f32,reduced:bool)->f32 {
    if reduced || !(dt>0 && dt<=1) {return phase}
    return min(1e6,phase+dt)
}
studio_light_clock :: proc(g:^Game,q:^Studio_State)->f32 {
    clocks:=STUDIO_CLOCKS
    return clocks[q.light] if q.light>0 && q.light<len(clocks) else g.clock
}

studio_render :: proc(s:^Session,ready_to_capture:=true) {
    q:=&s.studio
    lights:=STUDIO_LABELS
    elapsed:=0 if s.reduced_motion else s.elapsed
    weather_phase:=0 if s.reduced_motion else q.weather_elapsed
    rl.BeginDrawing()
    rl.ClearBackground({43,58,46,255})
    render_world(&s.game,q.camera,elapsed,clean=true,sky=q.sky,
        light_override=studio_light_clock(&s.game,q),weather_override=weather_phase)
    if q.shot && ready_to_capture {
        q.shot=false
        save_player_photo(&s.game,true)
        q.feedback=3.2 if s.game.photo_receipt.outcome==.Saved else 4.2
    }
    if q.overlay {
        label:cstring="Free camera"
        if q.anchor>=0 && q.anchor_label!=nil {label=q.anchor_label}
        else if q.anchor>=0 && q.anchor<4 {label=studio_anchors(&s.game)[q.anchor].label} // synthetic direct-set captures
        photo_overlay_draw(&s.game,q.camera,label,lights[q.light],q.sky,studio_light_clock(&s.game,q))
    }
    if q.window_refused>0 {studio_window_refusal_draw(&s.game)}
    else if q.feedback>0 {photo_receipt_draw(&s.game,f32(rl.GetScreenWidth()),84)}
    window_pause_draw(s)
    rl.EndDrawing()
    free_all(context.temp_allocator)
}

studio_window_refusal_draw :: proc(g:^Game) {
    w:=min(650,f32(rl.GetScreenWidth())-36)
    if w<180 {return}
    x:=(f32(rl.GetScreenWidth())-w)*0.5
    art_round(x,84,w,40,0.29,SCENERY_HC_INK)
    text:=borderless_refused_copy(g.vi_ui)
    if g.vi_ui {
        size:=i32(16)
        for size>11 && vi_width(text,size)>i32(w)-18 {size-=1}
        vi_draw(text,i32(x)+(i32(w)-vi_width(text,size))/2,91,size,SCENERY_HC_WHITE)
    } else {
        art_center("Borderless needs a display area of at least 960x600.",x+w*0.5,96,16,SCENERY_HC_WHITE)
    }
}

test_studio_camera :: proc() {
    c:=rl.Camera2D{target={-100,9100},zoom=10}
    studio_bound(&c,1280,720)
    test_require(c.zoom==STUDIO_ZOOM_MAX && c.offset=={640,360},"Studio camera limits zoom and centers viewport")
    test_require(c.target.x>=228 && c.target.y<=872,"Studio camera cannot pan outside world edges")
    c.zoom=0;c.target={15,25};studio_bound(&c,2600,1600)
    test_require(c.zoom==STUDIO_ZOOM_MIN && c.target=={800,500},"oversized viewport centers world safely")
}

test_photo_studio_ui :: proc(o:Options) {
    qa_require_photo_fixture()
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game()
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    test_require(profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==.Missing,"Studio replay starts with empty screenshot root")
    qa_press_key(&s,.O)
    test_require(s.studio.active && s.studio.overlay,"O opens Studio with overlay")
    test_require(profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==.Missing,"opening Studio creates no screenshot folder")
    old_cam:=s.camera
    qa_press_key(&s,.RIGHT)
    test_require(s.studio.camera.target.x>old_cam.target.x && s.camera==old_cam,"camera pans independently of gameplay camera")
    before_zoom:=s.studio.camera.zoom
    qa_press_key(&s,.EQUAL)
    test_require(s.studio.camera.zoom>before_zoom && !s.studio.shot,"equals zooms in without a capture")
    qa_press_key(&s,.KP_SUBTRACT)
    test_require(math.abs(s.studio.camera.zoom-before_zoom)<0.001 && !s.studio.shot,"numpad minus reverses zoom without a capture")
    qa_press_key(&s,.TAB)
    test_require(s.studio.anchor==0,"Tab selects first Farm landmark")
    qa_press_key(&s,.T)
    test_require(s.studio.light==1 && s.game.clock==g.clock,"preview light does not change game clock")
    qa_press_key(&s,.H)
    keyboard:=!s.studio.overlay
    pad_mock=true;pad_enabled=true
    zoom:=s.studio.camera.zoom
    mock_button(&s,.RIGHT_THUMB)
    pad_overlay:=s.studio.overlay && !s.overview && s.studio.camera.zoom==zoom && !s.studio.shot
    mock_button(&s,.RIGHT_TRIGGER_2,4)
    pad_zoom:=s.studio.camera.zoom>zoom && s.studio.overlay && !s.studio.shot
    mock_button(&s,.RIGHT_THUMB)
    hidden:=!s.studio.overlay
    pad_mock=false;pad_frame={}
    test_require(keyboard && hidden && pad_overlay && pad_zoom,"H hides and restores overlay independently; R3 does the same, RT zooms without capturing")
    qa_press_key(&s,.H)
    test_require(s.studio.overlay && s.game.player==g.player,"panning did not move player")
    expected_home:=s.studio.entry_camera
    studio_bound(&expected_home,f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
    qa_press_key(&s,.HOME)
    test_require(s.studio.camera==expected_home && s.studio.light==1 && s.studio.overlay &&
        s.studio.anchor<0 && s.camera==old_cam && !s.studio.shot,"Home restores only the entry framing")
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.F2),0,0,0}})
    step(&s,0.017)
    test_require(s.studio.shot && !s.photo_requested,"F2 requests one composed capture, not a regular photo")
    draw_frame(&s)
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.F2),0,0,0}})
    test_require(!s.studio.shot && s.studio.feedback>0,"composed capture is consumed once")
    test_require(profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==.OK,"explicit capture creates local screenshot directory")
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.ESCAPE),0,0,0}})
    step(&s,0.017)
    test_require(!s.studio.active && s.game.panel==.None && s.camera==old_cam,"Escape restores previous camera without pause panel")
    test_require(s.game.clock==g.clock && s.game.day==g.day && s.game.inv==g.inv && s.game.plots==g.plots,"Studio never advances farm simulation")
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing,"Studio never writes gameplay save")
    fmt.println("QA_TEST_PASS")
}

capture_photo_studio :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.day=4;g.level=3;g.clock=250
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=3.5}
    studio_begin(&s)
    s.studio.anchor=1
    s.studio.camera.target=studio_anchors(&s.game)[1].target
    studio_bound(&s.studio.camera,f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
    s.studio.light=3
    qa_render_panel(&s,"qa-studio-overlay.png")
    s.studio.overlay=false
    qa_render_panel(&s,"qa-studio-clean.png")
}
