package cozy_farm

import "core:strings"

// Names the action offered by Tab / RB, not the current font size.
vi_guide_scale_label :: proc(large:bool)->string {
    if large do return "Tab/RB: cỡ chữ thường"
    return "Tab/RB: cỡ chữ lớn"
}

vi_guide_large_footer :: proc()->string {
    return "Trái/phải: đổi mục | Lên/xuống: lật trang | V/Esc/B: đóng"
}

test_vi_guide_large_copy :: proc() {
    normal,large:=vi_guide_scale_label(false),vi_guide_scale_label(true)
    footer:=vi_guide_large_footer()
    test_require(normal=="Tab/RB: cỡ chữ lớn" && large=="Tab/RB: cỡ chữ thường" &&
        strings.contains(footer,"Trái/phải: đổi mục") &&
        strings.contains(footer,"Lên/xuống: lật trang") &&
        strings.contains(footer,"V/Esc/B: đóng"),
        "Vietnamese Guide distinguishes the size toggle, category, page and close controls")

    lines:=[3]string{normal,large,footer}
    fits:=true
    for line in lines {
        fits=fits && vi_supported(line) && vi_width(line,14)<=790 && vi_width(line,16)<=790
    }
    test_require(fits,"Vietnamese Guide scale labels and footer use supported glyphs and fit 790 px")
}
