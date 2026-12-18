package cozy_farm
import rl "vendor:raylib"
import "core:fmt"
import "core:os"
import "core:strings"

Run_Mode :: enum {Play,Help,Version,Test,Demo_Test,Soak_Test,Conflict_Test,Migration_Test,Migration_Read,Exit_Test,Exit_Read,Exit_Conflict,Input_Replay,Controller_Test,Photo_Test,Save_Write,Save_Read,Save_Backup,Save_Export,Save_Safety_Test,Save_Safety_UI_Test,Save_Path_Guards_Test,Playtest_Keyboard,Playtest_Pad,Playtest_Profile,Playtest_Profile_Reopen,Farm_Shot,Town_Shot,Night_Shot,Stress_Shot,Paced_Shot,Long_Paced_Shot,Panorama_Shot,Rain_Shot,Winter_Shot,Rare_Shot,Rare_Bag,Panel_Shot,Night_Panels,Daybook_Shot,Dusk_Shot,Dusk_Test,Dusk_Guard_Test,Bed_Save_Test,Bed_Save_Read,Pause_Test,Pause_Shot,Walkthrough_Test,Overnight_Panels,Overnight_Replay,Overnight_Lighting,Comfort_Panels,Contrast_Shot,Comfort_Replay,Settings_Test,Artisan_Panels,Artisan_Replay,MigrationV2_Test,MigrationV2_Read,Hotbar_Test,Hotbar_Shot,Profile_Shot,Profile_Path_Test,Profile_Close_Test,Profile_Pair_Test,Vi_Guide_Shot,Vi_Guide_Test,Studio_Shot,Studio_Test,Studio_Storage_Test,Festival_Shot,Festival_Test,Festival_Schedule_Test,Orders_Test,Orders_Shot,MigrationV3_Test,MigrationV3_Read,Walk_Route_Test,Walk_Route_Shot,Chest_Test,Chest_Shot,MigrationV4_Test,MigrationV4_Read,Focus_Assist_Test,Focus_Assist_Shot,Scenery_View_Test,Care_Test,Care_Shot,Localized_UI_Test,Localized_UI_Shot,Locale_Settings_Test,Practice_Test,Practice_Shot,Practice_Safety_Test,Controls_Test,Controls_Shot,Lease_Prepare,Lease_Hold,Lease_Busy,Lease_After,Replay_Matrix_Test,Window_Pause_Test,Window_Pause_Shot,Focus_Precision_Test,Focus_Precision_Shot,Controller_Matrix_Test,Profile_Picker_Test,Profile_Picker_Shot,Profile_Catalog_Test,Save_Review_Test,Save_Review_Shot,Save_Review_Projection_Test,Frame_Pacer_Test,Guide_Shortcuts_Test,Click_Matrix_Test,Market_Outlook_Test,Market_Outlook_Shot,Localized_Panels_Test,Localized_Panels_Shot,Idle_Pacer_Test,Locale_Start_Test,Locale_Start_Shot,Panel_Pin_Test,Panel_Pin_Shot,Panel_Pin_Pure,Chest_Review_Test,Chest_Review_Shot,Chest_Review_Pure,Studio_Sky_Test,Studio_Sky_Shot,Studio_Sky_Pure,Bag_Search_Test,Bag_Search_Shot,Bag_Search_Pure,Vi_Guide_Large_Test,Vi_Guide_Large_Shot,Vi_Guide_Large_Pure,Journal_Summary_Test,Journal_Summary_Shot,Journal_Summary_Pure,Read_Panel_Dismiss_Test,Read_Panel_Dismiss_Shot,Read_Panel_Dismiss_Pure,Render_Parity_Shot,Render_Parity_Pure,Land_Plan_Pure,Land_Plan_Test,Land_Plan_Shot,Runtime_Input_Test,Runtime_Work_Test,Field_Draft_Pure,Field_Draft_Test,Field_Draft_Shot,Native_DPI_Probe,Runtime_Frame_Test,Town_Errand_Pure,Town_Errand_Test,Town_Errand_Shot,Graphics_Host_Probe,End_To_End_Town,End_To_End_Studio,End_To_End_Profile,End_To_End_Reopen,End_To_End_Language,Modal_Persistence_Test,Field_Prep_Pure,Field_Prep_Test,Field_Prep_Shot,Save_Feedback_Test,Farm_Chores_Pure,Farm_Chores_Test,Farm_Chores_Shot,Combined_Reload,Combined_Reload_Reopen,Combined_Rehome,Combined_Rehome_Reopen,Combined_Chores,Combined_Pouch,Combined_Fertilizer,Combined_Modal_F8,Combined_Terminal,Farm_World_Access_Test,Town_Details_Shot,Farm_Follow_Pure,Farm_Follow_Test,Farm_Follow_Shot}
Options :: struct {mode:Run_Mode,w,h:i32,reduced_motion:bool,demo_mode:bool,qa_frames:int,no_gamepad:bool,launch_error:Launch_Arg_Error,profile_name:string,practice:bool,keep_unfocused:bool,choose_farm:bool,language:Launch_Language,workarea_dismissed:bool}
KEY_SLOTS :: [9]rl.KeyboardKey{.ONE,.TWO,.THREE,.FOUR,.FIVE,.SIX,.SEVEN,.EIGHT,.NINE}
Session :: struct {game:Game, camera:rl.Camera2D, elapsed:f32, fade:f32, swapped:bool, backup_until:f32, backup_review:Backup_Review, fx:[24]Plot_Fx, fx_head:int, bag_focus:Item, bag_bind_slot:int, reduced_motion:bool, diagnostics:bool,journey:Journey_Log,overview:bool,photo_requested:bool,pause_index:int,quit_requested:bool,quit_handled:In_Game_Quit,vi_page:int,calendar_index:int,save_health:Save_Health_Summary,save_health_checked:bool,options_index:int,settings_token:Progress_Stamp,settings_state:Save_Status,settings_saved:bool,compost_index:int,pantry_index,pantry_batches:int,studio:Studio_State,order_armed:bool,walk_line:bool,walk_path:Walk_Route,walk_cooldown:f32,walk_pin:Quest_Waypoint,walk_area:Area,walk_origin,walk_goal:rl.Vector2,chest_filter:Storage_Filter,chest_index,chest_qty,chest_exact:int,chest_deposit,chest_source_only:bool,focus_active:bool,focus_index:int,focus_last:Target,care_index:int,practice_enabled:bool,practice_index:int,control_index:int,window_pause:Window_Pause_State,save_review_open:bool,real_frame_dt,real_frame_average:f32,pacer_native,pacer_idle:bool,outlook_item:Item,chest_review:Chest_Review_State,bag_query:Bag_Search_Input,bag_search_index:int,vi_large:bool,vi_chunk:int,journal_yesterday:bool,land_target:int,option_ui:Options_UI_State,field_draft:Field_Draft,capture:Capture_Frame_State,town_errand:Town_Errand,launch_notice:Launch_Window_Notice,commit_ui:Commit_Modal_State,presented_npcs:Presented_NPCs,save_health_from_profile:bool,field_prep:Field_Prep,rehome:Animal_Rehome_State,chores:Farm_Chores,presented_hud:Presented_HUD}

