package cozy_farm_runtime

import "core:strings"

// These are render targets, not measured or guaranteed frame rates.
idle_pacer_help :: proc(vi:bool)->string {
    if vi {
        return "Rời cửa sổ: tạm dừng, mục tiêu 30 FPS.\nQuay lại: mục tiêu 60 FPS, vẫn tạm dừng.\n--keep-running-unfocused: vẫn chơi, giữ mục tiêu 60 FPS."
    }
    return "Away: paused, 30 FPS render target.\nBack in focus: 60 FPS target, still paused.\n--keep-running-unfocused: keep playing, 60 FPS cap."
}

// Compact paused-overlay copy. The external flag belongs in the longer help.
idle_pacer_overlay :: proc(vi:bool)->string {
    if vi do return "Mục tiêu FPS: rời cửa sổ 30, quay lại 60."
    return "FPS target: 30 when away, 60 in focus."
}

test_idle_pacer_help :: proc() {
    en,vi:=idle_pacer_help(false),idle_pacer_help(true)
    test_require(strings.contains(en,"30 FPS render target") &&
        strings.contains(en,"60 FPS target, still paused") &&
        strings.contains(en,"--keep-running-unfocused: keep playing, 60 FPS cap.") &&
        strings.contains(vi,"mục tiêu 60 FPS, vẫn tạm dừng") &&
        strings.contains(vi,"--keep-running-unfocused: vẫn chơi"),
        "idle pacing help distinguishes render targets, paused controls and the play-through flag")
    away_en,away_vi:=idle_pacer_overlay(false),idle_pacer_overlay(true)
    test_require(vi_supported(en) && vi_supported(vi) && vi_supported(away_en) && vi_supported(away_vi) &&
        vi_width(away_en,15)<=500 && vi_width(away_vi,15)<=500,
        "idle pacing overlay copy fits and uses supported English and Vietnamese glyphs")
}
