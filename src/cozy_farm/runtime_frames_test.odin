package cozy_farm_runtime

import "core:os"
import "core:fmt"
import rl "vendor:raylib"

RUNTIME_FRAMES_MARKER :: "qa-runtime-frame-synthetic.marker"
RUNTIME_FRAMES_OWNER :: "synthetic-runtime-frame-fixtures"

test_runtime_frames :: proc(o:Options) {
    test_runtime_capture_math()
    test_require(read_same_save_health(RUNTIME_FRAMES_MARKER,transmute([]byte)string(RUNTIME_FRAMES_OWNER)) &&
        profile_entry_status(SAVE_FILE,false)==.Missing && profile_entry_status(ROUND5_BACKUP,false)==.Missing &&
        profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==.Missing,
        "runtime-frames/requires an empty, explicitly designated synthetic QA location")
    init_screen(o,true)
    defer rl.CloseWindow()
    test_runtime_modal_timers()
    test_runtime_persistence_edges()
    test_runtime_replacement_atomic()
    test_presented_save_commands()
    test_capture_intent_lifetime()
    test_companion_publication_runtime()
    test_guarded_quit_runtime()
    test_runtime_capture_latch()
    test_runtime_studio_phase()
    test_runtime_hidden_poll()
    test_require(profile_entry_status(SAVE_FILE,false)==.Missing,"runtime-frames/runtime probe never created gameplay progress")
    fmt.println("QA_TEST_PASS")
}

test_runtime_capture_math :: proc() {
    test_require(photo_pixels_ok(4096,4096) && !photo_pixels_ok(4097,4096) &&
        photo_pixels_ok(5120,2880) && !photo_pixels_ok(max(i32),max(i32)) &&
        !photo_capture_bounds({3840,2160,7680,4320},false),
        "runtime-frames/image allocation budget caps both physical and logical 64-bit pixel counts")
    nominal:=Capture_Viewport{960,600,960,600}
    scaled:=Capture_Viewport{960,600,1440,900}
    test_require(photo_crop_plan(nominal,960,600)==Photo_Crop_Plan{0,0,960,600,true} &&
        photo_crop_plan(scaled,1440,900)==Photo_Crop_Plan{0,0,1440,900,true} &&
        photo_crop_plan(scaled,1500,938)==Photo_Crop_Plan{0,38,1440,900,true} &&
        !photo_crop_plan(scaled,1439,900).valid && !photo_crop_plan(scaled,1440,899).valid,
        "runtime-frames/physical DPI rectangle stays exact; padded bottom aligns and undersized buffers fail closed")
    state:Capture_Frame_State
    old_capture:=capture_stable_frame(&state,nominal,false,false)
    state.changed=true
    deferred_capture:=!capture_stable_frame(&state,scaled,false,false)
    state.changed=false
    test_require(old_capture && deferred_capture && capture_stable_frame(&state,scaled,false,false) &&
         !capture_stable_frame(&state,scaled,true,false) && !capture_stable_frame(&state,scaled,false,true),
        "runtime-frames/DPI/window layout has one settled drawable frame and rejects paused/minimized")
    test_require(frame_skip_minimized_scene(true,true) && !frame_skip_minimized_scene(true,false) &&
        !frame_skip_minimized_scene(false,true),"runtime-frames/minimized paint bypass is limited to paused, hidden windows")
    test_require(persistence_select({true,false,false,true},{})==.Conflict &&
         persistence_select({false,true,false,false},{false,false,true,false})==.Conflict &&
         persistence_select({false,false,true,false},{false,false,true,false})==.Restore &&
         persistence_select({},{false,false,true,false})==.None,
         "runtime-frames/conflicting persistence edges are refused and held-only input never repeats a command")
}

runtime_probe_session :: proc()->Session {
    g:=new_game();g.demo_mode=true
    return {game=g,camera=fit_camera(g.player,g.player,1),elapsed=3.25}
}

test_runtime_modal_timers :: proc() {
    s:=runtime_probe_session()
    s.game.panel=.Controls;s.game.notice_t=3.5
    s.fx[0]={.Harvested,plot_pos(0),1.1}
    before:=s.game
    step(&s,0.05,false,4)
    before.notice_t=0
    test_require(s.game==before && s.fx[0].life==0 && s.elapsed==3.25,
         "runtime-frames/paused Control panel expires toast and FX in real UI time without simulation")
    s.game.panel=.None
    s.backup_review={valid=true,wall_deadline=1}
    s.backup_until=99
    test_require(backup_recent(&s,0.9) && !backup_recent(&s,1) && !backup_recent(&s,999),
         "runtime-frames/F8 deadline expires by wall time even with stopped simulation time")
    qa_press_key(&s,.F4)
    test_require(s.game.panel==.Options && !s.backup_review.valid && s.backup_until==0,
         "runtime-frames/opening Options disarms pending exact-file restore review")
}

