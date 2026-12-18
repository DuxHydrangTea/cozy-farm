package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Photo_Overlay_Layout :: struct {
    header,footer:rl.Rectangle,
    left,top,right,bottom:f32,
}

photo_overlay_layout :: proc(w,h:f32) -> Photo_Overlay_Layout {
    width:=min(w-44,554)
    feet:=min(w-44,704)
    y,fy:=f32(16),h-85
    return {
        header={(w-width)/2,y,width,57},
        footer={(w-feet)/2,fy,feet,69},
        left=25,top=y+71,right=w-25,bottom=fy-12,
    }
}

photo_overlay_plate :: proc(r:rl.Rectangle,contrast:bool) {
    if contrast {
        scenery_hc_card(r.x,r.y,r.width,r.height,0.32)
        return
    }
    art_round(r.x,r.y+3,r.width,r.height,0.28,rl.Fade(art_ink,0.26))
    art_round(r.x,r.y,r.width,r.height,0.28,rl.Fade(art_deep,0.92))
}

photo_overlay_frame :: proc(layout:Photo_Overlay_Layout,contrast:bool) {
    l,t,r,b:=layout.left,layout.top,layout.right,layout.bottom
    if r-l<90 || b-t<70 {return}
    line:=rl.Fade(art_cream,0.19)
    corner:=rl.Fade(art_cream,0.64)
    shadow:=rl.Fade(art_ink,0.35)
    if contrast {
        line=rl.Fade(SCENERY_HC_WHITE,0.30)
        corner=rl.Fade(SCENERY_HC_WHITE,0.87)
        shadow=rl.Fade(SCENERY_HC_INK,0.48)
    }
    for i in 1..=2 {
        f:=f32(i)/3
        x,y:=l+(r-l)*f,t+(b-t)*f
        art_line(x,t,x,b,1,line)
        art_line(l,y,r,y,1,line)
    }
    for iy in 0..=1 {
        for ix in 0..=1 {
            x:=l if ix==0 else r
            y:=t if iy==0 else b
            dx:=f32(20) if ix==0 else -20
            dy:=f32(20) if iy==0 else -20
            art_line(x,y,x+dx,y,3.8,shadow)
            art_line(x,y,x,y+dy,3.8,shadow)
            art_line(x,y,x+dx,y,1.8,corner)
            art_line(x,y,x,y+dy,1.8,corner)
        }
    }
}

photo_overlay_clip :: proc(dst:[]u8,label:cstring,width:f32) -> cstring {
    if label==nil {return ""}
    n:=copy(dst[:len(dst)-1],string(label))
    shown:=cstring(&dst[0])
    for n>3 && f32(rl.MeasureText(shown,15))>width {
        n-=1
        dst[n-3]='.'
        dst[n-2]='.'
        dst[n-1]='.'
        dst[n]=0
    }
    return shown
}

STUDIO_WEATHER_FOOTER :: "T/LB Light  Y/X Sky  H/R3 HUD  F2/A Photo  F11 Borderless  O/Esc/B Exit"
STUDIO_WEATHER_FOOTER_SHORT :: "Y/X Sky   H/R3 Overlay   F2/A Photo   F11 Borderless   O/Esc/B Close"

photo_overlay_has_sky :: proc(sky:cstring) -> bool {
    return sky!=nil && len(string(sky))>0
}

photo_overlay_sky_slot :: proc(r:rl.Rectangle,left_text,right_text:f32) -> rl.Rectangle {
    left:=r.x+28+left_text
    right:=r.x+r.width-28-right_text
    return {left,r.y+13,max(0,right-left),15}
}

photo_overlay_sky_header :: proc(r:rl.Rectangle,zoom_text,sky:cstring,accent:rl.Color) {
    if !photo_overlay_has_sky(sky) || len(string(sky))>56 {return}
    slot:=photo_overlay_sky_slot(r,f32(rl.MeasureText("PHOTO STUDIO",20)),f32(rl.MeasureText(zoom_text,15)))
    if slot.width<42 {return}
    out:[68]u8
    fmt.bprintf(out[:67],"Sky / %s",string(sky))
    text:=cstring(&out[0])
    if f32(rl.MeasureText(text,14))<=slot.width {
        art_center(text,slot.x+slot.width*0.5,slot.y,14,accent)
    }
}

