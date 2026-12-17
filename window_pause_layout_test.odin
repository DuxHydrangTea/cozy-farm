package cozy_farm

import "core:math"
import "core:testing"
import rl "vendor:raylib"

// Mirror the current pause overlay's integer centering and fixed margins;
// measuring Vietnamese glyph advances does not open a Raylib window.
window_pause_layout_fits :: proc(w,h:i32) -> bool {
    x,y:=(w-580)/2,(h-208)/2
    if x<16 || y<16 || x+580>w-16 || y+208>h-16 {return false}
    center_x,center_y:=2*x+580,2*y+208
    if abs(center_x-w)>1 || abs(center_y-h)>1 {return false}
    left,right:=x+34,x+546
    button_y,button_h:=y+131,i32(47)
    return right-left==512 && left>=x && right<=x+580 &&
           button_y>=y && button_y+button_h<=y+208
}

window_pause_layout_copy_fits :: proc() -> bool {
    title:="ĐÃ TẠM DỪNG"
    body:=WINDOW_PAUSE_VI_BODY
    resume:="Enter / A hoặc nhấp chuột để tiếp tục"
    away:="Quay lại cửa sổ này trước"
    if !vi_supported(title) || !vi_supported(body) || !vi_supported(resume) || !vi_supported(away) {
        return false
    }
    // Body uses the full 512px content width; the inset action label has 476px.
    if vi_width(title,27)>512 || vi_width(body,16)>512 ||
       vi_width(resume,18)>476 || vi_width(away,18)>476 {return false}
    return 23+vi_line_height(27)<73 && 73+vi_line_height(16)<131 &&
           141+vi_line_height(18)<=131+47 && 131+47<208
}

window_pause_channel_linear :: proc(value:u8) -> f64 {
    c:=f64(value)/255
    return c/12.92 if c<=0.04045 else math.pow((c+0.055)/1.055,2.4)
}
window_pause_text_contrast :: proc(a,b:rl.Color) -> f64 {
    l:=0.2126*window_pause_channel_linear(a.r)+0.7152*window_pause_channel_linear(a.g)+0.0722*window_pause_channel_linear(a.b)
    r:=0.2126*window_pause_channel_linear(b.r)+0.7152*window_pause_channel_linear(b.g)+0.0722*window_pause_channel_linear(b.b)
    return (max(l,r)+0.05)/(min(l,r)+0.05)
}

test_window_pause_layout :: proc() {
    test_require(window_pause_layout_fits(960,600) && window_pause_layout_fits(961,601) &&
        window_pause_layout_fits(1280,720) && window_pause_layout_fits(1920,1080),
        "window-pause/layout box and action button fit compact, odd and standard viewports")
    test_require(window_pause_layout_copy_fits(),
        "window-pause/layout accented title, actual body and both action lines fit their slots")
    test_require(window_pause_text_contrast(BAG_INK,BAG_CREAM)>=4.5 &&
        window_pause_text_contrast(BAG_DEEP,BAG_CREAM)>=4.5,
        "window-pause/layout title, body and inverse action copy have readable contrast")
}

@(test)
window_pause_layout_headless_test :: proc(t:^testing.T) {
    test_window_pause_layout()
}

