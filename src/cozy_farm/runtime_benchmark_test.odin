package cozy_farm_runtime

import "core:testing"

// root-odin-test: benchmark_samples_reject_broken_clock
benchmark_samples_reject_broken_clock :: proc(t:^testing.T) {
    nan:=transmute(f64)u64(0x7ff8000000000000)
    inf:=transmute(f64)u64(0x7ff0000000000000)
    good:=[3]f64{0.01,0.03,0.5}
    negative:=[2]f64{0.55,-0.01}
    zero:=[2]f64{0.54,0}
    broken:=[3]f64{0.01,0.03,nan}
    testing.expect(t,frame_metrics_valid(good[:],0.54), "real hitches remain in percentile samples")
    testing.expect(t,!frame_metrics_valid(good[:],0.55) && !frame_metrics_valid(good[:],inf),
        "invalid time span or drift is never counted as performance")
    testing.expect(t,!frame_metrics_valid(broken[:],0.54) &&
        !frame_metrics_valid(negative[:],0.54) && !frame_metrics_valid(zero[:],0.54),
        "nonfinite and nonincreasing clock samples fail rather than skewing benchmark")
}
