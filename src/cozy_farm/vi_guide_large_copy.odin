package cozy_farm_runtime

import "core:strings"

// Names the action offered by Tab / RB, not the current font size.
vi_guide_scale_label :: proc(large:bool)->string {
    if large do return "Tab/RB: Chữ nhỏ"
    return "Tab/RB: Chữ lớn"
}

vi_guide_large_footer :: proc()->string {
    return VI_GUIDE_READER_FOOTER
}

test_vi_guide_large_copy :: proc() {
    normal,large:=vi_guide_scale_label(false),vi_guide_scale_label(true)
    footer:=vi_guide_large_footer()
    test_require(normal=="Tab/RB: Chữ lớn" && large=="Tab/RB: Chữ nhỏ" &&
        strings.contains(footer,"Trái/phải hoặc chuột: đổi mục") &&
        strings.contains(VI_GUIDE_PAGE_EXTRA,"Lên/xuống") && strings.contains(VI_GUIDE_PAGE_EXTRA,"cuộn trong khung") &&
        strings.contains(footer,"V/Esc/B: đóng"),
        "Vietnamese Guide distinguishes the size toggle, category, page and close controls")

    lines:=[3]string{normal,large,footer}
    fits:=true
    for line in lines {
        fits=fits && vi_supported(line) && vi_width(line,14)<=790 && vi_width(line,16)<=790
    }
    test_require(fits,"Vietnamese Guide scale labels and footer use supported glyphs and fit 790 px")
}
