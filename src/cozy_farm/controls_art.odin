package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

controls_chip_size_ok :: proc(w,h:f32) -> bool {
    return w>=16 && w<=512 && h>=12 && h<=512
}

controls_icon_keys :: proc(x,y,w,h:f32,ink,cut:rl.Color) {
    gap:=max(1.3,h*0.091)
    key:=min(h,(w-gap)*0.5)
    body_edge:=max(0.85,key*0.13)
    left:=x-key-gap*0.5
    right:=x+gap*0.5
    y0:=y-key*0.50
    keys:=[2]f32{left,right}
    for x0 in keys {
        art_round(x0,y0,key,key,0.24,ink)
        art_round(x0+body_edge,y0+body_edge,key-2*body_edge,key-2*body_edge,0.24,cut)
    }
    art_line(left+key*0.27,y,left+key*0.72,y,max(0.95,key*0.14),ink)
    rx:=right+key*0.50
    art_line(rx-key*0.19,y+key*0.12,rx,y-key*0.08,max(0.95,key*0.14),ink)
    art_line(rx,y-key*0.08,rx+key*0.19,y+key*0.12,max(0.95,key*0.14),ink)
}

controls_icon_pad :: proc(x,y,w,h:f32,ink,cut:rl.Color) {
    edge:=max(0.82,h*0.11)
    l,t:=x-w/2,y-h/2
    art_round(l,t,w,h,0.72,ink)
    art_round(l+edge,t+edge,w-2*edge,h-2*edge,0.72,cut)
    cx:=x-w*0.21
    arm:=h*0.20
    width:=max(0.95,h*0.14)
    art_line(cx-arm,y,cx+arm,y,width,ink)
    art_line(cx,y-arm,cx,y+arm,width,ink)
    art_dot(x+w*0.16,y+h*0.12,max(0.75,h*0.107),ink)
    art_dot(x+w*0.28,y-h*0.12,max(0.75,h*0.107),ink)
}

// Centered badge: keyboard vs pad is legible from silhouette and the active
// underline remains visible even when the user chooses a monochrome palette.
controls_input_chip :: proc(x,y,w,h:f32,pad,active,contrast:bool) {
    if !controls_chip_size_ok(w,h) {return}
    frame,fill,ink:=art_deep,art_cream,art_deep
    if active {fill=art_gold}
    if contrast {
        frame=SCENERY_HC_WHITE
        if active {fill,ink=SCENERY_HC_WHITE,SCENERY_HC_INK}
        else {fill,ink=SCENERY_HC_INK,SCENERY_HC_WHITE}
    }
    edge:=max(1.0,min(w,h)*0.075)
    left,top:=x-w/2,y-h/2
    art_round(left,top,w,h,0.52,frame)
    art_round(left+edge,top+edge,w-2*edge,h-2*edge,0.48,fill)
    gw:=min(w*0.74,h*1.55)
    gh:=min(h*0.55,gw*0.74)
    cy:=y-h*0.045
    if pad {controls_icon_pad(x,cy,gw,gh,ink,fill)}
    else {controls_icon_keys(x,cy,gw,gh,ink,fill)}
    if active {art_line(x-w*0.105,y+h*0.348,x+w*0.105,y+h*0.348,max(1.0,min(w,h)*0.052),ink)}
}

// root-odin-test: controls_chip_headless_test
controls_chip_headless_test :: proc(t:^testing.T) {
    testing.expect(t,controls_chip_size_ok(34,20) && controls_chip_size_ok(16,12),
                     "menu badge supports compact keyboard/controller sizes")
    testing.expect(t,!controls_chip_size_ok(14,11) && !controls_chip_size_ok(-20,20) &&
                     !controls_chip_size_ok(30,transmute(f32)u32(0x7fc00000)),
                     "invalid or too-small bounds never submit geometry")
}

