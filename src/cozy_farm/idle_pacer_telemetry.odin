package cozy_farm_runtime

// Report the applied pacing mode, not the FPS measured in the same frame.
idle_pacer_mode_label :: proc(idle,vi:bool) -> string {
    if vi {
        return "Giới hạn 30 FPS khi rời cửa sổ" if idle else "Giới hạn 60 FPS khi cửa sổ được chọn"
    }
    return "30 FPS cap while away" if idle else "60 FPS cap in focus"
}

test_idle_pacer_telemetry :: proc() {
    en_away:=idle_pacer_mode_label(true,false)
    en_focus:=idle_pacer_mode_label(false,false)
    vi_away:=idle_pacer_mode_label(true,true)
    vi_focus:=idle_pacer_mode_label(false,true)
    test_require(en_away=="30 FPS cap while away" && en_focus=="60 FPS cap in focus" &&
        vi_away=="Giới hạn 30 FPS khi rời cửa sổ" && vi_focus=="Giới hạn 60 FPS khi cửa sổ được chọn",
        "pacing telemetry identifies the 30 and 60 FPS caps without promising measured FPS")

    fit:=true
    labels:=[4]string{en_away,en_focus,vi_away,vi_focus}
    for label in labels {
        fit=fit && vi_supported(label) && vi_width(label,16)<=400
    }
    test_require(fit,"all four pacing labels fit a separate 400-pixel diagnostics or pause row")
}
