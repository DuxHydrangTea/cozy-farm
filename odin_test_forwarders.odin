// Root test compatibility. Keep one forwarder per // root-odin-test marker.
package cozy_farm

import "core:testing"
import game "src/cozy_farm"

@(test)
action_hint_utf8_fit_test :: proc(t:^testing.T) {game.action_hint_utf8_fit_test(t)}

@(test)
bag_menu_device_copy_test :: proc(t:^testing.T) {game.bag_menu_device_copy_test(t)}

@(test)
benchmark_samples_reject_broken_clock :: proc(t:^testing.T) {game.benchmark_samples_reject_broken_clock(t)}

@(test)
commit_gesture_rules_test :: proc(t:^testing.T) {game.commit_gesture_rules_test(t)}

@(test)
commit_localized_outcomes_test :: proc(t:^testing.T) {game.commit_localized_outcomes_test(t)}

@(test)
controller_mouse_hint_test :: proc(t:^testing.T) {game.controller_mouse_hint_test(t)}

@(test)
controls_active_device_copy_test :: proc(t:^testing.T) {game.controls_active_device_copy_test(t)}

@(test)
controls_chip_headless_test :: proc(t:^testing.T) {game.controls_chip_headless_test(t)}

@(test)
controls_contrast_theme_test :: proc(t:^testing.T) {game.controls_contrast_theme_test(t)}

@(test)
controls_localized_rows_fit_test :: proc(t:^testing.T) {game.controls_localized_rows_fit_test(t)}

@(test)
farm_chest_cull_headless_test :: proc(t:^testing.T) {game.farm_chest_cull_headless_test(t)}

@(test)
farm_last_sow_notice_headless_test :: proc(t:^testing.T) {game.farm_last_sow_notice_headless_test(t)}

@(test)
farm_plot_grid_headless_test :: proc(t:^testing.T) {game.farm_plot_grid_headless_test(t)}

@(test)
farm_plot_soil_headless_test :: proc(t:^testing.T) {game.farm_plot_soil_headless_test(t)}

@(test)
farm_structure_art_headless_test :: proc(t:^testing.T) {game.farm_structure_art_headless_test(t)}

@(test)
farm_world_cue_model_test :: proc(t:^testing.T) {game.farm_world_cue_model_test(t)}

@(test)
farm_world_layout_test :: proc(t:^testing.T) {game.farm_world_layout_test(t)}

@(test)
festival_decor_palette_test :: proc(t:^testing.T) {game.festival_decor_palette_test(t)}

@(test)
focus_art_layout_headless_test :: proc(t:^testing.T) {game.focus_art_layout_headless_test(t)}

@(test)
focus_direction_keycap_test :: proc(t:^testing.T) {game.focus_direction_keycap_test(t)}

@(test)
focus_locale_model_test :: proc(t:^testing.T) {game.focus_locale_model_test(t)}

@(test)
focus_opposed_input_test :: proc(t:^testing.T) {game.focus_opposed_input_test(t)}

@(test)
hotbar_localized_compact_test :: proc(t:^testing.T) {game.hotbar_localized_compact_test(t)}

@(test)
hotbar_scroll_notches_test :: proc(t:^testing.T) {game.hotbar_scroll_notches_test(t)}

@(test)
hotbar_selection_guard_test :: proc(t:^testing.T) {game.hotbar_selection_guard_test(t)}

@(test)
hud_amount_policy_test :: proc(t:^testing.T) {game.hud_amount_policy_test(t)}

@(test)
hud_chest_affordance_test :: proc(t:^testing.T) {game.hud_chest_affordance_test(t)}

@(test)
hud_frame_notice_parity_test :: proc(t:^testing.T) {game.hud_frame_notice_parity_test(t)}

@(test)
hud_live_action_state_test :: proc(t:^testing.T) {game.hud_live_action_state_test(t)}

@(test)
hud_named_stall_actions_test :: proc(t:^testing.T) {game.hud_named_stall_actions_test(t)}

@(test)
hud_notice_utf8_model_test :: proc(t:^testing.T) {game.hud_notice_utf8_model_test(t)}

@(test)
hud_starter_binding_test :: proc(t:^testing.T) {game.hud_starter_binding_test(t)}

@(test)
launch_localized_args_test :: proc(t:^testing.T) {game.launch_localized_args_test(t)}

@(test)
launch_notice_compact_test :: proc(t:^testing.T) {game.launch_notice_compact_test(t)}

@(test)
launch_window_fit_test :: proc(t:^testing.T) {game.launch_window_fit_test(t)}

@(test)
local_object_art_status_test :: proc(t:^testing.T) {game.local_object_art_status_test(t)}

@(test)
locale_hud_headless_test :: proc(t:^testing.T) {game.locale_hud_headless_test(t)}

@(test)
map_caption_layout_test :: proc(t:^testing.T) {game.map_caption_layout_test(t)}

@(test)
map_clear_mouse_scope_test :: proc(t:^testing.T) {game.map_clear_mouse_scope_test(t)}

@(test)
map_pin_caption_notice_test :: proc(t:^testing.T) {game.map_pin_caption_notice_test(t)}

@(test)
map_route_locale_test :: proc(t:^testing.T) {game.map_route_locale_test(t)}

@(test)
pantry_chest_priority_copy_test :: proc(t:^testing.T) {game.pantry_chest_priority_copy_test(t)}

