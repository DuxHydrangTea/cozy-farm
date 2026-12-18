package cozy_farm_runtime

import "core:fmt"
import "core:os"
import "core:strings"

Run_Mode :: enum {Play,Town_Prop_Test,Help,Version,Test,Demo_Test,Soak_Test,Conflict_Test,Migration_Test,Migration_Read,Exit_Test,Exit_Read,Exit_Conflict,Input_Replay,Controller_Test,Photo_Test,Save_Write,Save_Read,Save_Backup,Save_Export,Save_Safety_Test,Save_Safety_UI_Test,Save_Path_Guards_Test,Playtest_Keyboard,Playtest_Pad,Playtest_Profile,Playtest_Profile_Reopen,Farm_Shot,Town_Shot,Night_Shot,Stress_Shot,Paced_Shot,Long_Paced_Shot,Panorama_Shot,Rain_Shot,Winter_Shot,Rare_Shot,Rare_Bag,Panel_Shot,Night_Panels,Daybook_Shot,Dusk_Shot,Dusk_Test,Dusk_Guard_Test,Bed_Save_Test,Bed_Save_Read,Pause_Test,Pause_Shot,Walkthrough_Test,Overnight_Panels,Overnight_Replay,Overnight_Lighting,Comfort_Panels,Contrast_Shot,Comfort_Replay,Settings_Test,Artisan_Panels,Artisan_Replay,MigrationV2_Test,MigrationV2_Read,Hotbar_Test,Hotbar_Shot,Profile_Shot,Profile_Path_Test,Profile_Close_Test,Profile_Pair_Test,Vi_Guide_Shot,Vi_Guide_Test,Studio_Shot,Studio_Test,Studio_Storage_Test,Festival_Shot,Festival_Test,Festival_Schedule_Test,Orders_Test,Orders_Shot,MigrationV3_Test,MigrationV3_Read,Walk_Route_Test,Walk_Route_Shot,Chest_Test,Chest_Shot,MigrationV4_Test,MigrationV4_Read,Focus_Assist_Test,Focus_Assist_Shot,Scenery_View_Test,Care_Test,Care_Shot,Localized_UI_Test,Localized_UI_Shot,Locale_Settings_Test,Practice_Test,Practice_Shot,Practice_Safety_Test,Controls_Test,Controls_Shot,Lease_Prepare,Lease_Hold,Lease_Busy,Lease_After,Replay_Matrix_Test,Window_Pause_Test,Window_Pause_Shot,Focus_Precision_Test,Focus_Precision_Shot,Controller_Matrix_Test,Profile_Picker_Test,Profile_Picker_Shot,Profile_Catalog_Test,Save_Review_Test,Save_Review_Shot,Save_Review_Projection_Test,Frame_Pacer_Test,Guide_Shortcuts_Test,Click_Matrix_Test,Market_Outlook_Test,Market_Outlook_Shot,Localized_Panels_Test,Localized_Panels_Shot,Idle_Pacer_Test,Locale_Start_Test,Locale_Start_Shot,Panel_Pin_Test,Panel_Pin_Shot,Panel_Pin_Pure,Chest_Review_Test,Chest_Review_Shot,Chest_Review_Pure,Studio_Sky_Test,Studio_Sky_Shot,Studio_Sky_Pure,Bag_Search_Test,Bag_Search_Shot,Bag_Search_Pure,Vi_Guide_Large_Test,Vi_Guide_Large_Shot,Vi_Guide_Large_Pure,Journal_Summary_Test,Journal_Summary_Shot,Journal_Summary_Pure,Read_Panel_Dismiss_Test,Read_Panel_Dismiss_Shot,Read_Panel_Dismiss_Pure,Render_Parity_Shot,Render_Parity_Pure,Land_Plan_Pure,Land_Plan_Test,Land_Plan_Shot,Runtime_Input_Test,Runtime_Work_Test,Field_Draft_Pure,Field_Draft_Test,Field_Draft_Shot,Native_DPI_Probe,Runtime_Frame_Test,Town_Errand_Pure,Town_Errand_Test,Town_Errand_Shot,Graphics_Host_Probe,End_To_End_Town,End_To_End_Studio,End_To_End_Profile,End_To_End_Reopen,End_To_End_Language,Modal_Persistence_Test,Field_Prep_Pure,Field_Prep_Test,Field_Prep_Shot,Save_Feedback_Test,Farm_Chores_Pure,Farm_Chores_Test,Farm_Chores_Shot,Combined_Reload,Combined_Reload_Reopen,Combined_Rehome,Combined_Rehome_Reopen,Combined_Chores,Combined_Pouch,Combined_Fertilizer,Combined_Modal_F8,Combined_Terminal,Farm_World_Access_Test,Town_Details_Shot,Farm_Follow_Pure,Farm_Follow_Test,Farm_Follow_Shot,Player_Character_Test,Market_Supply_Save_Write,Market_Supply_Save_Read,Item_Icon_Art_Test,Object_Atlas_Fixture,Object_Cull_Fixture,Chest_View_Fixture,Farm_Objects_Fixture,Town_Civic_Test,Crop_Sheets_Fixture,UI_Objects_Fixture}
Options :: struct {mode:Run_Mode,w,h:i32,reduced_motion:bool,demo_mode:bool,qa_frames:int,no_gamepad:bool,launch_error:Launch_Arg_Error,profile_name:string,practice:bool,keep_unfocused:bool,choose_farm:bool,language:Launch_Language,workarea_dismissed:bool,qa_tree_assets,qa_terrain_assets,qa_crop_assets,qa_chicken_assets,qa_livestock_assets,qa_render_hidden,qa_farm_structures:bool,qa_town_prop:Town_Prop_Site,qa_town_prop_expected:bool}
run_entry :: proc() {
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
    case .Town_Prop_Test: test_town_prop_art(options); return
    case .Town_Civic_Test: test_town_civic_input(options); return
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
    case .Market_Supply_Save_Write: test_market_supply_save_write(); return
    case .Market_Supply_Save_Read: test_market_supply_save_read(); return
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
    case .Player_Character_Test: test_player_character(options); return
    case .Item_Icon_Art_Test: test_item_icon_ui(options); return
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
    case .Object_Atlas_Fixture: qa_object_atlas_fixture(options); return
    case .Object_Cull_Fixture: qa_object_cull_fixture(options); return
    case .Chest_View_Fixture: qa_chest_view_fixture(options); return
    case .Farm_Objects_Fixture: qa_farm_structures_local_fixture(options); return
    case .Crop_Sheets_Fixture: qa_crop_r5_sheets_fixture(options); return
    case .UI_Objects_Fixture: qa_r5_ui_objects(options); return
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
        prior_mode:=o.mode
        switch a {
        case "--help","-h": o.mode=.Help
        case "--version": o.mode=.Version
        case "--reduced-motion": o.reduced_motion=true
        case "--demo": o.demo_mode=true
        case "--no-gamepad": o.no_gamepad=true
        case "--test": o.mode=.Test
        case "--test-demo": o.mode=.Demo_Test
        case "--test-town-prop-art": o.mode=.Town_Prop_Test;o.qa_town_prop_expected=true
        case "--test-town-prop-fallback": o.mode=.Town_Prop_Test;o.qa_town_prop_expected=false
        case "--test-town-civic-hidden": o.mode=.Town_Civic_Test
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
        case "--qa-render-parity-hidden": o.mode=.Render_Parity_Shot; o.qa_render_hidden=true
        case "--test-render-parity-pure": o.mode=.Render_Parity_Pure
        case "--test-object-atlas-hidden": o.mode=.Object_Atlas_Fixture
        case "--test-object-cull-hidden": o.mode=.Object_Cull_Fixture
        case "--test-chest-view-hidden": o.mode=.Chest_View_Fixture
        case "--test-farm-objects-hidden": o.mode=.Farm_Objects_Fixture
        case "--test-r5-crop-sheets-hidden": o.mode=.Crop_Sheets_Fixture
        case "--test-r5-ui-objects-hidden": o.mode=.UI_Objects_Fixture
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
        case "--test-player-character": o.mode=.Player_Character_Test
        case "--test-item-icon-art": o.mode=.Item_Icon_Art_Test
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
        case "--test-focus-assist-hidden": o.mode=.Focus_Assist_Test; o.qa_render_hidden=true
        case "--qa-focus-assist": o.mode=.Focus_Assist_Shot
        case "--test-farm-chest": o.mode=.Chest_Test
        case "--qa-farm-chest": o.mode=.Chest_Shot
        case "--test-save-migration-v4": o.mode=.MigrationV4_Test
        case "--test-save-migration-v4-read": o.mode=.MigrationV4_Read
        case "--test-market-supply-save-write": o.mode=.Market_Supply_Save_Write
        case "--test-market-supply-save-read": o.mode=.Market_Supply_Save_Read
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
        case "--qa-tree-assets": o.qa_tree_assets=true
        case "--qa-farm-structures": o.qa_farm_structures=true
        case "--qa-terrain-assets": o.qa_terrain_assets=true
        case "--qa-crop-assets": o.qa_crop_assets=true
        case "--qa-chicken-assets": o.qa_chicken_assets=true
        case "--qa-livestock-assets": o.qa_livestock_assets=true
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
            if strings.has_prefix(a,"--qa-town-prop=") {
                site,ok:=town_prop_site_parse(a[len("--qa-town-prop="):])
                if ok {o.qa_town_prop=site} else {launch_invalid(&o,.Unknown)}
            } else if a=="--profile" || strings.has_prefix(a,"--profile=") {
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
        if launch_information_conflict(prior_mode,o.mode) {launch_invalid(&o,.Diagnostic_Conflict)}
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
print_help :: proc(language:Launch_Language=.Stored) {
    fmt.println("Cozy Hollow Farm",GAME_VERSION)
    if language==.Vietnamese {
        fmt.println("Mở game: cozy_farm.exe [--width=1280] [--height=720] [--lang=vi]")
        fmt.println("Ngôn ngữ của lượt này: --lang=vi hoặc --lang=en. Đổi lâu dài trong F4.")
    } else {fmt.println("Locale : --lang=en or --lang=vi for this launch only; save a preference in F4.")}
    fmt.println("Launch : cozy_farm.exe [--width=1280] [--height=720]")
    fmt.println("Demo   : cozy_farm.exe --demo (does not read or write progress)")
    fmt.println("Focus  : Pauses when switching windows. --keep-running-unfocused opts out.")
    fmt.println("Learn  : --practice opens five isolated lessons, without saves or profiles.")
    fmt.println("Motion : cozy_farm.exe --reduced-motion (also toggle with F7)")
    fmt.println("View   : Esc pause, Z overview, O Photo Studio, F2 photo, F11 borderless. --no-gamepad disables controller.")
    fmt.println("Profile: --profile=garden uses separate progress, or --choose-farm opens a picker.")
    fmt.println("Panels : C planting calendar; F12 save health; F4 preferences; K workshop compost; J artisan pantry; V Vietnamese guide; U seasonal festivals; G courier orders; N walking line to map pin; B farmhouse chest; Tab choose a nearby target; Y animal care; F control reference.")
    fmt.println("Save   : F5 save | F6 export | F8 recover backup | F9 reload")
    fmt.println("Test   : python tools/qa.py (uses isolated saves and screenshot folders)")
    fmt.println("Town QA: --qa-town-details uses a synthetic farm and renders Daybook, Stock, Errands and Roadmap.")
}