test_runtime_persistence_edges :: proc() {
    s:=runtime_probe_session();s.game.demo_mode=false
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.F5),0,0,0}})
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.F9),0,0,0}})
    qa_tick(&s,0.017)
    test_require(s.game.notice==save_ui_notice(.Persistence_Conflict,false) &&
        profile_entry_status(SAVE_FILE,false)==.Missing && !s.game.save_token.known,
        "runtime-frames/native F5 plus F9 does neither write nor reload")
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.F5),0,0,0}})
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.F9),0,0,0}})
    qa_tick(&s,0.017)
}

test_runtime_capture_latch :: proc() {
    s:=runtime_probe_session()
    draw_frame(&s)
    s.window_pause.blocked=true;s.photo_requested=true;s.studio.shot=true
    draw_frame(&s)
    test_require(!s.photo_requested && !s.studio.shot && profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==.Missing,
         "runtime-frames/paused capture is discarded with no screenshot directory")
    s.window_pause.blocked=false
    s.photo_requested=true
    step(&s,0.017,true)
    draw_frame(&s)
    test_require(s.photo_requested && profile_entry_status(PLAYER_PHOTO_DIRECTORY,true)==.Missing,
         "runtime-frames/a geometry-changing frame defers a queued photo")
    step(&s,0.017);draw_frame(&s);draw_frame(&s)
    photos,err:=os.glob("screenshots/*.png")
    defer round5_drop_archive_names(photos)
    test_require(err==nil && len(photos)==1 && !s.photo_requested,
         "runtime-frames/the subsequent settled native frame consumes queued capture exactly once")
}

test_runtime_studio_phase :: proc() {
    s:=runtime_probe_session();g:=&s.game;g.area=.Town;g.player=FOUNTAIN_POS+{0,85};g.clock=220
    s.camera=fit_camera(g.player,g.player,1)
    studio_begin(&s)
    s.studio.sky=.Rain
    s.studio.light=2
    before:=g^
    actor:=npc_position(g,0)
    loft:=animal_shelter_amount(g)
    test_require(studio_light_clock(g,&s.studio)!=g.clock && npc_position(g,0)==actor &&
        animal_shelter_amount(g)==loft && g^==before,"runtime-frames/light preview reads from a separate scene clock")
    s.studio.overlay=false
    qa_render_panel(&s,"runtime-rain-a.png")
    s.studio.weather_elapsed+=0.4
    qa_render_panel(&s,"runtime-rain-b.png")
    test_require(!scenery_png_equal("runtime-rain-a.png","runtime-rain-b.png"),
        "runtime-frames/motion-on rain moves in a frozen world")
    s.studio.sky=.Flurries;s.reduced_motion=true
    qa_render_panel(&s,"runtime-flurries-still-a.png")
    s.studio.weather_elapsed+=0.4
    qa_render_panel(&s,"runtime-flurries-still-b.png")
    test_require(scenery_png_equal("runtime-flurries-still-a.png","runtime-flurries-still-b.png") &&
         g^==before && s.elapsed==3.25 && studio_weather_tick(4,0.5,true)==4 &&
         studio_weather_tick(4,0.5,false)==4.5,
         "runtime-frames/reduced-motion weather is pixel still; dedicated phase stays out of gameplay")
    parity:=true
    for p,i in weather_particle_seeds()^ {parity=parity && p==weather_seed_generate(i)}
    test_require(parity,"runtime-frames/reused rain/snow seeds preserve all 54 original deterministic samples")
}


// Hidden-window QA only on the isolated Windows test desktop. Some non-Windows
// providers do not expose minimize events; verify the branch independently above.
test_runtime_hidden_poll :: proc() {
    s:=runtime_probe_session();before:=s.game
    rl.MinimizeWindow()
    fallback:=Frame_Pacer{period=FRAME_PACER_IDLE_PERIOD}
    for _ in 0..<8 {
        frame_pacer_poll_hidden(&fallback)
        if rl.IsWindowMinimized() {break}
    }
    observed_hidden:=rl.IsWindowMinimized()
    rl.RestoreWindow()
    for _ in 0..<8 {
        frame_pacer_poll_hidden(&fallback)
        if !rl.IsWindowMinimized() {break}
    }
    if observed_hidden {
        test_require(s.game==before && s.elapsed==3.25 && frame_skip_minimized_scene(true,observed_hidden),
            "runtime-frames/native minimized event runs polling without advancing world or drawing scenes")
        if rl.IsWindowMinimized() {
            fmt.println("NOTE runtime-frames noninteractive desktop did not deliver a real restore event")
        } else {
            fmt.println("NOTE runtime-frames native window restore event observed")
        }
    } else {
        fmt.println("NOTE runtime-frames host did not expose a synthetic minimize event")
    }
}
