package cozy_farm_runtime

import rl "vendor:raylib"
import "core:fmt"

KEY_SLOTS :: [9]rl.KeyboardKey{.ONE,.TWO,.THREE,.FOUR,.FIVE,.SIX,.SEVEN,.EIGHT,.NINE}
Session :: struct {game:Game, camera:rl.Camera2D, elapsed:f32, fade:f32, swapped:bool, backup_until:f32, backup_review:Backup_Review, fx:[24]Plot_Fx, fx_head:int, pen_fx:[Beast]Pen_Fx, bag_focus:Item, bag_bind_slot:int, reduced_motion:bool, diagnostics:bool,journey:Journey_Log,overview:bool,photo_requested:bool,pause_index:int,quit_requested:bool,quit_handled:In_Game_Quit,vi_page:int,calendar_index:int,save_health:Save_Health_Summary,save_health_checked:bool,options_index:int,settings_token:Progress_Stamp,settings_state:Save_Status,settings_saved:bool,compost_index,compost_dish:int,compost_leftovers:bool,pantry_index,pantry_batches:int,pantry_withdraw_review:Pantry_Withdraw_Plan,studio:Studio_State,order_armed,order_breakfast,order_specialty,order_pay_mix:bool,walk_line:bool,walk_path:Walk_Route,walk_cooldown:f32,walk_pin:Quest_Waypoint,walk_area:Area,walk_origin,walk_goal:rl.Vector2,chest_filter:Storage_Filter,chest_index,chest_qty,chest_exact:int,chest_deposit,chest_source_only:bool,focus_active:bool,focus_index:int,focus_last:Target,care_index:int,practice_enabled:bool,practice_index:int,control_index:int,window_pause:Window_Pause_State,save_review_open:bool,real_frame_dt,real_frame_average:f32,pacer_native,pacer_idle:bool,outlook_item:Item,outlook_lot_mode:Market_Outlook_Lot_Mode,chest_review:Chest_Review_State,bag_query:Bag_Search_Input,bag_search_index:int,vi_large:bool,vi_chunk:int,journal_yesterday:bool,land_target:int,option_ui:Options_UI_State,field_draft:Field_Draft,capture:Capture_Frame_State,town_errand:Town_Errand,town_welcomed:bool,launch_notice:Launch_Window_Notice,commit_ui:Commit_Modal_State,presented_npcs:Presented_NPCs,save_health_from_profile:bool,field_prep:Field_Prep,rehome:Animal_Rehome_State,chores:Farm_Chores,presented_hud:Presented_HUD,festival_visit:Festival_Visit,practice:Practice_UI,hotbar_scroll:Hotbar_Scroll,tool_audio:Tool_Audio,guide_pause_source:Panel,town_bench_pointer:int,town_corners:Town_Corner_State,pause_window_notice:f32,local_object_art:Local_Object_Art,festival_greet:Festival_Greet,town_corner_focus:Town_Corner,town_corner_pointer:int}