main :: proc() {
    options:=get_options()
    if options.launch_error!=.None {
        fmt.println(launch_error_copy(options.launch_error,options.language==.Vietnamese))
        print_help(options.language)
        os.exit(2)
    }
    switch options.mode {
    case .Help: print_help(options.language); return
    case .Graphics_Host_Probe: qa_graphics_host_probe(options); return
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
    case .Save_Safety_Test: test_round5_save_safety(); return
    case .Save_Safety_UI_Test: test_round5_save_ui(options); return
    case .Save_Path_Guards_Test: test_round5_save_path_guards(); return
    case .Playtest_Keyboard: test_playtest_keyboard(options); return
    case .Playtest_Pad: test_playtest_pad(options); return
    case .Playtest_Profile: test_playtest_profile(options); return
    case .Playtest_Profile_Reopen: test_playtest_profile_reopen(); return
    case .End_To_End_Town: test_end_to_end_town(options);return
    case .End_To_End_Studio: test_end_to_end_studio(options);return
    case .End_To_End_Profile: test_end_to_end_profile(options);return
    case .End_To_End_Reopen: test_end_to_end_reopen(options);return
    case .Combined_Reload: test_combined_r16(options,"reload");return
    case .Combined_Reload_Reopen: test_combined_r16(options,"reload-reopen");return
    case .Combined_Rehome: test_combined_r16(options,"rehome");return
    case .Combined_Rehome_Reopen: test_combined_r16(options,"rehome-reopen");return
    case .Combined_Chores: test_combined_r16(options,"chores");return
    case .Combined_Pouch: test_combined_r16(options,"pouch");return
    case .Combined_Fertilizer: test_combined_r16(options,"fertilizer");return
    case .Combined_Modal_F8: test_combined_r16(options,"modal-f8");return
    case .Combined_Terminal: test_combined_r16(options,"terminal");return
    case .End_To_End_Language: test_end_to_end_language(options);return
    case .Panel_Shot: capture_panels(options); return
    case .Night_Panels: capture_night_panels(options); return
    case .Daybook_Shot: capture_daybook(options); return
    case .Town_Details_Shot: capture_town_details(options);return
    case .Dusk_Shot: capture_dusk_review(options); return
    case .Dusk_Test: test_dusk_sleep(options); return
    case .Dusk_Guard_Test: test_dusk_guarded(options); return
    case .Bed_Save_Test: test_bed_save(); return
    case .Bed_Save_Read: test_bed_save_read(); return
    case .Pause_Test: test_pause_replay(options); return
    case .Modal_Persistence_Test: test_modal_persistence(options); return
    case .Pause_Shot: capture_pause_panel(options); return
    case .Walkthrough_Test: test_starter_walkthrough(options); return
    case .Overnight_Panels: capture_overnight_panels(options); return
    case .Overnight_Replay: test_overnight_panels(options); return
    case .Overnight_Lighting: capture_overnight_lighting(options); return
    case .Comfort_Panels: capture_comfort_panels(options); return
    case .Contrast_Shot: capture_high_contrast(options); return
    case .Comfort_Replay: test_comfort_panels(options); return
    case .Settings_Test: test_settings_store(); return
    case .Artisan_Panels: capture_artisan_panels(options); return
    case .Artisan_Replay: test_artisan_pantry_ui(options); return
    case .MigrationV2_Test: test_save_migration_v2(); return
    case .MigrationV2_Read: test_save_migration_v2_read(); return
    case .Hotbar_Test: test_hotbar_ui(options); return
    case .Hotbar_Shot: capture_hotbar_options(options); return
    case .Profile_Shot: capture_profile_panel(options); return
    case .Profile_Path_Test: test_profile_paths(); return
    case .Profile_Close_Test: test_profile_close(options); return
    case .Profile_Pair_Test: test_profile_pair(); return
    case .Vi_Guide_Shot: capture_vi_guide(options); return
    case .Vi_Guide_Test: test_vi_guide_ui(options); return
    case .Studio_Shot: capture_photo_studio(options); return
    case .Studio_Test: test_photo_studio_ui(options); return
    case .Studio_Storage_Test: test_photo_storage(); return
    case .Festival_Shot: capture_festival(options); return
    case .Festival_Test: test_festival_ui(options); return
    case .Festival_Schedule_Test: test_festival_schedule(); return
    case .Orders_Test: test_orders_ui(options); return
    case .Orders_Shot: capture_orders(options); return
    case .MigrationV3_Test: test_save_migration_v3(); return
    case .MigrationV3_Read: test_save_migration_v3_read(); return
    case .Walk_Route_Test: test_walk_route_ui(options); return
    case .Walk_Route_Shot: capture_walk_route(options); return
    case .Chest_Test: test_chest_ui(options); return
    case .Chest_Shot: capture_chest(options); return
    case .MigrationV4_Test: test_save_migration_v4(); return
    case .MigrationV4_Read: test_save_migration_v4_read(); return
    case .Focus_Assist_Test: test_focus_assist_ui(options); return
    case .Focus_Assist_Shot: capture_focus_assist(options); return
    case .Scenery_View_Test: test_scenery_view_ui(options); return
    case .Farm_World_Access_Test: test_farm_world_access(options); return
    case .Care_Test: test_care_ui(options); return
    case .Care_Shot: capture_care(options); return
    case .Localized_UI_Test: test_localized_ui(options); return
    case .Localized_UI_Shot: capture_localized_ui(options); return
    case .Locale_Settings_Test: test_vietnamese_preferences(); return
    case .Practice_Test: test_practice_ui(options); return
    case .Practice_Shot: capture_practice(options); return
    case .Practice_Safety_Test: test_practice_safety(); return
    case .Controls_Test: test_controls_ui(options); return
    case .Controls_Shot: capture_controls(options); return
    case .Lease_Prepare: test_write_lease_prepare(); return
    case .Lease_Hold: test_write_lease_hold(); return
    case .Lease_Busy: test_write_lease_busy(); return
    case .Lease_After: test_write_lease_after(); return
    case .Replay_Matrix_Test: test_replay_matrix(); return
    case .Window_Pause_Test: test_window_pause(); return
    case .Window_Pause_Shot: capture_window_pause(options); return
    case .Focus_Precision_Test: test_focus_precision_ui(options); return
    case .Focus_Precision_Shot: capture_focus_precision(options); return
    case .Controller_Matrix_Test: test_controller_matrix_ui(options); return
    case .Profile_Picker_Test: test_profile_picker_ui(options); return
    case .Profile_Picker_Shot: capture_profile_picker(options); return
    case .Profile_Catalog_Test: test_profile_catalog(); return
    case .Save_Review_Test: test_save_review_ui(options); return
    case .Save_Feedback_Test: test_save_feedback_native(options); return
    case .Save_Review_Shot: capture_save_review(options); return
    case .Save_Review_Projection_Test: test_save_review_projection(); return
    case .Frame_Pacer_Test: test_frame_deadline();test_frame_pacer_simulation();test_require(string(frame_pacer_diagnostic_label(true))=="App timer" && string(frame_pacer_diagnostic_label(false))=="Raylib cap","frame pacer labels distinguish both backends");fmt.println("QA_TEST_PASS");return
    case .Guide_Shortcuts_Test: test_guide_shortcuts(); return
    case .Click_Matrix_Test: test_click_matrix_ui(options); return
    case .Market_Outlook_Test: test_market_outlook_ui(options); return
    case .Market_Outlook_Shot: capture_market_outlook(options); return
    case .Localized_Panels_Test: test_locale_secondary(); return
    case .Localized_Panels_Shot: capture_locale_secondary(options); return
    case .Idle_Pacer_Test: test_idle_pacer(); return
    case .Locale_Start_Test: test_locale_start(); return
    case .Locale_Start_Shot: capture_locale_start(options); return
    case .Panel_Pin_Test: test_panel_pins_ui(options); return
    case .Panel_Pin_Shot: capture_panel_pins(options); return
    case .Panel_Pin_Pure: test_panel_pin_transient();test_panel_pin_art();fmt.println("QA_TEST_PASS");return
    case .Chest_Review_Test: test_chest_review_ui(options); return
    case .Chest_Review_Shot: capture_chest_review(options); return
    case .Chest_Review_Pure: test_chest_review_pure(); return
    case .Studio_Sky_Test: test_studio_weather_ui(options); return
    case .Studio_Sky_Shot: capture_studio_weather(options); return
    case .Studio_Sky_Pure: test_studio_weather();test_studio_weather_trade_guard();test_studio_weather_transient();test_studio_weather_overlay();fmt.println("QA_TEST_PASS");return
    case .Bag_Search_Test: test_bag_search_ui(options); return
    case .Bag_Search_Shot: capture_bag_search(options); return
    case .Farm_Follow_Pure: test_farm_follow();fmt.println("QA_TEST_PASS");return
    case .Farm_Follow_Test: test_farm_follow_ui(options);return
    case .Farm_Follow_Shot: capture_farm_follow(options);return
    case .Farm_Chores_Pure: test_farm_chores();fmt.println("QA_TEST_PASS");return
    case .Farm_Chores_Test: test_farm_chores_ui(options);return
    case .Farm_Chores_Shot: capture_farm_chores(options);return
    case .Town_Errand_Pure: test_town_errand();fmt.println("QA_TEST_PASS");return
    case .Town_Errand_Test: test_town_errand_ui(options);return
    case .Town_Errand_Shot: capture_town_errand(options);return
    case .Field_Prep_Pure: test_field_prep();test_field_prep_layout();fmt.println("QA_TEST_PASS");return
    case .Field_Prep_Test: test_field_prep_ui(options);return
    case .Field_Prep_Shot: capture_field_prep(options);return
    case .Field_Draft_Pure: test_field_draft();test_field_draft_layout();fmt.println("QA_TEST_PASS");return
    case .Field_Draft_Test: test_field_draft_ui(options);return
    case .Field_Draft_Shot: capture_field_draft(options);return
    case .Land_Plan_Pure: test_land_plan();fmt.println("QA_TEST_PASS");return
    case .Land_Plan_Test: test_land_plan_ui(options);return
    case .Land_Plan_Shot: capture_land_plan(options);return
    case .Bag_Search_Pure: test_bag_search_text();test_bag_search_model();test_bag_search_help();test_bag_search_transient();test_bag_search_layout();fmt.println("QA_TEST_PASS");return
    case .Vi_Guide_Large_Test: test_vi_guide_large_ui(options); return
    case .Vi_Guide_Large_Shot: capture_vi_guide_large(options); return
    case .Vi_Guide_Large_Pure: test_vi_guide_large_pure(); return
    case .Journal_Summary_Test: test_journal_summary_ui(options); return
    case .Journal_Summary_Shot: capture_journal_summary(options); return
    case .Journal_Summary_Pure: test_journal_summary_pure(); return
    case .Read_Panel_Dismiss_Test: test_read_panel_dismiss_ui(options); return
    case .Read_Panel_Dismiss_Shot: capture_read_panel_dismiss(options); return
    case .Read_Panel_Dismiss_Pure: test_read_panel_dismiss_pure(); return
    case .Render_Parity_Shot: capture_render_frame_parity(options); return
    case .Render_Parity_Pure: test_render_frame_parity_pure(); return
    case .Runtime_Input_Test: test_runtime_input(options); return
    case .Runtime_Work_Test: test_runtime_work(options); return
    case .Native_DPI_Probe: probe_native_dpi(options);return
    case .Runtime_Frame_Test: test_runtime_frames(options);return
    case .Rare_Bag: capture_rare_bag(options); return
    case .Farm_Shot,.Town_Shot,.Night_Shot,.Stress_Shot,.Paced_Shot,.Long_Paced_Shot,.Panorama_Shot,.Rain_Shot,.Winter_Shot,.Rare_Shot: run_capture(options); return
    case .Play:
        selected:=options
        if options.choose_farm {
            failed:bool
            name,language,ok:=run_profile_picker(&options,&failed)
            if failed {os.exit(1)}
            if !ok {return}
            defer delete(name)
            selected.profile_name=name
            selected.language=language
            started:bool
            _=run_game(selected,&started)
            if !started {os.exit(1)}
            return
        }
        started:bool
        _=run_game(selected,&started)
        if !started {os.exit(1)}
    }
}
get_options :: proc() -> Options {return parse_launch_options(os.args[1:])}

