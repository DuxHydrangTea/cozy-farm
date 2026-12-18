package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

// Pure render guard regression: no screen, Raylib drawing, save, or settings access.
test_draw_view_guard :: proc() {
    camera := rl.Camera2D{offset = {200, 100}, target = {1000, 600}, zoom = 2}
    view := draw_view(camera, 800, 500)
    test_require(view.valid && view.left == 900 && view.top == 550 && view.right == 1300 && view.bottom == 800,
                 "zero-rotation inverse camera produces exact unpadded world corners")

    overview := rl.Camera2D{offset = {400, 250}, target = {800, 500}, zoom = 0.5}
    whole := draw_view(overview, 800, 500)
    test_require(whole.valid && whole.left == 0 && whole.top == 0 && whole.right == 1600 && whole.bottom == 1000,
                 "zoomed-out overview maps the whole world without changing the bounds")
    test_require(draw_view(camera, 2, 2).valid, "two-pixel extent is accepted at both minimum dimensions")
    test_draw_view_edges(view)
    test_draw_view_fallback(camera, view)
    fmt.println("QA_TEST_PASS")
}

test_draw_view_edges :: proc(view: Draw_View) {
    test_require(draw_view_hits(view, 1000, 600, 1020, 620) && draw_view_hits(view, 850, 500, 1400, 900),
                 "contained rectangles and rectangles covering the viewport both render")
    test_require(draw_view_hits(view, 850, 590, 900, 620) && draw_view_hits(view, 1300, 590, 1340, 620) &&
                 draw_view_hits(view, 1000, 530, 1030, 550) && draw_view_hits(view, 1000, 800, 1030, 830),
                 "exact tangency at all four camera edges is included")
    test_require(draw_view_hits(view, 850, 590, 898, 620) && draw_view_hits(view, 1302, 590, 1340, 620) &&
                 draw_view_hits(view, 1000, 530, 1030, 548) && draw_view_hits(view, 1000, 802, 1030, 830),
                 "the two-world-pixel margin is inclusive on all four edges")
    test_require(!draw_view_hits(view, 850, 590, 897.875, 620) && !draw_view_hits(view, 1302.125, 590, 1340, 620) &&
                 !draw_view_hits(view, 1000, 530, 1030, 547.875) && !draw_view_hits(view, 1000, 802.125, 1030, 830),
                 "rectangles strictly outside the two-pixel margin are culled on all sides")
    test_require(draw_view_hits(view, 890, 540, 898, 548) && !draw_view_hits(view, 890, 540, 897, 548),
                 "diagonal tangency needs both conservative coordinate overlaps")
}

test_draw_view_fallback :: proc(base: rl.Camera2D, valid: Draw_View) {
    nan := transmute(f32)u32(0x7fc00000)
    infinity := transmute(f32)u32(0x7f800000)
    largest := transmute(f32)u32(0x7f7fffff)
    test_require(!draw_view(base, 1, 500).valid && !draw_view(base, 800, 1).valid &&
                 !draw_view(base, 0, 500).valid && !draw_view(base, 800, -1).valid,
                 "tiny and nonpositive render dimensions disable culling")
    test_require(!draw_view(base, nan, 500).valid && !draw_view(base, 800, infinity).valid,
                 "nonfinite render dimensions disable culling")

    changed := base
    changed.zoom = 0.025
    min_ok := draw_view(changed, 800, 500).valid
    changed.zoom = 16
    test_require(min_ok && draw_view(changed, 800, 500).valid, "declared zoom limits are inclusive")
    invalid_zoom := [6]f32{0, -2, 0.0249, 16.01, nan, infinity}
    for value in invalid_zoom {
        changed = base; changed.zoom = value
        test_draw_view_full(draw_view(changed, 800, 500), "invalid zoom keeps full drawing")
    }
    changed = base; changed.rotation = 0.01
    test_draw_view_full(draw_view(changed, 800, 500), "even slight rotation keeps full drawing")
    changed.rotation = nan
    test_draw_view_full(draw_view(changed, 800, 500), "nonfinite rotation keeps full drawing")
    changed = base; changed.offset.x = nan
    test_draw_view_full(draw_view(changed, 800, 500), "nonfinite offset keeps full drawing")
    changed = base; changed.target.y = infinity
    test_draw_view_full(draw_view(changed, 800, 500), "nonfinite target keeps full drawing")
    changed = base; changed.target.x = largest
    test_draw_view_full(draw_view(changed, 800, 500), "finite camera coordinates outside the supported range keep full drawing")
    changed = base; changed.target.x = 1.0e8; changed.offset.x = -1.0e8; changed.zoom = 0.025
    test_draw_view_full(draw_view(changed, 800, 500), "derived corners beyond the safe world range keep full drawing")
    changed = base; changed.target.x = 9.0e7; changed.offset.x = 0; changed.zoom = 16
    test_draw_view_full(draw_view(changed, 2, 2), "precision-collapsed inverse viewport keeps full drawing")

    test_require(draw_view_hits(valid, 1600, 100, 1500, 120) &&
                 draw_view_hits(valid, 1500, 120, 1600, 100) &&
                 draw_view_hits(valid, nan, 100, 1600, 120) &&
                 draw_view_hits(valid, 1500, 100, 1600, infinity),
                 "invalid or reversed rectangle bounds fail open with any valid viewport")
    invalid_view := valid
    invalid_view.left = invalid_view.right + 1
    test_require(draw_view_hits(invalid_view, 1500, 100, 1600, 120), "malformed marked-valid viewport also fails open")
}

test_draw_view_full :: proc(view: Draw_View, label: string) {
    test_require(!view.valid && draw_view_hits(view, 9900, 9900, 9910, 9910), label)
}