init_screen :: proc(options:Options,qa:=false,qa_hidden:=false)->(notice:Launch_Window_Notice) {
    if qa {
        flags:=rl.ConfigFlags{.WINDOW_UNDECORATED,.WINDOW_ALWAYS_RUN}
        if qa_hidden {flags|={.WINDOW_HIDDEN,.WINDOW_UNFOCUSED}}
        rl.SetConfigFlags(flags)
    }
    else {rl.SetConfigFlags({.WINDOW_RESIZABLE})}
    rl.InitWindow(options.w,options.h,"Cozy Hollow Farm")
    if !rl.IsWindowReady() {return}
    if qa {if !qa_hidden {rl.SetWindowPosition(0,0)}}
    else {
        notice=launch_window_measure(options)
        rl.SetWindowMinSize(960,600)
        rl.SetTargetFPS(60)
    }
    rl.SetExitKey(.KEY_NULL)
    return
}
launch_session :: proc(options:Options)->(s:Session) {
    s=Session{game=new_game(),reduced_motion=options.reduced_motion}
    s.game.demo_mode=options.demo_mode || options.practice
    s.game.save_profile=options.profile_name
    s.practice_enabled=options.practice
    if s.practice_enabled {practice_open(&s);s.game.save_profile=""}
    if !s.game.demo_mode {load_session_options(&s,options.reduced_motion)}
    s.game.vi_ui=launch_language_vietnamese(options.language,s.game.vi_ui)
    if s.game.demo_mode {
        tell(&s.game,"Chơi thử: không đọc hay ghi bản lưu." if s.game.vi_ui else
            "Demo mode: no progress file will be read or written.")
    } else {reload_progress(&s.game)}
    return
}
run_game :: proc(options:Options,started:^bool=nil) -> Save_Status {
    if started!=nil {started^=false}
    pad_enabled=!options.no_gamepad
    notice:=init_screen(options,options.qa_frames>0)
    if !rl.IsWindowReady() {launch_graphics_unavailable(options.language);return .IO_Error}
    defer rl.CloseWindow()
    if !launch_wait_drawable() {launch_graphics_unavailable(options.language);return .IO_Error}
    // Normal QA exports can pass a developer executable beside private art;
    // keep those replays on public fallback unless the explicit art probe is used.
    object_art:Local_Object_Art
    if options.qa_frames==0 {
        _=player_character_assets_open()
        trees:=scenery_tree_assets_open()
        _=terrain_ground_assets_open()
        _=farm_crop_assets_open()
        crops:=int(farm_crop_asset_ready(.Wheat))+int(farm_crop_asset_ready(.Berry))
        chicken:=farm_chicken_assets_open()
        livestock:=farm_livestock_assets_open()
        _=farm_bee_assets_open()
        _=farm_feed_trough_assets_open()
        _=farm_care_hay_assets_open()
        _=workshop_bake_assets_open()
        _=farm_care_nest_assets_open()
        rain_impact_assets_open()
        seasonal_flowers_assets_open()
        town_bench_assets_open()
        structures:=farm_structure_assets_open()
        icons:=item_icon_assets_open()
        stalls:=town_stall_assets_open()
        fountain:=town_fountain_object_assets_open()
        planters:=town_planter_assets_open()
        signs:=town_sign_assets_open()
        lanterns:=town_lantern_assets_open()
        _=festival_bunting_assets_open()
        _=town_picnic_assets_open()
        object_art=local_object_art_snapshot(trees,chicken,town_bench_atlas.texture.id!=0)
        local_object_art_extend(&object_art,structures,crops,int(icons),
            int(stalls)+int(fountain)+int(planters)+int(signs)+int(lanterns),livestock)
    }
    defer farm_structure_assets_close()
    defer item_icon_assets_close()
    defer town_lantern_assets_close()
    defer festival_bunting_assets_close()
    defer town_picnic_assets_close()
    defer town_sign_assets_close()
    defer town_planter_assets_close()
    defer town_fountain_object_assets_close()
    defer town_stall_assets_close()
    defer town_bench_assets_close()
    defer seasonal_flowers_assets_close()
    defer rain_impact_assets_close()
    defer farm_crop_assets_close()
    defer farm_chicken_assets_close()
    defer farm_livestock_assets_close()
    defer farm_bee_assets_close()
    defer farm_feed_trough_assets_close()
    defer farm_care_hay_assets_close()
    defer workshop_bake_assets_close()
    defer farm_care_nest_assets_close()
    defer terrain_ground_assets_close()
    defer scenery_tree_assets_close()
    defer player_character_assets_close()
    if started!=nil {started^=true}
    s:=launch_session(options)
    s.local_object_art=object_art
    s.tool_audio.live_allowed=options.qa_frames==0
    defer tool_audio_close(&s.tool_audio)
    s.launch_notice=notice
    launch_window_notice_log(notice,s.game.vi_ui)
    if options.qa_frames==0 {npc_character_assets_open()}
    defer npc_character_assets_close()
    s.window_pause.focused=rl.IsWindowFocused()
    s.camera=fit_camera(s.game.player,s.game.player,1,s.overview)
    pacer:=frame_pacer_open(options.qa_frames==0)
    defer frame_pacer_close(&pacer)
    frame:=0
    draw_stamp:Frame_Viewport_Stamp
    for !rl.WindowShouldClose() && !s.quit_requested {
        if options.qa_frames>0 && frame>=options.qa_frames {break}
        focused:=true
        if options.qa_frames==0 {focused=rl.IsWindowFocused() && !rl.IsWindowMinimized()}
        frame_pacer_set_idle(&pacer,frame_pacer_idle_requested(focused,!options.keep_unfocused,options.qa_frames>0))
        real_dt:=frame_pacer_frame(&pacer)
        s.pacer_native=pacer.native
        s.pacer_idle=pacer.idle
        if real_dt>0 {
            s.real_frame_dt=real_dt
            s.real_frame_average=real_dt if s.real_frame_average<=0 else 0.91*s.real_frame_average+0.09*real_dt
        }
        input_view:=capture_current_viewport()
        minimized:=rl.IsWindowMinimized()
        if !frame_viewport_drawable(input_view,minimized) {
            if options.qa_frames==0 && !options.keep_unfocused && !focused {
                _=window_pause_guard(&s,true,false,false)
            }
            frame_invalidate_drawable(&s,&draw_stamp)
            frame_pacer_poll_hidden(&pacer)
            continue
        }
        if options.qa_frames==0 && !options.keep_unfocused {
            if focused && s.window_pause.blocked {controller_begin()}
            resume:=focused && s.window_pause.blocked && window_pause_accept(&s)
            if !window_pause_guard(&s,true,focused,resume) {
                // Responsively repaint the overlay at this exact viewport,
                // without advancing the scene or taking a screenshot.
                frame_present(&s,&draw_stamp,input_view,0)
                frame_pacer_finish(&pacer)
                continue
            }
        }
        if options.qa_frames>0 {qa_exit_inputs(frame)}
        dt:=1.0/60.0 if options.qa_frames>0 else min(real_dt,0.1)
        step(&s,dt,frame_pointer_layout_changed(&draw_stamp,input_view),real_dt)
        if s.quit_requested {break}
        // F11 may change the native viewport during step. Bind the next
        // pointer edge to what is actually painted, before EndDrawing polls.
        view:=capture_current_viewport()
        if !frame_viewport_drawable(view,rl.IsWindowMinimized()) {
            frame_invalidate_drawable(&s,&draw_stamp)
            frame_pacer_poll_hidden(&pacer)
            continue
        }
        frame_present(&s,&draw_stamp,view,dt)
        frame_pacer_finish(&pacer)
        frame+=1
    }
    return finish_game_exit(&s)
}
reload_progress :: proc(g:^Game) -> (replaced:bool) {
    if g.demo_mode {save_ui_tell(g,.Load_Demo);return}
    profile_check:=check_profile_read(g)
    if profile_check!=.OK && profile_check!=.Missing {
        g.save_locked=true
        save_ui_tell(g,.Load_Path_Unsafe)
        return
    }
    status:=load_progress_guarded(g,profile_save_path(g),&g.save_token)
    if status==.OK {g.save_locked=false;g.save_conflict_pending=false;g.last_protected_export={};g.panel=.None;g.npc_selected=-1;g.tool_pin=.None;g.guide={};save_ui_tell(g,.Reload_Succeeded);return true}
    if status==.Missing {
        preview:=new_game()
        backup:=load_backup(&preview,profile_save_path(g))
        g.save_locked=backup==.OK || backup==.Unsupported_Version || backup==.IO_Error
        if backup==.OK {save_ui_tell(g,.Reload_Missing_Backup)}
        else if g.save_locked {save_ui_tell(g,.Reload_Missing_Protected)}
        else if backup==.Invalid {save_ui_tell(g,.Reload_Missing_Invalid_Backup)}
        else {save_ui_tell(g,.Reload_Missing)}
        return
    }
    g.save_locked=true
    outcome:=Save_UI_Notice.Reload_IO
    if status==.Unsupported_Version {outcome=.Reload_Unsupported}
    else if status==.Invalid {outcome=.Reload_Invalid}
    save_ui_tell(g,outcome)
    return
}
manual_save :: proc(g:^Game) -> Save_UI_Notice {
    outcome:=Save_UI_Notice.Save_Failed
    if g.demo_mode {outcome=.Save_Demo}
    else if g.save_locked {outcome=.Save_Locked}
    else {
        result:=save_current_profile(g)
        if result==.OK {outcome=.Save_Succeeded}
        else if result==.Protected {
            g.save_locked=true
            g.save_conflict_pending=progress_has_conflict(g)
            outcome=.Save_Conflict if g.save_conflict_pending else .Save_Protected
        }
        else if result==.Busy {outcome=.Save_Busy}
    }
    save_ui_tell(g,outcome)
    return outcome
}
step :: proc(s:^Session,dt:f32,viewport_changed:=false,ui_dt:=f32(-1)) {
    g:=&s.game
    s.capture.changed=viewport_changed
    transient_frame(s,dt if ui_dt<0 else ui_dt)
    save_feedback_preview_reconcile(s)
    defer farm_chores_prune(s)
    previous_panel,was_studio,was_focus:=g.panel,s.studio.active,s.focus_active
    prior_area:=g.area
    pause_guide_prune(s)
    defer pause_guide_prune(s)
    defer {
        if g.panel!=.None || g.area!=prior_area || s.studio.active || s.focus_active {s.hotbar_scroll={}}
    }
    pending_photo,photo_area,photo_player,photo_overview:=s.photo_requested,g.area,g.player,s.overview
    fresh_photo:=false
    defer {
        if pending_photo && !fresh_photo && (previous_panel!=g.panel || was_studio!=s.studio.active ||
            was_focus!=s.focus_active || photo_area!=g.area || photo_player!=g.player || photo_overview!=s.overview) {
            s.photo_requested=false
        }
        if (previous_panel==.Pause || previous_panel==.Sleep_Check || g.panel==.Pause || g.panel==.Sleep_Check) && previous_panel!=g.panel {s.commit_ui={}}
        if previous_panel==.Orders && previous_panel!=g.panel {s.order_pay_mix=false}
        if previous_panel==.Compost && previous_panel!=g.panel {s.compost_leftovers=false}
        if previous_panel==.Market && previous_panel!=g.panel {trade_view.buyback={}}
        if previous_panel!=g.panel {s.pantry_withdraw_review={}}
        if s.backup_review.valid && (previous_panel!=g.panel ||
            was_studio!=s.studio.active || was_focus!=s.focus_active) {backup_disarm(s)}
    }
    controller_begin()
    old_pointer_guard:=frame_pointer_guard
    frame_pointer_guard=viewport_changed
    defer {frame_pointer_guard=old_pointer_guard}
    if launch_window_notice_input(&s.launch_notice,g.vi_ui) {return}
    if s.studio.active {s.practice.offer={};s.practice.offer_pointer=0;studio_step(s,dt);return}
    if g.panel==.Town_Bench {town_bench_input(s,viewport_changed);return}
    if g.panel==.Pause && s.commit_ui.notices_open {
        if rl.IsKeyPressed(.F11) {_=capture_window_toggle(s);s.commit_ui.pointer=0;return}
        recent_notices_input(s,viewport_changed)
        return
    }
    if g.panel==.Practice {
        // Stay modal: unrelated shortcuts cannot steal a pending lesson confirmation.
        if rl.IsKeyPressed(.F11) {
            _=capture_window_toggle(s)
            s.practice.pointer=0
            return
        }
        practice_update(s,viewport_changed)
        return
    }
    if g.panel!=.None || viewport_changed {s.practice.offer_pointer=0}
    if save_feedback_health_input(s,viewport_changed) {return}
    if s.rehome.open {
        if g.panel==.Animal_Care {
            care_rehome_update(s,viewport_changed)
            return
        }
        s.rehome={}
    }
    if care_rehome_entry(s) {return}
    if read_panel_dismiss_handle(s) {return}
    if g.panel==.Field_Draft {field_draft_input(s);return}
    if g.panel==.Field_Prep {field_prep_input(s);return}
    if field_prep_try_open(s) {return}
    if field_draft_calendar_entry(s) {return}
    if g.panel==.Town_Corners {town_corner_panel_input(s,viewport_changed);return}
    if town_corner_entry(s) {return}
    if g.panel==.Town_Errand {town_errand_update(s);return}
    if town_errand_entry(s) {return}
    if farm_chores_map_input(s) {return}
    if g.panel==.Land_Plan {land_plan_update(s);return}
    if land_plan_entry(s) {return}
    if g.panel==.Farm_Chores {farm_chores_input(s);return}
    if farm_chores_entry(s) {return}
    if g.panel==.Ledger_Summary {
        if ui_back() || rl.IsKeyPressed(.T) || rl.IsKeyPressed(.L) || pad_press(.RIGHT_TRIGGER_1) {journal_summary_close(s)}
        else {journal_summary_update(s)}
        return
    }
    if g.panel==.Ledger && (rl.IsKeyPressed(.T) || pad_press(.RIGHT_TRIGGER_1) ||
       (frame_mouse_pressed(.LEFT) && rl.CheckCollisionPointRec(rl.GetMousePosition(),journal_summary_chip(log_panel_rect())))) {journal_summary_open(s);return}
    if g.panel==.Bag_Search {
        if ui_back() {bag_search_close(s)} else {bag_search_update(s)}
        return
    }
    if g.panel==.Inventory && (rl.IsKeyPressed(.F) || (pad_hold(.LEFT_TRIGGER_1) && pad_press(.RIGHT_FACE_LEFT)) ||
        (frame_mouse_pressed(.LEFT) && rl.CheckCollisionPointRec(rl.GetMousePosition(),bag_search_chip(bag_rect())))) {bag_search_open(s);return}
    if g.panel==.Market_Outlook {
        if ui_back() || rl.IsKeyPressed(.TAB) || pad_press(.RIGHT_TRIGGER_1) {market_outlook_close(s)} else {market_outlook_update(s)}
        return
    }
    if g.panel==.Market && (rl.IsKeyPressed(.TAB) || pad_press(.RIGHT_TRIGGER_1) ||
        (frame_mouse_pressed(.LEFT) && rl.CheckCollisionPointRec(rl.GetMousePosition(),market_outlook_chip(trade_rect())))) {market_outlook_open(s);return}
    if g.panel==.Save_Health {save_health_update(s);return}
    if g.panel==.Controls {
        if rl.IsKeyPressed(.F) || ui_back() {g.panel=.None} else {controls_update(s)}
        return
    }
    if g.panel==.Options {
        if rl.IsKeyPressed(.F4) || ui_back() {options_close(s)}
        else {options_update(s)}
        return
    }
    if s.fade<=0 && g.panel==.None && !s.focus_active && (rl.IsKeyPressed(.F) || (pad_hold(.RIGHT_TRIGGER_1) && pad_press(.RIGHT_FACE_RIGHT))) {g.panel=.Controls;return}
    if s.focus_active {
        if focus_tick(s) {begin_area_transition(s)}
        return
    }
    if s.fade<=0 && g.panel==.None && (rl.IsKeyPressed(.TAB) || (pad_hold(.LEFT_TRIGGER_1) && pad_press(.RIGHT_FACE_DOWN))) {
        focus_select(s,-1 if shift_held() else 1)
        if !s.focus_active {tell(g,"Nothing in reach. Move closer to choose a target.")}
        return
    }
    if read_panel_world_pad(s) {return}
    if s.fade<=0 && g.panel==.None && rl.IsKeyPressed(.O) {studio_begin(s);return}
    s.elapsed+=dt
    g.is_walking=false
    if s.fade>0 {
        s.fade=max(0,s.fade-dt)
        if s.fade<=0.24 && !s.swapped {perform_area_transition(s)}
        return
    }
    if panel_pin_handle(s) {return}
    if rl.IsKeyPressed(.F2) {s.photo_requested=true;fresh_photo=true}
    fullscreen:=false
    normal_map:=g.panel==.Map && !g.guide.show_help && !g.guide.show_roadmap
    zoom_toggle:=rl.IsKeyPressed(.Z) || (!normal_map && pad_press(.RIGHT_THUMB))
    if rl.IsKeyPressed(.F11) {
        fullscreen=capture_window_toggle(s)
        if fullscreen {
            frame_pointer_guard=true
            if !frame_viewport_drawable(capture_current_viewport(),rl.IsWindowMinimized()) {return}
        }
    }
    if zoom_toggle {s.overview=!s.overview}
    if rl.IsKeyPressed(.F3) {s.diagnostics=!s.diagnostics}
    if rl.IsKeyPressed(.F7) {
        s.reduced_motion=!s.reduced_motion
        tell(g,"Reduced motion on." if s.reduced_motion else "Reduced motion off.")
    }
    persistence:=persistence_frame()
    commit_panel:=previous_panel==.Pause || previous_panel==.Sleep_Check
    if commit_panel && (persistence!=.None || viewport_changed || fullscreen || zoom_toggle) {commit_cancel_intent(s)}
    switch persistence {
    case .None:
    case .Conflict: backup_disarm(s);save_ui_tell(g,.Persistence_Conflict);return
    case .Save:
        backup_disarm(s)
        outcome:=manual_save(g)
        if previous_panel==.Pause {
            s.commit_ui.receipt=outcome
            s.commit_ui.receipt_visible=true
        }
        return
    case .Export:
        backup_disarm(s)
        manual_snapshot(g)
        return
    case .Restore:
        restored:=backup_action(s)
        s.walk_path={};s.walk_pin=.None
        if restored {s.chores.marker={};clear_presented_world(s);return}
    case .Reload:
        backup_disarm(s)
        reloaded:=reload_progress(g)
        s.camera=fit_camera(g.player,g.player,1,s.overview)
        s.walk_path={};s.walk_pin=.None
        if reloaded {s.chores.marker={};progress_replacement_frame(s);return}
    }
    if commit_panel && persistence!=.None {return}
    if rl.IsKeyPressed(.F4) {options_open(s,g.panel==.Pause);return}
    if rl.IsKeyPressed(.K) {if g.panel==.Compost {g.panel=.None} else if near_compost(g) {g.panel=.Compost} else {tell(g,"Compost is available beside the farm workshop.")};return}
    if (rl.IsKeyPressed(.G) || (g.panel==.None && pad_hold(.LEFT_TRIGGER_1) && pad_press(.RIGHT_FACE_UP))) && (g.panel==.None || g.panel==.Orders) {g.panel=.None if g.panel==.Orders else .Orders;s.order_armed=false;return}
    if rl.IsKeyPressed(.U) || (g.panel==.None && pad_hold(.LEFT_TRIGGER_1) && pad_press(.RIGHT_TRIGGER_1)) {if g.panel==.Festival {g.panel=.None} else if g.panel==.None {g.panel=.Festival};return}
    if rl.IsKeyPressed(.V) && (g.panel==.None || g.panel==.Guide_VI) {
        if g.panel==.Guide_VI {if !pause_guide_return(s) {g.panel=.None}}
        else {g.panel=.Guide_VI}
        return
    }
    if rl.IsKeyPressed(.F10) {g.panel=.None if g.panel==.Farm_Profile else .Farm_Profile;return}
    if rl.IsKeyPressed(.J) {g.panel=.None if g.panel==.Pantry else .Pantry;return}
    if rl.IsKeyPressed(.C) && g.panel!=.Map {g.panel=.None if g.panel==.Calendar else .Calendar;return}
    if rl.IsKeyPressed(.F12) {if g.panel==.Save_Health {g.panel=.None} else {show_save_health(s)};return}
    if rl.IsKeyPressed(.F1) || pad_press(.MIDDLE_RIGHT) {
        if g.panel==.Pause {pause_guide_open(s,false)}
        else {quest_open_help(g)}
        return
    }
    if rl.IsKeyPressed(.L) || pad_press(.MIDDLE_LEFT) {g.panel=.None if g.panel==.Ledger else .Ledger;return}
    if practice_available(s) && g.panel==.None && (rl.IsKeyPressed(.P) || (pad_hold(.RIGHT_TRIGGER_1) && pad_press(.RIGHT_FACE_DOWN))) {
        practice_open(s)
        s.practice.device=.Keyboard if rl.IsKeyPressed(.P) else .Pad
        return
    }
    if (rl.IsKeyPressed(.Y) || (g.panel==.None && pad_hold(.RIGHT_TRIGGER_1) && pad_press(.RIGHT_FACE_UP))) && (g.panel==.None || g.panel==.Animal_Care) {g.panel=.None if g.panel==.Animal_Care else .Animal_Care;return}
    if rl.IsKeyPressed(.I) || pad_press(.RIGHT_FACE_UP) {
        g.panel=.None if g.panel==.Inventory else .Inventory
        s.bag_bind_slot=0
        return
    }
    if rl.IsKeyPressed(.B) && g.panel==.Chest {g.panel=.None;s.chest_review={};return}
    if g.panel==.None && (rl.IsKeyPressed(.B) || (pad_hold(.LEFT_TRIGGER_1) && pad_press(.RIGHT_FACE_RIGHT))) {chest_open(s);return}
    if (g.panel==.None) && (rl.IsKeyPressed(.N) || (pad_hold(.LEFT_TRIGGER_1) && pad_press(.RIGHT_FACE_LEFT))) {route_toggle(s);return}
    if rl.IsKeyPressed(.M) || pad_press(.RIGHT_FACE_LEFT) {
        if g.panel==.Map {if !pause_guide_return(s) {g.panel=.None}}
        else {quest_open_map(g)}
        return
    }
    if g.panel==.Pause {pause_update(s,viewport_changed || fullscreen || zoom_toggle);return}
    if g.panel!=.None {
        if ui_back() {
            if pause_guide_return(s) {return}
            was:=g.panel
            g.panel=.None;s.order_armed=false;s.chest_review={};shop_reset()
            practice_neighbor_finish(s,was)
            return
        }
        if g.panel==.Map || g.panel==.NPC {
            before:=log_probe(g)
            was:=g.panel
            from_pause:=pause_guide_active(s)
            original_route,original_pin:=g.guide.roadmap_pin,g.guide.pin
            if !festival_greet_input(s,viewport_changed || fullscreen || zoom_toggle) {npc_panel_update(g)}
            if from_pause {
                if g.panel==.None {_=pause_guide_return(s)}
                else if original_route!=g.guide.roadmap_pin || original_pin!=g.guide.pin {s.guide_pause_source=.None}
            }
            log_change(s,before,.Quest)
            practice_neighbor_finish(s,was)
        }
        else if g.panel==.Inventory {inventory_update(s)}
        else if g.panel==.Ledger {journey_update(s)}
        else if g.panel==.Calendar {calendar_update(s)}
        else if g.panel==.Save_Health {}
        else if g.panel==.Pantry {pantry_panel_update(s)}
        else if g.panel==.Farm_Profile {profile_panel_update(s)}
        else if g.panel==.Festival {festival_board_input(s)}
        else if g.panel==.Orders {order_update(s)}
        else if g.panel==.Chest {
            before:=log_probe(g)
            chest_update(s)
            log_change(s,before,.Farm)
        }
        else if g.panel==.Animal_Care {care_update(s)}
        else if g.panel==.Guide_VI {vi_guide_update(s)}
        else if g.panel==.Compost {before:=log_probe(g);compost_panel_update(s);log_change(s,before,.Farm)}
        else if g.panel==.Sleep_Check {
            before:=log_probe(g)
            sleep_review_update(s,viewport_changed || fullscreen || zoom_toggle)
            if g.day!=before.day {fx_reset(s)}
            log_change(s,before,.Farm)
        }
        else {
            before:=log_probe(g)
            receipt:=shop_update(g)
            log_change(s,before,.Trade)
            if receipt.sponsor_units>0 {log_courier_delivery(s,{item=receipt.item,amount=receipt.sponsor_units})}
            log_stock_arrival(s,receipt)
        }
        return
    }
    if ui_back() {g.panel=.Pause;s.pause_index=0;return}

    geometry_changed:=viewport_changed || fullscreen || zoom_toggle
    if practice_world_offer(s,geometry_changed) {return}
    if town_bench_open_input(s,geometry_changed) {return}
    confirmation:=prepare_farm_pointer(s,geometry_changed)
    walk_start:=g.player
    move_player(g,dt)
    _=town_corner_arrive(s,walk_start)
    world_step(g,dt)
    town_stroll_tick(g)
    favor_track_sync(g)
    route_refresh(s,dt)
    // A frame that changed tools is selection only. A fresh action can use it next.
    if update_hotbar(s) {tool_audio_for_selection(s);return}
    if try_interaction(s,geometry_changed,confirmation) {begin_area_transition(s)}
}
update_hotbar :: proc(s:^Session)->bool {
    g:=&s.game
    direct:=-1
    for k,i in KEY_SLOTS {if rl.IsKeyPressed(k) {direct=i}}
    slot,selected:=hotbar_scroll_plan(&s.hotbar_scroll,g.slot,direct,rl.GetMouseWheelMove(),
        pad_press(.LEFT_TRIGGER_1),pad_press(.RIGHT_TRIGGER_1))
    return selected && hotbar_select_slot(g,slot)
}
try_interaction :: proc(s:^Session,geometry_changed:=false,confirmation:=Farm_Pointer_Intent{}) -> bool {
    g:=&s.game
    // A real click on a shown slot is also selection-only, even beside an E/A edge.
    if !geometry_changed && frame_mouse_pressed(.LEFT) {
        slot:=hud_hotbar_slot_at(rl.GetMousePosition(),f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
        if slot>=0 {
            if hotbar_select_slot(g,slot) {tool_audio_for_selection(s)}
            return false
        }
    }
    if rl.IsKeyPressed(.E) || pad_press(.RIGHT_FACE_DOWN) {return apply_target(s,target_at(g,g.player))}
    // Absolute clicks refer to the last displayed geometry. Never apply them to a new view.
    if !frame_mouse_pressed(.LEFT) || geometry_changed {return false}
    screen:=rl.GetMousePosition()
    shown_notice:=presented_notice(s)
    if hud_consumes_click(g,screen,shown_notice) || presented_chore_hit(s,screen) {return false}
    shown:=presented_npc_points(&s.presented_npcs,g)
    t,_,reachable:=inspect_world_pointer(g,s.camera,screen,shown,shown_notice)
    if t.kind==.None {return false}
    if !reachable {
        tell(g,"Move closer before interacting.")
        return false
    }
    if confirmation.target.kind!=.None && confirmation!=farm_pointer_intent(g,t) {
        tell(g,world_pointer_action_changed(g.vi_ui))
        return false
    }
    return apply_target(s,t)
}
apply_target :: proc(s:^Session,t:Target,single:=false) -> bool {
    probe:=log_probe(&s.game)
    defer log_change(s,probe,.Farm)
    defer {if s.game.day!=probe.day {fx_reset(s)}}
    if t.kind==.Pen {
        b:=Beast(t.index)
        if !care_beast_valid(b) {return false}
        before:=s.game.inv
        if single {farm_animals(&s.game,b,selected_item(&s.game),false)}
        else {_=interact(&s.game,t)}
        pen_fx_record(s,b,before)
        return false
    }
    if t.kind!=.Plot {return interact(&s.game,t)}
    before:=s.game.plots
    swap:=false
    if single {farm_plot(&s.game,t.index,selected_item(&s.game),false)} else {swap=interact(&s.game,t)}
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
    case .Festival_Board: return FESTIVAL_PLAZA_POINT,FESTIVAL_BULLETIN_REACH
    case .None: return point,0
    }
    return point,0
}
draw_frame :: proc(s:^Session,legacy_render:bool=false) {
    ready_to_capture:=capture_draw_ready(s)
    save_feedback_preview_reconcile(s)
    if s.studio.active {s.presented_npcs={};s.presented_hud={};studio_render(s,ready_to_capture);return}
    rl.BeginDrawing()
    rl.ClearBackground({43,58,46,255})
    g:=&s.game
    line:=&s.walk_path if s.walk_line && g.panel==.None && s.fade<=0 else nil
    cached:Render_Frame_Pointer
    hint:^Render_Frame_Pointer
    measured:HUD_Frame_Notice
    notice:^HUD_Frame_Notice
    if !legacy_render {
        hint=&cached
        measured=hud_frame_notice_layout(g,f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()))
        notice=&measured
    }
    shown_rect:=&measured.rect if notice!=nil else nil
    chore_marker:=s.chores.marker if g.panel==.None && s.fade<=0 && !s.focus_active else Farm_Chore_Marker{}
    render_world(g,s.camera,0 if s.reduced_motion else s.elapsed,walk=line,precision=s.focus_active,
                 pointer_hint=hint,legacy_animals=legacy_render,chore_marker=chore_marker,notice=shown_rect)
    fx_draw(s)
    pen_fx_draw(s)
    render_hud(g,s.camera,s.focus_active,pointer_hint=hint,notice=notice)
    walk_route_eta_draw(s)
    rain_road_hint_draw(s)
    s.presented_npcs=record_presented_npcs(s)
    chore_hint:=farm_chores_draw_bearing(s,chore_marker)
    s.presented_hud=record_presented_hud(s,chore_hint,farm_chores_world_mark(g,chore_marker,s.camera),shown_rect)
    if s.focus_active {
        entries:=focus_candidates(g)
        focus_draw(s,&entries)
    }
    draw_save_status(g)
    practice_offer_draw(s)
    town_bench_offer_draw(s)
    #partial switch g.panel {
    case .None:
    case .Inventory: draw_inventory(s)
    case .Bag_Search: bag_search_draw(s)
    case .Ledger: draw_journey(s);farm_chores_draw_entry(s)
    case .Farm_Chores: farm_chores_draw(s)
    case .Ledger_Summary: journal_summary_draw(s)
    case .Sleep_Check: sleep_review_draw(g,s.commit_ui.pointer)
    case .Pause: pause_draw(s)
    case .Calendar: calendar_draw(s);field_draft_calendar_chip(s);field_prep_draw_entry(s)
    case .Field_Prep: field_prep_draw(s)
    case .Seeds: shop_draw(g);field_prep_draw_entry(s)
    case .Field_Draft: field_draft_draw(s)
    case .Save_Health:
        if save_feedback_displayed(s) {save_feedback_history_draw(s)}
        else {
            if s.save_review_open {save_review_draw(s)} else {draw_save_health(s)}
            save_feedback_health_chrome(s)
        }
    case .Options: options_draw(s)
    case .Compost: compost_panel_draw(s)
    case .Pantry: pantry_panel_draw(s)
    case .Farm_Profile: profile_panel_draw(s)
    case .Guide_VI: vi_guide_draw(s)
    case .Festival: festival_board_draw(s)
    case .Orders: order_draw(s)
    case .Chest: chest_draw(s);field_prep_draw_entry(s)
    case .Animal_Care: care_draw(s)
    case .Practice: practice_draw(s)
    case .Controls: controls_draw(s)
    case .Market_Outlook: market_outlook_draw(s)
    case .Tools: shop_draw(g);land_plan_draw_entry(g)
    case .Land_Plan: land_plan_draw(s)
    case .NPC: npc_panel_draw(g,neighbor_lesson=practice_neighbor_active(s),session=s)
    case .Map: npc_panel_draw(g,s.chores.marker);town_errand_draw_map_entry(s);town_corner_map_draw(s)
    case .Town_Errand: town_errand_draw(s)
    case .Town_Bench: town_bench_panel_draw(s)
    case .Town_Corners: town_corner_panel_draw(s)
    case: shop_draw(g)
    }
    if !save_feedback_displayed(s) && !s.rehome.open {read_panel_dismiss_draw(s)}
    if s.fade>0 && !s.reduced_motion {
        alpha:=u8(clamp(1-abs(s.fade-0.24)/0.24,0,1)*255)
        rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{43,58,46,alpha})
    }
    if s.diagnostics {draw_diagnostics(s)}
    if s.photo_requested && ready_to_capture {s.photo_requested=false;save_player_photo(g)}
    if !s.window_pause.blocked {launch_window_notice_draw(s.launch_notice,g.vi_ui)}
    window_pause_draw(s)
    rl.EndDrawing()
    free_all(context.temp_allocator)
}
manual_snapshot :: proc(g:^Game) {
    if g.demo_mode {save_ui_tell(g,.Snapshot_Demo);return}
    track_edits:=g.save_locked
    path,status:=snapshot_current_profile(g,&g.last_protected_export if track_edits else nil)
    if status==.OK {
        g.save_conflict_pending=false
        fmt.println("Snapshot exported:",path)
        save_ui_tell(g,.Snapshot_Succeeded,path)
        delete(path)
    } else {save_ui_tell(g,save_feedback_snapshot_failure(status))}
}









