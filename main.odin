package cozy_farm
import rl "vendor:raylib"
import "core:fmt"
import "core:os"
import "core:strings"

Run_Mode :: enum {Play,Help,Version,Test,Demo_Test,Soak_Test,Conflict_Test,Migration_Test,Migration_Read,Exit_Test,Exit_Read,Exit_Conflict,Input_Replay,Controller_Test,Photo_Test,Save_Write,Save_Read,Save_Backup,Save_Export,Farm_Shot,Town_Shot,Night_Shot,Stress_Shot,Paced_Shot,Long_Paced_Shot,Panorama_Shot,Rain_Shot,Winter_Shot,Rare_Shot,Rare_Bag,Panel_Shot,Night_Panels,Daybook_Shot,Dusk_Shot,Dusk_Test,Dusk_Guard_Test,Bed_Save_Test,Bed_Save_Read,Pause_Test,Pause_Shot,Walkthrough_Test}
Options :: struct {mode:Run_Mode,w,h:i32,reduced_motion:bool,demo_mode:bool,qa_frames:int,no_gamepad:bool,bad_arg:string}
KEY_SLOTS :: [9]rl.KeyboardKey{.ONE,.TWO,.THREE,.FOUR,.FIVE,.SIX,.SEVEN,.EIGHT,.NINE}
Session :: struct {game:Game, camera:rl.Camera2D, elapsed:f32, fade:f32, swapped:bool, backup_until:f32, fx:[24]Plot_Fx, fx_head:int, bag_focus:Item, reduced_motion:bool, diagnostics:bool,journey:Journey_Log,overview:bool,photo_requested:bool,pause_index:int,quit_requested:bool}

