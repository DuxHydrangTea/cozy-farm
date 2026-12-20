package cozy_farm_runtime

import "core:fmt"
import "core:testing"
import rl "vendor:raylib"

PHOTO_VI_TITLE :: "PHÒNG ẢNH"
photo_vi_controls :: proc(pad:bool)->(move,actions:string) {
    if pad {
        return "Cần trái: lia   LT/RT: thu/phóng   RB: đổi cảnh",
            "LB: ánh sáng   X: bầu trời   R3: khung   A: chụp   B: đóng"
    }
    return "WASD/mũi tên: lia   Cuộn/-/=: zoom   Tab: cảnh   Home: về gốc",
        "T: sáng   Y: trời   H: khung   F2: chụp   F11: tràn màn   O/Esc: đóng"
}

photo_overlay_vi_subject :: proc(label:cstring)->string {
    if label!=nil {
        switch string(label) {
        case "Farmhouse": return "Nhà nông trại"
        case "Crop field": return "Ruộng"
        case "Ripe crops": return "Nông sản đã chín"
        case "Planted field": return "Ruộng đã trồng"
        case "Cow pasture": return "Đồng cỏ bò"
        case "Sheep pen": return "Chuồng cừu"
        case "Apiary": return "Trại ong"
        case "Festival guests": return "Khách lễ hội"
        case "Mira": return "Mira"
        case "Theo": return "Theo"
        case "Henhouse": return "Chuồng gà"
        case "Duck pond": return "Ao vịt"
        case "Workshop": return "Xưởng"
        case "Fountain Plaza": return "Quảng trường"
        case "Harvest Market": return "Chợ nông sản"
        case "Seed Shop": return "Quầy hạt giống"
        case "Recipe Stall": return "Quầy công thức"
        }
    }
    return "Tự do"
}

photo_overlay_vi_light :: proc(label:cstring)->string {
    if label!=nil {
        switch string(label) {
        case "Dawn": return "Bình minh"
        case "Noon": return "Giữa trưa"
        case "Dusk": return "Chạng vạng"
        case "Night": return "Ban đêm"
        }
    }
    return "Hiện tại"
}

photo_overlay_vi_weather :: proc(day:int,mode:Studio_Weather,short:=false)->string {
    prefix:="Trời thật"
    if mode>=.Clear && mode<=.Flurries {prefix="Trời thử"}
    return fmt.tprintf("%s: %s",prefix,locale_hud_forecast(studio_weather_resolve(day,mode),short))
}

photo_overlay_vi_size :: proc(label:string,width:f32,size:i32)->i32 {
    fitted:=size
    for fitted>11 && f32(vi_width(label,fitted))>width {fitted-=1}
    if f32(vi_width(label,fitted))>width {return 0}
    return fitted
}

photo_overlay_vi_center :: proc(label:string,r:rl.Rectangle,y:f32,start:i32,ink:rl.Color) {
    size:=photo_overlay_vi_size(label,r.width,start)
    if size==0 {return}
    vi_draw(label,i32(r.x+(r.width-f32(vi_width(label,size)))*0.5),i32(y),size,ink)
}

photo_overlay_draw_vi :: proc(g:^Game,l:Photo_Overlay_Layout,camera:rl.Camera2D,label,lighting:cstring,mode:Studio_Weather) {
    r:=l.header
    ink,accent:=art_cream,art_gold
    if g.high_contrast {ink,accent=SCENERY_HC_WHITE,SCENERY_HC_WHITE}
    photo_overlay_plate(r,g.high_contrast)
    vi_draw(PHOTO_VI_TITLE,i32(r.x)+14,i32(r.y)+4,20,ink)
    zoom:=fmt.tprintf("Zoom %.2fx",camera.zoom)
    zoom_px:=vi_width(zoom,14)
    vi_draw(zoom,i32(r.x+r.width)-14-zoom_px,i32(r.y)+8,14,accent)
    slot:=photo_overlay_sky_slot(r,f32(vi_width(PHOTO_VI_TITLE,20)),f32(zoom_px))
    sky:=photo_overlay_vi_weather(g.day,mode)
    if f32(vi_width(sky,14))>slot.width {sky=photo_overlay_vi_weather(g.day,mode,true)}
    photo_overlay_vi_center(sky,slot,slot.y-5,14,accent)
    subject:=fmt.tprintf("Cảnh: %s",photo_overlay_vi_subject(label))
    lights:=fmt.tprintf("Ánh sáng: %s",photo_overlay_vi_light(lighting))
    subj_size:=photo_overlay_vi_size(subject,r.width*0.53-20,14)
    light_size:=photo_overlay_vi_size(lights,r.width*0.43-12,14)
    if subj_size>0 {vi_draw(subject,i32(r.x)+14,i32(r.y)+32,subj_size,ink)}
    if light_size>0 {vi_draw(lights,i32(r.x+r.width)-14-vi_width(lights,light_size),i32(r.y)+32,light_size,ink)}
    photo_overlay_plate(l.footer,g.high_contrast)
    inside:=rl.Rectangle{l.footer.x+10,l.footer.y,l.footer.width-20,l.footer.height}
    move,actions:=photo_vi_controls(pad_hint_ready())
    photo_overlay_vi_center(move,inside,l.footer.y+2,14,ink)
    photo_overlay_vi_center(actions,inside,l.footer.y+24,14,ink)
}

// root-odin-test: photo_overlay_locale_weather_fit_test
photo_overlay_locale_weather_fit_test :: proc(t:^testing.T) {
    view:=photo_overlay_layout(960,600)
    slot:=photo_overlay_sky_slot(view.header,f32(vi_width(PHOTO_VI_TITLE,20)),f32(vi_width("Zoom 2.80x",14)))
    safe:=vi_supported(PHOTO_VI_TITLE)
    modes:=[2]bool{false,true}
    for pad in modes {
        move,actions:=photo_vi_controls(pad)
        safe=safe && vi_supported(move) && photo_overlay_vi_size(move,view.footer.width-20,14)>=13 &&
            vi_supported(actions) && photo_overlay_vi_size(actions,view.footer.width-20,14)>=13
    }
    for day in 1..=(4*DAYS_PER_SEASON) {
        for mode in Studio_Weather {
            sky:=photo_overlay_vi_weather(day,mode)
            safe=safe && vi_supported(sky) &&
                (photo_overlay_vi_size(sky,slot.width,14)>0 ||
                 photo_overlay_vi_size(photo_overlay_vi_weather(day,mode,true),slot.width,14)>0)
        }
    }
    testing.expect(t,safe && photo_overlay_vi_weather(3,.Live)=="Trời thật: Mưa" &&
        photo_overlay_vi_weather(1,.Rain)=="Trời thử: Mưa" &&
        photo_overlay_vi_subject("Henhouse")=="Chuồng gà" && photo_overlay_vi_light("Dusk")=="Chạng vạng")
}