parse_launch_options :: proc(args:[]string) -> Options {
    o:=Options{w=1280,h=720}
    for a in args {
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
        case "--test-save-safety": o.mode=.Save_Safety_Test
        case "--test-save-safety-ui": o.mode=.Save_Safety_UI_Test
        case "--test-save-path-guards": o.mode=.Save_Path_Guards_Test
        case "--test-playtest-keyboard": o.mode=.Playtest_Keyboard
        case "--test-playtest-pad": o.mode=.Playtest_Pad
        case "--test-playtest-profile": o.mode=.Playtest_Profile
        case "--test-playtest-profile-reopen": o.mode=.Playtest_Profile_Reopen
        case "--test-e2e-town": o.mode=.End_To_End_Town
        case "--test-e2e-studio": o.mode=.End_To_End_Studio
        case "--test-e2e-profile": o.mode=.End_To_End_Profile
        case "--test-e2e-reopen": o.mode=.End_To_End_Reopen
        case "--test-combined-reload": o.mode=.Combined_Reload
        case "--test-combined-reload-reopen": o.mode=.Combined_Reload_Reopen
        case "--test-combined-rehome": o.mode=.Combined_Rehome
        case "--test-combined-rehome-reopen": o.mode=.Combined_Rehome_Reopen
        case "--test-combined-chores": o.mode=.Combined_Chores
        case "--test-combined-pouch": o.mode=.Combined_Pouch
        case "--test-combined-fertilizer": o.mode=.Combined_Fertilizer
        case "--test-combined-modal-f8": o.mode=.Combined_Modal_F8
        case "--test-combined-terminal": o.mode=.Combined_Terminal
        case "--test-e2e-language": o.mode=.End_To_End_Language
        case "--test-save-export": o.mode=.Save_Export
        case "--qa-panels": o.mode=.Panel_Shot
        case "--qa-night-panels": o.mode=.Night_Panels
        case "--qa-daybook": o.mode=.Daybook_Shot
        case "--qa-town-details": o.mode=.Town_Details_Shot
        case "--qa-dusk": o.mode=.Dusk_Shot
        case "--test-dusk": o.mode=.Dusk_Test
        case "--test-dusk-conflict": o.mode=.Dusk_Guard_Test
        case "--test-bed-save": o.mode=.Bed_Save_Test
        case "--test-bed-read": o.mode=.Bed_Save_Read
        case "--test-pause": o.mode=.Pause_Test
        case "--test-modal-persistence": o.mode=.Modal_Persistence_Test
        case "--qa-pause": o.mode=.Pause_Shot
        case "--test-walkthrough": o.mode=.Walkthrough_Test
        case "--qa-overnight-panels": o.mode=.Overnight_Panels
        case "--test-overnight-panels": o.mode=.Overnight_Replay
        case "--qa-lighting": o.mode=.Overnight_Lighting
        case "--qa-comfort": o.mode=.Comfort_Panels
        case "--qa-contrast": o.mode=.Contrast_Shot
        case "--test-comfort": o.mode=.Comfort_Replay
        case "--test-settings": o.mode=.Settings_Test
        case "--qa-artisan": o.mode=.Artisan_Panels
        case "--test-artisan": o.mode=.Artisan_Replay
        case "--test-save-migration-v2": o.mode=.MigrationV2_Test
        case "--test-save-migration-v2-read": o.mode=.MigrationV2_Read
        case "--test-hotbar": o.mode=.Hotbar_Test
        case "--qa-hotbar": o.mode=.Hotbar_Shot
        case "--qa-profile": o.mode=.Profile_Shot
        case "--test-profile-paths": o.mode=.Profile_Path_Test
        case "--test-profile-close": o.mode=.Profile_Close_Test
        case "--test-profile-pair": o.mode=.Profile_Pair_Test
        case "--test-panel-pins-pure": o.mode=.Panel_Pin_Pure
        case "--test-chest-review-pure": o.mode=.Chest_Review_Pure
        case "--test-studio-weather-pure": o.mode=.Studio_Sky_Pure
        case "--test-farm-follow-pure": o.mode=.Farm_Follow_Pure
        case "--test-farm-follow": o.mode=.Farm_Follow_Test
        case "--qa-farm-follow": o.mode=.Farm_Follow_Shot
        case "--test-farm-chores-pure": o.mode=.Farm_Chores_Pure
        case "--test-farm-chores": o.mode=.Farm_Chores_Test
        case "--qa-farm-chores": o.mode=.Farm_Chores_Shot
        case "--test-town-errand-pure": o.mode=.Town_Errand_Pure
        case "--test-town-errand": o.mode=.Town_Errand_Test
        case "--qa-town-errand": o.mode=.Town_Errand_Shot
        case "--test-field-prep-pure": o.mode=.Field_Prep_Pure
        case "--test-field-prep": o.mode=.Field_Prep_Test
        case "--qa-field-prep": o.mode=.Field_Prep_Shot
        case "--test-field-draft-pure": o.mode=.Field_Draft_Pure
        case "--test-field-draft": o.mode=.Field_Draft_Test
        case "--qa-field-draft": o.mode=.Field_Draft_Shot
        case "--test-land-plan-pure": o.mode=.Land_Plan_Pure
        case "--test-land-plan": o.mode=.Land_Plan_Test
        case "--qa-land-plan": o.mode=.Land_Plan_Shot
        case "--test-bag-search-pure": o.mode=.Bag_Search_Pure
        case "--test-vi-guide-large-pure": o.mode=.Vi_Guide_Large_Pure
        case "--test-journal-summary-pure": o.mode=.Journal_Summary_Pure
        case "--test-read-panel-dismiss": o.mode=.Read_Panel_Dismiss_Test
        case "--qa-read-panel-dismiss": o.mode=.Read_Panel_Dismiss_Shot
        case "--test-read-panel-dismiss-pure": o.mode=.Read_Panel_Dismiss_Pure
        case "--qa-render-parity": o.mode=.Render_Parity_Shot
        case "--test-render-parity-pure": o.mode=.Render_Parity_Pure
        case "--test-runtime-input": o.mode=.Runtime_Input_Test
        case "--test-runtime-work": o.mode=.Runtime_Work_Test
        case "--probe-native-dpi": o.mode=.Native_DPI_Probe
        case "--test-runtime-frames": o.mode=.Runtime_Frame_Test
        case "--test-journal-summary": o.mode=.Journal_Summary_Test
        case "--qa-journal-summary": o.mode=.Journal_Summary_Shot
        case "--test-vi-guide-large": o.mode=.Vi_Guide_Large_Test
        case "--qa-vi-guide-large": o.mode=.Vi_Guide_Large_Shot
        case "--test-bag-search": o.mode=.Bag_Search_Test
        case "--qa-bag-search": o.mode=.Bag_Search_Shot
        case "--test-studio-weather": o.mode=.Studio_Sky_Test
        case "--qa-studio-weather": o.mode=.Studio_Sky_Shot
        case "--test-chest-review": o.mode=.Chest_Review_Test
        case "--qa-chest-review": o.mode=.Chest_Review_Shot
        case "--test-panel-pins": o.mode=.Panel_Pin_Test
        case "--qa-panel-pins": o.mode=.Panel_Pin_Shot
        case "--test-localized-start": o.mode=.Locale_Start_Test
        case "--qa-localized-start": o.mode=.Locale_Start_Shot
        case "--test-idle-pacer": o.mode=.Idle_Pacer_Test
        case "--test-localized-panels": o.mode=.Localized_Panels_Test
        case "--qa-localized-panels": o.mode=.Localized_Panels_Shot
        case "--test-market-outlook": o.mode=.Market_Outlook_Test
        case "--qa-market-outlook": o.mode=.Market_Outlook_Shot
        case "--test-click-matrix": o.mode=.Click_Matrix_Test
        case "--test-guide-shortcuts": o.mode=.Guide_Shortcuts_Test
        case "--test-frame-pacer": o.mode=.Frame_Pacer_Test
        case "--test-save-review": o.mode=.Save_Review_Test
        case "--test-save-feedback": o.mode=.Save_Feedback_Test
        case "--qa-save-review": o.mode=.Save_Review_Shot
        case "--test-save-review-projection": o.mode=.Save_Review_Projection_Test
        case "--choose-farm": o.choose_farm=true
        case "--test-profile-picker": o.mode=.Profile_Picker_Test
        case "--qa-profile-picker": o.mode=.Profile_Picker_Shot
        case "--test-profile-catalog": o.mode=.Profile_Catalog_Test
        case "--test-controller-matrix": o.mode=.Controller_Matrix_Test
        case "--test-focus-precision": o.mode=.Focus_Precision_Test
        case "--qa-focus-precision": o.mode=.Focus_Precision_Shot
        case "--test-window-pause": o.mode=.Window_Pause_Test
        case "--qa-window-pause": o.mode=.Window_Pause_Shot
        case "--keep-running-unfocused": o.keep_unfocused=true
        case "--test-replay-matrix": o.mode=.Replay_Matrix_Test
        case "--test-write-lease-prepare": o.mode=.Lease_Prepare
        case "--test-write-lease-hold": o.mode=.Lease_Hold
        case "--test-write-lease-busy": o.mode=.Lease_Busy
        case "--test-write-lease-after": o.mode=.Lease_After
        case "--test-controls-reference": o.mode=.Controls_Test
        case "--qa-controls-reference": o.mode=.Controls_Shot
        case "--practice": o.practice=true;o.demo_mode=true
        case "--test-practice": o.mode=.Practice_Test
        case "--qa-practice": o.mode=.Practice_Shot
        case "--test-practice-safety": o.mode=.Practice_Safety_Test
        case "--test-localized-ui": o.mode=.Localized_UI_Test
        case "--qa-localized-ui": o.mode=.Localized_UI_Shot
        case "--test-locale-settings": o.mode=.Locale_Settings_Test
        case "--test-animal-care": o.mode=.Care_Test
        case "--qa-animal-care": o.mode=.Care_Shot
        case "--test-scenery-view": o.mode=.Scenery_View_Test
        case "--test-farm-world-access": o.mode=.Farm_World_Access_Test
        case "--test-focus-assist": o.mode=.Focus_Assist_Test
        case "--qa-focus-assist": o.mode=.Focus_Assist_Shot
        case "--test-farm-chest": o.mode=.Chest_Test
        case "--qa-farm-chest": o.mode=.Chest_Shot
        case "--test-save-migration-v4": o.mode=.MigrationV4_Test
        case "--test-save-migration-v4-read": o.mode=.MigrationV4_Read
        case "--test-walk-route": o.mode=.Walk_Route_Test
        case "--qa-walk-route": o.mode=.Walk_Route_Shot
        case "--test-courier-orders": o.mode=.Orders_Test
        case "--qa-courier-orders": o.mode=.Orders_Shot
        case "--test-save-migration-v3": o.mode=.MigrationV3_Test
        case "--test-save-migration-v3-read": o.mode=.MigrationV3_Read
        case "--qa-festival": o.mode=.Festival_Shot
        case "--test-festival": o.mode=.Festival_Test
        case "--test-festival-schedule": o.mode=.Festival_Schedule_Test
        case "--qa-photo-studio": o.mode=.Studio_Shot
        case "--test-photo-studio": o.mode=.Studio_Test
        case "--test-photo-storage": o.mode=.Studio_Storage_Test
        case "--qa-vietnamese-guide": o.mode=.Vi_Guide_Shot
        case "--test-vietnamese-guide": o.mode=.Vi_Guide_Test
        case "--qa-farm": o.mode=.Farm_Shot
        case "--qa-town": o.mode=.Town_Shot
        case "--qa-farm-night": o.mode=.Night_Shot
        case "--qa-stress": o.mode=.Stress_Shot
        case "--qa-paced": o.mode=.Paced_Shot
        case "--qa-paced-long": o.mode=.Long_Paced_Shot
        case "--qa-panorama": o.mode=.Panorama_Shot
        case "--qa-weather": o.mode=.Rain_Shot
        case "--qa-graphics-probe": o.mode=.Graphics_Host_Probe
        case "--qa-snow": o.mode=.Winter_Shot
        case "--qa-rare": o.mode=.Rare_Shot
        case "--qa-rare-bag": o.mode=.Rare_Bag
        case:
            if a=="--profile" || strings.has_prefix(a,"--profile=") {
                if len(a)>10 && valid_save_profile(a[10:]) {o.profile_name=a[10:]} else {launch_invalid(&o,.Profile)}
            } else if a=="--width" || strings.has_prefix(a,"--width=") {
                value:=read_dimension(a[min(len(a),8):],0)
                if value>0 {o.w=clamp(value,960,3840)} else {launch_invalid(&o,.Width)}
            } else if a=="--height" || strings.has_prefix(a,"--height=") {
                value:=read_dimension(a[min(len(a),9):],0)
                if value>0 {o.h=clamp(value,600,2160)} else {launch_invalid(&o,.Height)}
            } else if a=="--lang" || strings.has_prefix(a,"--lang=") {
                language,ok:=launch_language_parse(a[min(len(a),7):])
                if ok {o.language=language} else {launch_invalid(&o,.Language)}
            } else {launch_invalid(&o,.Unknown)}
        }
    }
    if o.choose_farm && (o.profile_name!="" || o.practice || o.demo_mode) {launch_invalid(&o,.Choose_Conflict)}
    if o.practice && o.profile_name!="" {launch_invalid(&o,.Practice_Conflict)}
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
init_screen :: proc(options:Options,qa:=false)->(notice:Launch_Window_Notice) {
    if qa {rl.SetConfigFlags({.WINDOW_UNDECORATED,.WINDOW_ALWAYS_RUN})}
    else {rl.SetConfigFlags({.WINDOW_RESIZABLE})}
    rl.InitWindow(options.w,options.h,"Cozy Hollow Farm")
    if !rl.IsWindowReady() {return}
    if qa {rl.SetWindowPosition(0,0)}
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
    if s.practice_enabled {s.game.panel=.Practice;s.game.save_profile=""}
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
    if started!=nil {started^=true}
    s:=launch_session(options)
    s.launch_notice=notice
    launch_window_notice_log(notice,s.game.vi_ui)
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
    pending_photo,photo_area,photo_player,photo_overview:=s.photo_requested,g.area,g.player,s.overview
    fresh_photo:=false
    defer {
        if pending_photo && !fresh_photo && (previous_panel!=g.panel || was_studio!=s.studio.active ||
            was_focus!=s.focus_active || photo_area!=g.area || photo_player!=g.player || photo_overview!=s.overview) {
            s.photo_requested=false
        }
        if (previous_panel==.Pause || previous_panel==.Sleep_Check || g.panel==.Pause || g.panel==.Sleep_Check) && previous_panel!=g.panel {s.commit_ui={}}
        if s.backup_review.valid && (previous_panel!=g.panel ||
            was_studio!=s.studio.active || was_focus!=s.focus_active) {backup_disarm(s)}
    }
    controller_begin()
    old_pointer_guard:=frame_pointer_guard
    frame_pointer_guard=viewport_changed
    defer {frame_pointer_guard=old_pointer_guard}
    if launch_window_notice_input(&s.launch_notice,g.vi_ui) {return}
    if s.studio.active {studio_step(s,dt);return}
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
    zoom_toggle:=rl.IsKeyPressed(.Z) || pad_press(.RIGHT_THUMB)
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
    if rl.IsKeyPressed(.V) && (g.panel==.None || g.panel==.Guide_VI) {g.panel=.None if g.panel==.Guide_VI else .Guide_VI;return}
    if rl.IsKeyPressed(.F10) {g.panel=.None if g.panel==.Farm_Profile else .Farm_Profile;return}
    if rl.IsKeyPressed(.J) {g.panel=.None if g.panel==.Pantry else .Pantry;return}
    if rl.IsKeyPressed(.C) && g.panel!=.Map {g.panel=.None if g.panel==.Calendar else .Calendar;return}
    if rl.IsKeyPressed(.F12) {if g.panel==.Save_Health {g.panel=.None} else {show_save_health(s)};return}
    if rl.IsKeyPressed(.F1) || pad_press(.MIDDLE_RIGHT) {quest_open_help(g);return}
    if rl.IsKeyPressed(.L) || pad_press(.MIDDLE_LEFT) {g.panel=.None if g.panel==.Ledger else .Ledger;return}
    if s.practice_enabled && g.demo_mode && (rl.IsKeyPressed(.P) || (g.panel==.None && pad_hold(.RIGHT_TRIGGER_1) && pad_press(.RIGHT_FACE_DOWN))) && (g.panel==.None || g.panel==.Practice) {g.panel=.None if g.panel==.Practice else .Practice;return}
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
        if g.panel==.Map {g.panel=.None}
        else {quest_open_map(g)}
        return
    }
    if g.panel==.Pause {pause_update(s,viewport_changed || fullscreen || zoom_toggle);return}
    if g.panel!=.None {
        if ui_back() {g.panel=.None;s.order_armed=false;s.chest_review={};shop_reset();return}
        if g.panel==.Map || g.panel==.NPC {
            before:=log_probe(g)
            npc_panel_update(g)
            log_change(s,before,.Quest)
        }
        else if g.panel==.Inventory {inventory_update(s)}
        else if g.panel==.Ledger {journey_update(s)}
        else if g.panel==.Calendar {calendar_update(s)}
        else if g.panel==.Save_Health {}
        else if g.panel==.Pantry {pantry_panel_update(s)}
        else if g.panel==.Farm_Profile {profile_panel_update(s)}
        else if g.panel==.Festival {}
        else if g.panel==.Orders {order_update(s)}
        else if g.panel==.Chest {
            before:=log_probe(g)
            chest_update(s)
            log_change(s,before,.Farm)
        }
        else if g.panel==.Animal_Care {care_update(s)}
        else if g.panel==.Practice {practice_update(s)}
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
            log_stock_arrival(s,receipt)
        }
        return
    }
    if ui_back() {g.panel=.Pause;s.pause_index=0;return}

    geometry_changed:=viewport_changed || fullscreen || zoom_toggle
    confirmation:=prepare_farm_pointer(s,geometry_changed)
    move_player(g,dt)
    world_step(g,dt)
    route_refresh(s,dt)
    update_hotbar(g)
    if try_interaction(s,geometry_changed,confirmation) {begin_area_transition(s)}
}
update_hotbar :: proc(g:^Game) {
    for k,i in KEY_SLOTS {if rl.IsKeyPressed(k) {g.slot=i;g.tool_pin=.None}}
    wheel:=rl.GetMouseWheelMove()
    if wheel>0 || pad_press(.LEFT_TRIGGER_1) {g.slot=(g.slot+8)%9;g.tool_pin=.None}
    else if wheel<0 || pad_press(.RIGHT_TRIGGER_1) {g.slot=(g.slot+1)%9;g.tool_pin=.None}
}
try_interaction :: proc(s:^Session,geometry_changed:=false,confirmation:=Farm_Pointer_Intent{}) -> bool {
    g:=&s.game
    if rl.IsKeyPressed(.E) || pad_press(.RIGHT_FACE_DOWN) {return apply_target(s,target_at(g,g.player))}
    // Absolute clicks refer to the last displayed geometry. Never apply them to a new view.
    if !frame_mouse_pressed(.LEFT) || geometry_changed {return false}
    screen:=rl.GetMousePosition()
    shown_notice:=presented_notice(s)
    if presented_chore_hit(s,screen) || hud_consumes_click(g,screen,shown_notice) {return false}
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
    if single && t.kind==.Pen {farm_animals(&s.game,Beast(t.index),selected_item(&s.game),false);return false}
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
    if !legacy_render {hint=&cached}
    chore_marker:=s.chores.marker if g.panel==.None && s.fade<=0 && !s.focus_active else Farm_Chore_Marker{}
    render_world(g,s.camera,0 if s.reduced_motion else s.elapsed,walk=line,precision=s.focus_active,
                 pointer_hint=hint,legacy_animals=legacy_render,chore_marker=chore_marker)
    fx_draw(s)
    render_hud(g,s.camera,s.focus_active,pointer_hint=hint)
    s.presented_npcs=record_presented_npcs(s)
    chore_hint:=farm_chores_draw_bearing(s,chore_marker)
    s.presented_hud=record_presented_hud(s,chore_hint)
    if s.focus_active {
        entries:=focus_candidates(g)
        focus_draw(s,&entries)
    }
    draw_save_status(g)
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
    case .NPC: npc_panel_draw(g)
    case .Map: npc_panel_draw(g,s.chores.marker);town_errand_draw_map_entry(s)
    case .Town_Errand: town_errand_draw(s)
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
    x,y:=rl.GetScreenWidth()-w-40,i32(150)
    rl.DrawRectangleRounded({f32(x),f32(y),f32(w+24),27},0.4,8,{43,58,46,230})
    rl.DrawText(label,x+12,y+5,15,{244,235,211,255})
}