draw_diagnostics :: proc(s:^Session) {
    fps:=rl.GetFPS();ms:=rl.GetFrameTime()*1000
    if s.real_frame_average>0 {fps=i32(0.5+1/max(s.real_frame_average,0.001));ms=s.real_frame_dt*1000}
    label:=fmt.ctprintf("FPS %d  |  frame %.1f ms  |  %s",fps,ms,frame_pacer_diagnostic_label(s.pacer_native))
    w:=rl.MeasureText(label,15)
    scratch:[OBJECT_ART_ROWS][160]u8
    rows:=local_object_art_rows(&scratch,s.local_object_art,s.game.vi_ui,s.game.high_contrast)
    height:=f32(27)
    for row in rows {
        if row=="" {continue}
        w=max(w,local_object_art_status_width(row,s.game.vi_ui))
        height+=20
    }
    x,y:=rl.GetScreenWidth()-w-40,i32(150)
    rl.DrawRectangleRounded({f32(x),f32(y),f32(w+24),height},0.4 if height<=47 else 0.25,8,{43,58,46,230})
    rl.DrawText(label,x+12,y+5,15,{244,235,211,255})
    yy:=y+25
    for row in rows {
        if row=="" {continue}
        local_object_art_status_draw(row,s.game.vi_ui,x+12,yy)
        yy+=20
    }
}