@(test)
pantry_fertilizer_capacity_test :: proc(t:^testing.T) {game.pantry_fertilizer_capacity_test(t)}

@(test)
pantry_workshop_limit_copy_test :: proc(t:^testing.T) {game.pantry_workshop_limit_copy_test(t)}

@(test)
pause_guide_return_test :: proc(t:^testing.T) {game.pause_guide_return_test(t)}

@(test)
pause_window_refusal_spec_test :: proc(t:^testing.T) {game.pause_window_refusal_spec_test(t)}

@(test)
photo_overlay_locale_weather_fit_test :: proc(t:^testing.T) {game.photo_overlay_locale_weather_fit_test(t)}

@(test)
photo_receipt_text_test :: proc(t:^testing.T) {game.photo_receipt_text_test(t)}

@(test)
player_precision_walk_test :: proc(t:^testing.T) {game.player_precision_walk_test(t)}

@(test)
practice_icon_headless_test :: proc(t:^testing.T) {game.practice_icon_headless_test(t)}

@(test)
preferences_contrast_layout_test :: proc(t:^testing.T) {game.preferences_contrast_layout_test(t)}

@(test)
preferences_file_status_copy_test :: proc(t:^testing.T) {game.preferences_file_status_copy_test(t)}

@(test)
preferences_snapshot_test :: proc(t:^testing.T) {game.preferences_snapshot_test(t)}

@(test)
profile_picker_art_headless_test :: proc(t:^testing.T) {game.profile_picker_art_headless_test(t)}

@(test)
profile_picker_page_navigation_test :: proc(t:^testing.T) {game.profile_picker_page_navigation_test(t)}

@(test)
profile_picker_slug_feedback_test :: proc(t:^testing.T) {game.profile_picker_slug_feedback_test(t)}

@(test)
rain_road_speed_headless_test :: proc(t:^testing.T) {game.rain_road_speed_headless_test(t)}

@(test)
recent_notice_history_test :: proc(t:^testing.T) {game.recent_notice_history_test(t)}

@(test)
replay_view_matrix_headless_test :: proc(t:^testing.T) {game.replay_view_matrix_headless_test(t)}

@(test)
save_busy_copy_headless_test :: proc(t:^testing.T) {game.save_busy_copy_headless_test(t)}

@(test)
save_feedback_copy_test :: proc(t:^testing.T) {game.save_feedback_copy_test(t)}

@(test)
save_feedback_ring_test :: proc(t:^testing.T) {game.save_feedback_ring_test(t)}

@(test)
save_ui_health_reasons_test :: proc(t:^testing.T) {game.save_ui_health_reasons_test(t)}

@(test)
save_ui_notice_locale_test :: proc(t:^testing.T) {game.save_ui_notice_locale_test(t)}

@(test)
save_ui_profile_copy_test :: proc(t:^testing.T) {game.save_ui_profile_copy_test(t)}

@(test)
scenery_ground_view_headless_test :: proc(t:^testing.T) {game.scenery_ground_view_headless_test(t)}

@(test)
studio_keyboard_zoom_test :: proc(t:^testing.T) {game.studio_keyboard_zoom_test(t)}

@(test)
studio_restore_entry_test :: proc(t:^testing.T) {game.studio_restore_entry_test(t)}

@(test)
terrain_ground_layer_headless_test :: proc(t:^testing.T) {game.terrain_ground_layer_headless_test(t)}

@(test)
terrain_map_grid_headless_test :: proc(t:^testing.T) {game.terrain_map_grid_headless_test(t)}

@(test)
terrain_tile_grid_headless_test :: proc(t:^testing.T) {game.terrain_tile_grid_headless_test(t)}

@(test)
test_frame_pacer_label :: proc(t:^testing.T) {game.test_frame_pacer_label(t)}

@(test)
tool_audio_opt_in_test :: proc(t:^testing.T) {game.tool_audio_opt_in_test(t)}

@(test)
trade_menu_device_copy_test :: proc(t:^testing.T) {game.trade_menu_device_copy_test(t)}

@(test)
trade_navigation_activation_safety_test :: proc(t:^testing.T) {game.trade_navigation_activation_safety_test(t)}

@(test)
trade_refusal_and_receipt_test :: proc(t:^testing.T) {game.trade_refusal_and_receipt_test(t)}

@(test)
trade_season_unlock_copy_test :: proc(t:^testing.T) {game.trade_season_unlock_copy_test(t)}

@(test)
vi_guide_compact_access_test :: proc(t:^testing.T) {game.vi_guide_compact_access_test(t)}

@(test)
vi_layout_headless_test :: proc(t:^testing.T) {game.vi_layout_headless_test(t)}

@(test)
walk_route_art_headless_test :: proc(t:^testing.T) {game.walk_route_art_headless_test(t)}

@(test)
walk_route_eta_headless_test :: proc(t:^testing.T) {game.walk_route_eta_headless_test(t)}

@(test)
walk_route_turn_headless_test :: proc(t:^testing.T) {game.walk_route_turn_headless_test(t)}

@(test)
window_pause_layout_headless_test :: proc(t:^testing.T) {game.window_pause_layout_headless_test(t)}

@(test)
world_ambience_headless_test :: proc(t:^testing.T) {game.world_ambience_headless_test(t)}