print_help :: proc(language:Launch_Language=.Stored) {
    fmt.println("Cozy Hollow Farm",GAME_VERSION)
    if language==.Vietnamese {
        fmt.println("Mở game: cozy_farm.exe [--width=1280] [--height=720] [--lang=vi]")
        fmt.println("Ngôn ngữ của lượt này: --lang=vi hoặc --lang=en. Đổi lâu dài trong F4.")
    } else {fmt.println("Locale : --lang=en or --lang=vi for this launch only; save a preference in F4.")}
    fmt.println("Launch : cozy_farm.exe [--width=1280] [--height=720]")
    fmt.println("Demo   : cozy_farm.exe --demo (does not read or write progress)")
    fmt.println("Focus  : Pauses when switching windows. --keep-running-unfocused opts out.")
    fmt.println("Learn  : --practice opens four isolated lessons, without saves or profiles.")
    fmt.println("Motion : cozy_farm.exe --reduced-motion (also toggle with F7)")
    fmt.println("View   : Esc pause, Z overview, O Photo Studio, F2 photo, F11 borderless. --no-gamepad disables controller.")
    fmt.println("Profile: --profile=garden uses separate progress, or --choose-farm opens a picker.")
    fmt.println("Panels : C planting calendar; F12 save health; F4 preferences; K workshop compost; J artisan pantry; V Vietnamese guide; U seasonal festivals; G courier orders; N walking line to map pin; B farmhouse chest; Tab choose a nearby target; Y animal care; F control reference.")
    fmt.println("Save   : F5 save | F6 export | F8 recover backup | F9 reload")
    fmt.println("Test   : python tools/qa.py (uses isolated saves and screenshot folders)")
    fmt.println("Town QA: --qa-town-details uses a synthetic farm and renders Daybook, Stock, Errands and Roadmap.")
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





















