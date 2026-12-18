package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

Picker_Icon :: enum {Main,Named,New,Protected}

profile_picker_badge_valid :: proc(size:f32,kind:Picker_Icon) -> bool {
    return size>=12 && size<=512 && int(kind)>=int(Picker_Icon.Main) &&
           int(kind)<=int(Picker_Icon.Protected)
}
profile_picker_art_home :: proc(x,y,s:f32,ink,skin:rl.Color) {
    rl.DrawTriangle({x-0.31*s,y-0.02*s},{x+0.31*s,y-0.02*s},{x,y-0.30*s},ink)
    art_round(x-0.218*s,y-0.05*s,0.436*s,0.278*s,0.13,ink)
    art_round(x-0.071*s,y+0.058*s,0.142*s,0.17*s,0.24,skin)
    art_round(x-0.168*s,y+0.021*s,0.066*s,0.083*s,0.21,skin)
    art_round(x+0.101*s,y+0.021*s,0.066*s,0.083*s,0.21,skin)
}
profile_picker_art_tag :: proc(x,y,s:f32,ink,skin:rl.Color) {
    art_round(x-0.146*s,y-0.175*s,0.444*s,0.35*s,0.22,ink)
    rl.DrawTriangle({x-0.302*s,y},{x-0.121*s,y+0.175*s},{x-0.121*s,y-0.175*s},ink)
    art_dot(x-0.148*s,y,max(0.86,0.042*s),skin)
    art_line(x-0.045*s,y-0.058*s,x+0.198*s,y-0.058*s,max(1.05,s*0.037),skin)
    art_line(x-0.045*s,y+0.048*s,x+0.13*s,y+0.048*s,max(1.05,s*0.037),skin)
}
profile_picker_art_new :: proc(x,y,s:f32,ink:rl.Color) {
    radius:=0.259*s
    line:=max(1.25,s*0.057)
    rl.DrawRing({x,y},max(0,radius-line),radius,0,360,24,ink)
    art_line(x-0.129*s,y,x+0.129*s,y,line,ink)
    art_line(x,y-0.129*s,x,y+0.129*s,line,ink)
}
profile_picker_art_lock :: proc(x,y,s:f32,ink,skin:rl.Color) {
    edge:=max(1.15,s*0.051)
    radius:=0.166*s
    rl.DrawRing({x,y-0.058*s},max(0,radius-edge),radius,180,360,21,ink)
    art_round(x-0.221*s,y-0.058*s,0.442*s,0.302*s,0.27,ink)
    art_dot(x,y+0.057*s,max(0.84,0.037*s),skin)
    art_line(x,y+0.07*s,x,y+0.132*s,max(0.86,0.038*s),skin)
}

// Badge center (x,y), playable at menu scale. Silhouette carries the role,
// so normal and grayscale/high-contrast versions have identical meaning.
profile_picker_badge :: proc(x,y,size:f32,kind:Picker_Icon,contrast:=false) {
    if !profile_picker_badge_valid(size,kind) {return}
    ink,skin:=art_deep,art_cream
    switch kind {
    case .Main: skin={229,213,179,255}
    case .Named: skin={194,215,174,255}
    case .New: skin={243,211,153,255}
    case .Protected: skin={239,201,184,255}
    }
    if contrast {ink,skin=SCENERY_HC_INK,SCENERY_HC_WHITE}
    half:=size/2
    edge:=max(1.05,size*0.05)
    art_round(x-half,y-half,size,size,0.34,ink)
    art_round(x-half+edge,y-half+edge,size-2*edge,size-2*edge,0.32,skin)
    switch kind {
    case .Main: profile_picker_art_home(x,y,size,ink,skin)
    case .Named: profile_picker_art_tag(x,y,size,ink,skin)
    case .New: profile_picker_art_new(x,y,size,ink)
    case .Protected: profile_picker_art_lock(x,y,size,ink,skin)
    }
}

// root-odin-test: profile_picker_art_headless_test
profile_picker_art_headless_test :: proc(t:^testing.T) {
    for kind in Picker_Icon {
        testing.expect(t,profile_picker_badge_valid(34,kind),"all four states fit a 34-pixel picker badge")
    }
    testing.expect(t,!profile_picker_badge_valid(0,.Main) &&
                     !profile_picker_badge_valid(transmute(f32)u32(0x7fc00000),.Protected),
                     "invalid dimensions emit no geometry")
}