snapshot_later_protected_edits :: proc(g:^Game) {
    payload,state:=save_payload(g)
    if state!=.OK {fmt.println("Could not preserve later edits. The primary save was untouched.");return}
    defer delete(payload)
    if progress_stamp(payload)==g.last_protected_export {return}
    path,status:=snapshot_current_profile(g,&g.last_protected_export)
    if status==.OK {
        fmt.println("Edits after the last export were kept in:",path)
        delete(path)
    } else {fmt.println("Could not preserve later edits. The primary save was untouched.")}
}

save_after_exit :: proc(g:^Game) -> Save_Status {
    if g.demo_mode {return .Protected}
    if g.save_locked && !g.save_conflict_pending {
        if g.last_protected_export.known {snapshot_later_protected_edits(g)}
        return .Protected
    }
    result:=Save_Status.Protected if g.save_locked else save_current_profile(g)
    if result==.Busy {
        fmt.println(save_busy_notice(.Exit))
        path,export_status:=snapshot_current_profile(g)
        if export_status==.OK {
            fmt.println("This session was kept in a separate snapshot:",path)
            delete(path)
        } else {fmt.println("Could not write an exit snapshot; the primary was untouched.")}
        return .Busy
    }
    probe:=check_profile_read(g)
    if result==.Protected && g.save_token.known && (probe==.OK || probe==.Missing) {
        current,read_status:=read_progress_signature(profile_save_path(g))
        if (read_status==.OK || read_status==.Missing) && current!=g.save_token {
            // Preserve unsaved gameplay separately, never overwrite the newer primary.
            path,export_status:=snapshot_current_profile(g)
            if export_status==.OK {
                fmt.println("Another session saved first. This session exported to:",path)
                delete(path)
            } else {fmt.println("Conflict copy could not be written. Primary left unchanged.")}
        }
    }
    if result!=.OK {fmt.println("Save not updated on exit:",profile_save_path(g))}
    return result
}





draw_save_status :: proc(g:^Game) {save_feedback_draw_badge(g)}


save_status_label :: proc(g:^Game) -> cstring {
    // Older layout callers only check presence; the real badge measures its localized copy.
    if g.demo_mode {return "DEMO  |  progress not saved"}
    if g.save_locked {return "SAVE PROTECTED  |  F6 export / F9 reload"}
    return nil
}
