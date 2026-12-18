package cozy_farm_runtime

import "core:fmt"
import win "core:sys/windows"
import rl "vendor:raylib"

Render_Parity_Scene :: enum {Animals_Day,Animals_Dusk,Pointer_Plot,Pointer_UI,Town,Contrast}
render_parity_scene_name :: proc(scene:Render_Parity_Scene)->string {
    switch scene {
    case .Animals_Day: return "animals-day"
    case .Animals_Dusk: return "animals-dusk"
    case .Pointer_Plot: return "pointer-plot"
    case .Pointer_UI: return "pointer-ui"
    case .Town: return "town"
    case .Contrast: return "contrast"
    }
    return ""
}

test_render_frame_parity_pure :: proc() {
    test_render_animal_places()
    test_render_parity_transient()
    fmt.println("PASS: frame-local render reuse")
}

render_pair_fixture :: proc(scene:Render_Parity_Scene,s:^Session)->rl.Vector2 {
    g:=new_game();g.demo_mode=true;g.level=4;g.day=12;g.clock=196;g.slot=1
    for &a,i in g.animals {
        kind:=Beast(i%5+1)
        a={kind=kind,feed=beast_feed_seconds(kind) if i%4!=1 else 0,progress=f32(i%4)/3}
    }
    for &plot,i in g.plots {plot={crop=Crop(i%4+1),growth=f32(i%7+1)/7,fertilized=i%3==0}}
    g.player={800,248}
    #partial switch scene {
    case .Animals_Dusk:
        g.clock=557
        photo_receipt_record(&g,.Saved,"screenshots/cozy-photo-day000012-farm-studio-4850.png")
    case .Pointer_Plot: g.player=plot_pos(0)+rl.Vector2{25,19}
    case .Pointer_UI:
        g.player=plot_pos(2)+rl.Vector2{12,16}
        tell(&g,"The farm gate is open.\nTake the path to town.")
    case .Town:
        g.area=.Town;g.player=STALL_POS[2]+rl.Vector2{20,25};npc_update(&g,0)
        save_ui_tell(&g,.Save_Busy)
    case .Contrast: g.high_contrast=true;g.vi_ui=true;g.player=plot_pos(1)+rl.Vector2{16,28}
    }
    s^={game=g,camera=fit_camera(g.player,g.player,1),elapsed=3.45}
    point:=rl.Vector2{-20,-20}
    #partial switch scene {
    case .Pointer_Plot: point=rl.GetWorldToScreen2D(plot_pos(0),s.camera)
    case .Pointer_UI:
        hit:=hud_hotbar_slot(f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()),2)
        point={hit.x+hit.width/2,hit.y+hit.height/2}
    case .Town: point=rl.GetWorldToScreen2D(STALL_POS[2],s.camera)
    case .Contrast: point=rl.GetWorldToScreen2D(plot_pos(1),s.camera)
    }
    return point
}

render_pair_png :: proc(s:^Session,at:rl.Vector2,scene:Render_Parity_Scene,legacy:bool) {
    before:=s.game
    for _ in 0..<12 {
        if rl.WindowShouldClose() {panic("render parity fixture window closed")}
        // Reset synthetic viewport coordinates each frame. Never move the physical pointer.
        rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(at.x),i32(at.y),0,0}})
        if scene==.Pointer_Plot || scene==.Contrast {
            target,_,reachable:=art_pointer_pick(&s.game,s.camera)
            expected:=0 if scene==.Pointer_Plot else 1
            if target!=(Target{.Plot,expected}) || !reachable {panic("render parity did not hold a reachable pointer target")}
        }
        draw_frame(s,legacy_render=legacy)
        test_require(s.presented_hud.notice==hud_active_notice_rect(&s.game,
            f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())),
            "presented click bounds equal independently measured notice")
    }
    if s.game!=before {panic("render parity fixture changed gameplay")}
    variant:="reference" if legacy else "optimized"
    qa_write_png(fmt.ctprintf("qa-render-parity-%s-%s.png",render_parity_scene_name(scene),variant))
}

render_parity_is_hidden :: proc()->bool {
    if !rl.IsWindowReady() {return false}
    when ODIN_OS==.Windows {
        // Raylib's cached focus flag can start true before a GLFW focus
        // callback. Verify the native HWND without requesting input/focus.
        hwnd:=cast(win.HWND)rl.GetWindowHandle()
        user32:=win.GetModuleHandleA("user32.dll")
        if hwnd==nil || user32==nil {return false}
        Visible_Query :: proc "system"(win.HWND)->win.BOOL
        Foreground_Query :: proc "system"()->win.HWND
        visible:=transmute(Visible_Query)win.GetProcAddress(user32,"IsWindowVisible")
        foreground:=transmute(Foreground_Query)win.GetProcAddress(user32,"GetForegroundWindow")
        return visible!=nil && foreground!=nil && !bool(visible(hwnd)) && foreground()!=hwnd
    } else {
        return rl.IsWindowHidden() && !rl.IsWindowFocused()
    }
}

capture_render_frame_parity :: proc(o:Options) {
    init_screen(o,true,o.qa_render_hidden)
    defer rl.CloseWindow()
    if o.qa_render_hidden {
        test_require(render_parity_is_hidden(),
            "isolated render QA requires a hidden, unfocused viewport")
        fmt.println("QA_HIDDEN_WINDOW_CONFIRMED")
    }
    s:Session
    for i in 0..<6 {
        scene:=Render_Parity_Scene(i)
        point:=render_pair_fixture(scene,&s)
        render_pair_png(&s,point,scene,true)
        render_pair_png(&s,point,scene,false)
        if o.qa_render_hidden {test_require(render_parity_is_hidden(),"QA remained hidden and unfocused")}
        fmt.printf("QA_RENDER_PAIR=%s\n",render_parity_scene_name(scene))
    }
}