main :: proc() {
    options:=get_options()
    if options.bad_arg!="" {fmt.println("Unknown or invalid option:",options.bad_arg);print_help();os.exit(2)}
    switch options.mode {
    case .Help: print_help(); return
    case .Version: fmt.println("Cozy Hollow Farm",GAME_VERSION); return
    case .Test: test_game(); return
    case .Demo_Test: test_demo_mode(); return
    case .Soak_Test: soak_game(); return
    case .Conflict_Test: test_progress_conflict(); return
    case .Migration_Test: test_save_migration(); return
    case .Migration_Read: test_save_migration_read(); return
    case .Exit_Test: test_normal_exit(options); return
    case .Exit_Read: test_normal_exit_read(); return
    case .Exit_Conflict: test_exit_conflict_copy(); return
    case .Input_Replay: test_input_replay(options); return
    case .Controller_Test: test_virtual_controller(options); return
    case .Photo_Test: test_player_capture(options); return
    case .Save_Write: test_save_write(); return
    case .Save_Read: test_save_read(); return
    case .Save_Backup: test_save_backup(); return
    case .Save_Export: test_save_export(); return
    case .Panel_Shot: capture_panels(options); return
    case .Night_Panels: capture_night_panels(options); return
    case .Daybook_Shot: capture_daybook(options); return
    case .Dusk_Shot: capture_dusk_review(options); return
    case .Dusk_Test: test_dusk_sleep(options); return
    case .Dusk_Guard_Test: test_dusk_guarded(options); return
    case .Bed_Save_Test: test_bed_save(); return
    case .Bed_Save_Read: test_bed_save_read(); return
    case .Pause_Test: test_pause_replay(options); return
    case .Pause_Shot: capture_pause_panel(options); return
    case .Walkthrough_Test: test_starter_walkthrough(options); return
    case .Rare_Bag: capture_rare_bag(options); return
    case .Farm_Shot,.Town_Shot,.Night_Shot,.Stress_Shot,.Paced_Shot,.Long_Paced_Shot,.Panorama_Shot,.Rain_Shot,.Winter_Shot,.Rare_Shot: run_capture(options); return
    case .Play: _=run_game(options)
    }
}
get_options :: proc() -> Options {
    o:=Options{w=1280,h=720}
    for a in os.args[1:] {
        switch a {
        case "--help","-h": o.mode=.Help
        case "--version": o.mode=.Version
        case "--reduced-motion": o.reduced_motion=true
        case "--demo": o.demo_mode=true
        case "--no-gamepad": o.no_gamepad=true
        case "--test": o.mode=.Test
        case "--test-demo": o.mode=.Demo_Test
        case "--test-soak": o.mode=.Soak_Test
        case "--test-save-conflict": o.mode=.Conflict_Test
        case "--test-save-migration": o.mode=.Migration_Test
        case "--test-save-migration-read": o.mode=.Migration_Read
        case "--test-normal-exit": o.mode=.Exit_Test
        case "--test-normal-exit-read": o.mode=.Exit_Read
        case "--test-exit-conflict-copy": o.mode=.Exit_Conflict
        case "--test-graphics-input": o.mode=.Input_Replay
        case "--test-controller": o.mode=.Controller_Test
        case "--test-photo": o.mode=.Photo_Test
        case "--test-save-write": o.mode=.Save_Write
        case "--test-save-read": o.mode=.Save_Read
        case "--test-save-backup": o.mode=.Save_Backup
        case "--test-save-export": o.mode=.Save_Export
        case "--qa-panels": o.mode=.Panel_Shot
        case "--qa-night-panels": o.mode=.Night_Panels
        case "--qa-daybook": o.mode=.Daybook_Shot
        case "--qa-dusk": o.mode=.Dusk_Shot
        case "--test-dusk": o.mode=.Dusk_Test
        case "--test-dusk-conflict": o.mode=.Dusk_Guard_Test
        case "--test-bed-save": o.mode=.Bed_Save_Test
        case "--test-bed-read": o.mode=.Bed_Save_Read
        case "--test-pause": o.mode=.Pause_Test
        case "--qa-pause": o.mode=.Pause_Shot
        case "--test-walkthrough": o.mode=.Walkthrough_Test
        case "--qa-farm": o.mode=.Farm_Shot
        case "--qa-town": o.mode=.Town_Shot
        case "--qa-farm-night": o.mode=.Night_Shot
        case "--qa-stress": o.mode=.Stress_Shot
        case "--qa-paced": o.mode=.Paced_Shot
        case "--qa-paced-long": o.mode=.Long_Paced_Shot
        case "--qa-panorama": o.mode=.Panorama_Shot
        case "--qa-weather": o.mode=.Rain_Shot
        case "--qa-snow": o.mode=.Winter_Shot
        case "--qa-rare": o.mode=.Rare_Shot
        case "--qa-rare-bag": o.mode=.Rare_Bag
        case:
            if strings.has_prefix(a,"--width=") {
                value:=read_dimension(a[8:],0)
                if value>0 {o.w=clamp(value,960,3840)} else {o.bad_arg=a}
            }
            else if strings.has_prefix(a,"--height=") {
                value:=read_dimension(a[9:],0)
                if value>0 {o.h=clamp(value,600,2160)} else {o.bad_arg=a}
            } else {o.bad_arg=a}
        }
    }
    return o
}
read_dimension :: proc(s:string,fallback:i32) -> i32 {
    if len(s)==0 || len(s)>4 {return fallback}
    n:=i32(0)
    for c in s {
        if c<'0' || c>'9' { return fallback }
        n=n*10+i32(c-'0')
    }
    return n
}
init_screen :: proc(options:Options,qa:=false) {
    if qa {rl.SetConfigFlags({.WINDOW_UNDECORATED,.WINDOW_ALWAYS_RUN})}
    else {rl.SetConfigFlags({.WINDOW_RESIZABLE})}
    rl.InitWindow(options.w,options.h,"Cozy Hollow Farm")
    if qa {rl.SetWindowPosition(0,0)}
    else {rl.SetWindowMinSize(960,600); rl.SetTargetFPS(60)}
    rl.SetExitKey(.KEY_NULL)
}
run_game :: proc(options:Options) -> Save_Status {
    pad_enabled=!options.no_gamepad
    init_screen(options,options.qa_frames>0)
    defer rl.CloseWindow()
    s:=Session{game=new_game(),reduced_motion=options.reduced_motion}
    s.game.demo_mode=options.demo_mode
    if s.game.demo_mode {tell(&s.game,"Demo mode: no progress file will be read or written.")}
    else {reload_progress(&s.game)}
    s.camera=fit_camera(s.game.player,s.game.player,1)
    frame:=0
    for !rl.WindowShouldClose() && !s.quit_requested {
        if options.qa_frames>0 {
            if frame>=options.qa_frames {break}
            qa_exit_inputs(frame)
        }
        dt:=1.0/60.0 if options.qa_frames>0 else min(rl.GetFrameTime(),0.1)
        step(&s,dt)
        s.camera=fit_camera(s.camera.target,s.game.player,dt,s.overview)
        draw_frame(&s)
        frame+=1
    }
    return save_after_exit(&s.game)
}
reload_progress :: proc(g:^Game) {
    if g.demo_mode {tell(g,"Load is disabled in demo mode.");return}
    status:=load_progress_guarded(g,SAVE_FILE,&g.save_token)
    if status==.OK {g.save_locked=false;g.save_conflict_pending=false;g.panel=.None;g.npc_selected=-1;g.tool_pin=.None;g.guide={};tell(g,"Welcome back to Cozy Hollow.");return}
    if status==.Missing {
        preview:=new_game()
        backup:=load_backup(&preview,SAVE_FILE)
        g.save_locked=backup==.OK || backup==.Unsupported_Version || backup==.IO_Error
        if backup==.OK {tell(g,"Earlier backup found. Press F8 to review recovery.")}
        else if g.save_locked {tell(g,"Backup protected. F6 can export a new snapshot.")}
        else {tell(g,"Welcome! Select 2, then plant in a plot.")}
        return
    }
    g.save_locked=true
    tell(g,"Save unreadable. Original file protected.")
}
manual_save :: proc(g:^Game) {
    if g.demo_mode {tell(g,"Saving is disabled in demo mode.");return}
    if g.save_locked {tell(g,"Save protected. Use F8 to check for a backup or F6 to export a copy.");return}
    result:=save_progress_guarded(g,SAVE_FILE,&g.save_token)
    if result==.OK {tell(g,"Progress saved.")}
    else if result==.Protected {g.save_locked=true;g.save_conflict_pending=progress_has_conflict(g);tell(g,"Save file changed. F6 exports this game; F9 reloads the file.")}
    else {tell(g,"Save failed.")}
}
step :: proc(s:^Session,dt:f32) {
    g:=&s.game
    controller_begin()
    s.elapsed+=dt
    g.is_walking=false
    fx_step(s,dt)
    g.notice_t=max(0,g.notice_t-dt)
    if s.fade>0 {
        s.fade=max(0,s.fade-dt)
        if s.fade<=0.24 && !s.swapped {
            before:=log_probe(g)
            swap_area(g)
            log_change(s,before,.Travel)
            s.camera=fit_camera(g.player,g.player,1,s.overview)
            s.swapped=true
        }
        return
    }
    if rl.IsKeyPressed(.F2) {s.photo_requested=true}
    if rl.IsKeyPressed(.F11) {rl.ToggleBorderlessWindowed()}
    if rl.IsKeyPressed(.Z) || pad_press(.RIGHT_THUMB) {s.overview=!s.overview}
    if rl.IsKeyPressed(.F3) {s.diagnostics=!s.diagnostics}
    if rl.IsKeyPressed(.F7) {
        s.reduced_motion=!s.reduced_motion
        tell(g,"Reduced motion on." if s.reduced_motion else "Reduced motion off.")
    }
    if rl.IsKeyPressed(.F5) {manual_save(g)}
    if rl.IsKeyPressed(.F6) {manual_snapshot(g)}
    if rl.IsKeyPressed(.F8) {backup_action(s)}
    if rl.IsKeyPressed(.F9) {s.backup_until=0;reload_progress(g);s.camera=fit_camera(g.player,g.player,1,s.overview)}
    if rl.IsKeyPressed(.F1) || pad_press(.MIDDLE_RIGHT) {quest_open_help(g);return}
    if rl.IsKeyPressed(.L) || pad_press(.MIDDLE_LEFT) {g.panel=.None if g.panel==.Ledger else .Ledger;return}
    if rl.IsKeyPressed(.I) || pad_press(.RIGHT_FACE_UP) {
        g.panel=.None if g.panel==.Inventory else .Inventory
        return
    }
    if rl.IsKeyPressed(.M) || pad_press(.RIGHT_FACE_LEFT) {
        if g.panel==.Map {g.panel=.None}
        else {quest_open_map(g)}
        return
    }
    if g.panel!=.None {
        if ui_back() {g.panel=.None;shop_reset();return}
        if g.panel==.Map || g.panel==.NPC {
            before:=log_probe(g)
            npc_panel_update(g)
            log_change(s,before,.Quest)
        }
        else if g.panel==.Inventory {inventory_update(s)}
        else if g.panel==.Ledger {journey_update(s)}
        else if g.panel==.Pause {pause_update(s)}
        else if g.panel==.Sleep_Check {
            before:=log_probe(g)
            sleep_review_update(g)
            log_change(s,before,.Farm)
        }
        else {
            before:=log_probe(g)
            shop_update(g)
            log_change(s,before,.Trade)
        }
        return
    }
    if ui_back() {g.panel=.Pause;s.pause_index=0;return}
    move_player(g,dt)
    world_step(g,dt)
    update_hotbar(g)
    if try_interaction(s) {s.fade=0.48;s.swapped=false}
}
update_hotbar :: proc(g:^Game) {
    for k,i in KEY_SLOTS {if rl.IsKeyPressed(k) {g.slot=i;g.tool_pin=.None}}
    wheel:=rl.GetMouseWheelMove()
    if wheel>0 || pad_press(.LEFT_TRIGGER_1) {g.slot=(g.slot+8)%9;g.tool_pin=.None}
    else if wheel<0 || pad_press(.RIGHT_TRIGGER_1) {g.slot=(g.slot+1)%9;g.tool_pin=.None}
}
try_interaction :: proc(s:^Session) -> bool {
    g:=&s.game
    if rl.IsKeyPressed(.E) || pad_press(.RIGHT_FACE_DOWN) {return apply_target(s,target_at(g,g.player))}
    if !rl.IsMouseButtonPressed(.LEFT) {return false}
    screen:=rl.GetMousePosition()
    if hud_consumes_click(g,screen) {return false}
    t,_,reachable:=inspect_world_pointer(g,s.camera,screen)
    if t.kind==.None {return false}
    if !reachable {
        tell(g,"Move closer before interacting.")
        return false
    }
    return apply_target(s,t)
}
apply_target :: proc(s:^Session,t:Target) -> bool {
    probe:=log_probe(&s.game)
    defer log_change(s,probe,.Farm)
    if t.kind!=.Plot {return interact(&s.game,t)}
    before:=s.game.plots
    swap:=interact(&s.game,t)
    fx_collect(s,before)
    return swap
}
target_reach :: proc(t:Target,point:rl.Vector2,area:Area) -> (rl.Vector2,f32) {
    switch t.kind {
    case .Gate: return (GATE_FARM if area==.Farm else GATE_TOWN),105
    case .Bed: return BED_POS,100
    case .Process: return PROCESS_POS,100
    case .Plot: return plot_pos(t.index),57
    case .Pen: return pen_pos(Beast(t.index)),108
    case .Stall: pos:=STALL_POS;return pos[t.index],105
    case .NPC: return point,92
    case .None: return point,0
    }
    return point,0
}
draw_frame :: proc(s:^Session) {
    rl.BeginDrawing()
    rl.ClearBackground({43,58,46,255})
    g:=&s.game
    render_world(g,s.camera,0 if s.reduced_motion else s.elapsed)
    fx_draw(s)
    render_hud(g,s.camera)
    draw_save_status(g)
    #partial switch g.panel {
    case .None:
    case .Inventory: draw_inventory(s)
    case .Ledger: draw_journey(s)
    case .Sleep_Check: sleep_review_draw(g)
    case .Pause: pause_draw(s)
    case .NPC,.Map: npc_panel_draw(g)
    case: shop_draw(g)
    }
    if s.fade>0 && !s.reduced_motion {
        alpha:=u8(clamp(1-abs(s.fade-0.24)/0.24,0,1)*255)
        rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{43,58,46,alpha})
    }
    if s.diagnostics {draw_diagnostics()}
    if s.photo_requested {s.photo_requested=false;save_player_photo(g)}
    rl.EndDrawing()
    free_all(context.temp_allocator)
}
manual_snapshot :: proc(g:^Game) {
    if g.demo_mode {tell(g,"Snapshot export is disabled in demo mode.");return}
    path,status:=export_save_snapshot(g,SAVE_FILE)
    if status==.OK {
        g.save_conflict_pending=false
        fmt.println("Snapshot exported:",path)
        delete(path)
        tell(g,"Snapshot exported. The primary save was not changed.")
    } else {tell(g,"Could not export snapshot. The primary save was not changed.")}
}