// Welcome page chrome is separate from picker selection, hitboxes and save metadata.
profile_picker_welcome_backdrop :: proc(r:rl.Rectangle) {
    w,h:=rl.GetScreenWidth(),rl.GetScreenHeight()
    rl.DrawRectangleGradientV(0,0,w,h,{48,65,50,255},{30,46,40,255})
    art_round(r.x-8,r.y-5,r.width+16,r.height+16,0.075,rl.Fade(art_ink,0.49))
    art_round(r.x-4,r.y-4,r.width+8,r.height+8,0.067,rl.Fade(art_leaf,0.37))
}

profile_picker_welcome_paper :: proc(r:rl.Rectangle) {
    art_line(r.x+25,r.y+102,r.x+r.width-25,r.y+102,1.5,art_path)
    art_round(r.x+16,r.y+377,r.width-32,62,0.21,{235,224,195,255})
}

profile_picker_welcome_check :: proc(row:rl.Rectangle) {
    x,y:=row.x+row.width-18,row.y+row.height*0.5
    art_line(x-5,y,x-1.5,y+3.5,2,art_gold)
    art_line(x-1.5,y+3.5,x+5,y-4,2,art_gold)
}

profile_picker_welcome_kind :: proc(s:^Profile_Picker) -> Picker_Icon {
    if !s.typed {return .Main if s.row==0 else .Named}
    if s.catalog.status!=.OK && s.catalog.status!=.Missing {return .Protected}
    return .New
}

// A small view of the farm uses the same house, path and grass colors as the world.
profile_picker_welcome_farm :: proc(x,y:f32) {
    art_round(x,y,108,74,0.30,art_deep)
    art_round(x+1.5,y+1.5,105,71,0.29,{204,219,189,255})
    art_dot(x+83,y+16,8,art_gold)
    art_round(x+2,y+46,104,25,0.53,art_grass)
    art_round(x+9,y+38,53,25,0.72,art_grass)
    art_round(x+61,y+40,40,18,0.62,art_leaf)
    rl.DrawTriangle({x+26,y+68},{x+57,y+68},{x+43,y+52},art_dark_path)
    art_rect(x+24,y+34,36,24,art_ink)
    art_rect(x+26,y+35,32,21,art_path)
    rl.DrawTriangle({x+18,y+37},{x+66,y+37},{x+42,y+18},art_ink)
    rl.DrawTriangle({x+23,y+35},{x+61,y+35},{x+42,y+20.5},art_clay)
    art_round(x+38,y+44,9,12,0.10,art_umber)
    art_rect(x+29,y+40,6,6,art_cream)
    art_rect(x+49,y+40,6,6,art_cream)
    art_round(x+80,y+42,6,15,0.13,art_umber)
    art_dot(x+77,y+38,7,art_leaf)
    art_dot(x+89,y+38,7,art_leaf)
    art_dot(x+83,y+32,8,art_leaf)
}

profile_picker_welcome_detail :: proc(r:rl.Rectangle,shown:int,kind:Picker_Icon,vi:bool=false) {
    // The four-or-more-row list needs the entire column. No illustration may cover a row.
    if shown<1 || shown>3 {return}
    x,y:=r.x+25,r.y+120+36*f32(shown)
    art_round(x,y,370,96,0.20,art_path)
    art_round(x+1.5,y+1.5,367,93,0.20,BAG_SOFT)
    profile_picker_welcome_farm(x+11,y+11)

    heading,first,second:cstring
    local_head,local_first,local_second:string
    switch kind {
    case .Main:
        heading,first,second="Default farm","Uses the standard farm profile.","Press Play to open it."
        local_head,local_first,local_second="Trại chính","Dùng hồ sơ mặc định.","Bấm Chơi để mở."
    case .Named:
        heading,first,second="Separate farm","Keeps its own progress","and backup."
        local_head,local_first,local_second="Trại riêng","Có tiến độ và","bản sao lưu riêng."
    case .New:
        heading,first,second="Choose by name","Type an existing or new name.","Only Play opens the farm."
        local_head,local_first,local_second="Chọn theo tên","Nhập tên cũ hoặc mới.","Chỉ nút Chơi mở trại."
    case .Protected:
        heading,first="Named farms unavailable","You can still choose Main."
        local_head,local_first="Trại riêng bị chặn","Hãy chọn trại chính."
    }
    if vi {
        vi_draw(local_head,i32(x)+132,i32(y)+11,15,BAG_INK)
        vi_draw(local_first,i32(x)+132,i32(y)+37,14,BAG_DEEP)
        if local_second!="" {vi_draw(local_second,i32(x)+132,i32(y)+59,14,BAG_DEEP)}
    } else {
        art_text(heading,x+132,y+16,17,BAG_INK)
        art_text(first,x+132,y+43,14,BAG_DEEP)
        if second!=nil {art_text(second,x+132,y+64,14,BAG_DEEP)}
    }
}
