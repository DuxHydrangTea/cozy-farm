package cozy_farm_runtime

Precise_Time :: struct {value:f64, shown:f32, known:bool}
Plot_Timing :: struct {crop:Crop, sample:Precise_Time}
Ration_Timing :: struct {kind:Beast, sample:Precise_Time, progress:f32}
World_Timing :: struct {clock:Precise_Time, plots:[36]Plot_Timing, rations:[20]Ration_Timing}

// Game fields are the public/persisted projection. Rebase when a gameplay
// operation changes one, instead of carrying a residual across that edit.
timing_exact :: proc(t:^Precise_Time,visible:f32)->f64 {
    return t.value if t.known && t.shown==visible else f64(visible)
}

timing_publish :: proc(t:^Precise_Time,value:f64)->f32 {
    t^={value=value,shown=f32(value),known=true}
    return t.shown
}