photo_overlay_weather_controls :: proc(r:rl.Rectangle,ink:rl.Color) {
    limit:=r.width-20
    text:cstring=STUDIO_WEATHER_FOOTER
    size:i32=14
    for size>12 && f32(rl.MeasureText(text,size))>limit {size-=1}
    if f32(rl.MeasureText(text,size))>limit {text=STUDIO_WEATHER_FOOTER_SHORT}
    if f32(rl.MeasureText(text,size))<=limit {
        art_center(text,r.x+r.width/2,r.y+26,size,ink)
    }
}
photo_overlay_header :: proc(r:rl.Rectangle,camera:rl.Camera2D,label,lighting:cstring,contrast:bool,sky:cstring="") {
    photo_overlay_plate(r,contrast)
    ink:=art_cream
    accent:=art_gold
    if contrast {ink=SCENERY_HC_WHITE;accent=SCENERY_HC_WHITE}
    art_text("PHOTO STUDIO",r.x+14,r.y+9,20,ink)
    zoom:[22]u8
    fmt.bprintf(zoom[:21],"ZOOM %.2fx",camera.zoom)
    zoom_text:=cstring(&zoom[0])
    art_text(zoom_text,r.x+r.width-14-f32(rl.MeasureText(zoom_text,15)),r.y+13,15,accent)
    if photo_overlay_has_sky(sky) {photo_overlay_sky_header(r,zoom_text,sky,accent)}
    subject_name:=label
    light_name:=lighting
    if label==nil || len(string(label))==0 {subject_name="Free frame"}
    if lighting==nil || len(string(lighting))==0 {light_name="Live light"}
    subject: [92]u8
    light: [78]u8
    fmt.bprintf(subject[:91],"Subject / %s",string(subject_name))
    fmt.bprintf(light[:77],"Light / %s",string(light_name))
    subject_clip: [92]u8
    light_clip: [78]u8
    lhs:=photo_overlay_clip(subject_clip[:],cstring(&subject[0]),r.width*0.58-20)
    rhs:=photo_overlay_clip(light_clip[:],cstring(&light[0]),r.width*0.40-12)
    art_text(lhs,r.x+14,r.y+34,15,ink)
    art_text(rhs,r.x+r.width-14-f32(rl.MeasureText(rhs,15)),r.y+34,15,ink)
}

photo_overlay_footer :: proc(r:rl.Rectangle,contrast:bool,sky_preview:=false) {
    photo_overlay_plate(r,contrast)
    ink:=SCENERY_HC_WHITE if contrast else art_cream
    x:=r.x+r.width/2
    art_center("WASD/Arrows/Stick: Pan    Wheel/-/=/LT/RT: Zoom    Tab/RB: Subject    Home: Reset view",x,r.y+7,14,ink)
    if sky_preview {photo_overlay_weather_controls(r,ink)}
    else {art_center("T/LB Light   H/R3 Overlay   F2/A Photo   F11 Borderless   O/Esc/B Close",x,r.y+26,14,ink)}
}

// Only the Photo Studio frame calls this. Captures render the scene without it.
photo_overlay_draw :: proc(g:^Game,camera:rl.Camera2D,label,lighting:cstring,sky_mode:Studio_Weather,light:f32) {
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    layout:=photo_overlay_layout(w,h)
    photo_overlay_frame(layout,g.high_contrast)
    if g.vi_ui {
        photo_overlay_draw_vi(g,layout,camera,label,lighting,sky_mode)
    } else {
        sky:=studio_weather_label(g.day,sky_mode)
        photo_overlay_header(layout.header,camera,label,lighting,g.high_contrast,sky)
        photo_overlay_footer(layout.footer,g.high_contrast,photo_overlay_has_sky(sky))
    }
    studio_scenic_tip_draw(g,layout.footer,light,sky_mode)
}


test_studio_weather_overlay :: proc() {
    sizes:=[4]rl.Vector2{{960,600},{1280,720},{1600,900},{1920,1080}}
    safe:=true
    for viewport in sizes {
        l:=photo_overlay_layout(viewport.x,viewport.y)
        r:=l.header
        slot:=photo_overlay_sky_slot(r,170,126)
        safe=safe && slot.x>=r.x+184 && slot.x+slot.width<=r.x+r.width-140 &&
            slot.y+slot.height<r.y+34 && slot.width>=f32(vi_width("Sky / Live weather",14)) &&
            vi_width(STUDIO_WEATHER_FOOTER,14)<=i32(l.footer.width-20)
    }
    squeezed:=photo_overlay_sky_slot({0,0,170,57},130,65)
    test_require(safe && squeezed.width==0 && !photo_overlay_has_sky(nil) &&
        !photo_overlay_has_sky("") && photo_overlay_has_sky("Rain"),
        "Studio weather labels fit four viewports and stay off without a preview label")
}