draw_diagnostics :: proc() {
    label:=fmt.ctprintf("FPS %d  |  frame %.1f ms",rl.GetFPS(),rl.GetFrameTime()*1000)
    w:=rl.MeasureText(label,15)
    x,y:=rl.GetScreenWidth()-w-40,rl.GetScreenHeight()-130
    rl.DrawRectangleRounded({f32(x),f32(y),f32(w+24),27},0.4,8,{43,58,46,230})
    rl.DrawText(label,x+12,y+5,15,{244,235,211,255})
}



print_help :: proc() {
    fmt.println("Cozy Hollow Farm",GAME_VERSION)
    fmt.println("Launch : cozy_farm.exe [--width=1280] [--height=720]")
    fmt.println("Demo   : cozy_farm.exe --demo (does not read or write progress)")
    fmt.println("Motion : cozy_farm.exe --reduced-motion (also toggle with F7)")
    fmt.println("View   : Esc pause, Z overview, F2 photo, F11 borderless. --no-gamepad disables controller.")
    fmt.println("Save   : F5 save | F6 export | F8 recover backup | F9 reload")
    fmt.println("Test   : python tools/qa.py (uses isolated saves and screenshot folders)")
}













save_after_exit :: proc(g:^Game) -> Save_Status {
    if g.demo_mode || (g.save_locked && !g.save_conflict_pending) {return .Protected}
    result:=Save_Status.Protected if g.save_locked else save_progress_guarded(g,SAVE_FILE,&g.save_token)
    if result==.Protected && g.save_token.known {
        current,read_status:=read_progress_signature(SAVE_FILE)
        if (read_status==.OK || read_status==.Missing) && current!=g.save_token {
            // Preserve unsaved gameplay separately, never overwrite the newer primary.
            path,export_status:=export_save_snapshot(g,SAVE_FILE)
            if export_status==.OK {
                fmt.println("Another session saved first. This session exported to:",path)
                delete(path)
            } else {fmt.println("Conflict copy could not be written. Primary left unchanged.")}
        }
    }
    if result!=.OK {fmt.println("Save not updated on exit:",SAVE_FILE)}
    return result
}





draw_save_status :: proc(g:^Game) {
    if g.panel!=.None {return}
    label:=save_status_label(g)
    color:=rl.Color{196,87,75,255} if g.save_locked else rl.Color{232,163,61,255}
    if label==nil {return}
    width:=f32(rl.MeasureText(label,15)+35)
    rl.DrawRectangleRounded({16,112,width,30},0.43,7,{43,58,46,239})
    rl.DrawCircle(28,127,4,color)
    rl.DrawText(label,39,120,15,{244,235,211,255})
}


save_status_label :: proc(g:^Game) -> cstring {
    if g.demo_mode {return "DEMO  |  progress not saved"}
    if g.save_locked {return "SAVE PROTECTED  |  F6 export / F9 reload"}
    return nil
}












