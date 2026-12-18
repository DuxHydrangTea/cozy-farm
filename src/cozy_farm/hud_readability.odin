package cozy_farm_runtime

import "core:fmt"
import "core:testing"
import rl "vendor:raylib"

Hud_Text_Pos :: struct {x,y:f32,size:i32}

hud_width_for :: proc(text:cstring,limit,normal,floor:i32)->i32 {
    size:=normal
    for size>floor && rl.MeasureText(text,size)>limit {size-=1}
    return size
}

hud_wallet_pos :: proc(digits,area:cstring)->Hud_Text_Pos {
    right:=f32(258)
    left:=f32(32+rl.MeasureText(area,15)+26)
    line_y:=f32(59)
    size:=hud_width_for(digits,i32(right-left),24,18)
    if f32(rl.MeasureText(digits,size))>right-left {
        left=55;line_y=80
        size=hud_width_for(digits,i32(right-left),16,12)
    }
    return {right-f32(rl.MeasureText(digits,size)),line_y,size}
}

hud_wallet_draw :: proc(g:^Game,area:cstring) {
    digits:[30]u8
    fmt.bprintf(digits[:29],"%d",g.coins)
    text:=cstring(&digits[0])
    stamp:=hud_wallet_pos(text,area)
    x,y:=stamp.x-14,stamp.y+f32(stamp.size)*0.48
    outer:f32=6.0 if stamp.size<18 else 7.5
    art_dot(x,y,outer,art_gold)
    art_dot(x,y,outer*0.57,art_umber)
    art_dot(x,y,outer*0.33,art_gold)
    art_text(text,stamp.x,stamp.y,stamp.size,art_gold)
}

HUD_DAY_RAIL :: i32(94)

hud_day_style :: proc(full:cstring)->(size:i32,split:bool) {
    size=hud_width_for(full,HUD_DAY_RAIL,23,15)
    return size,rl.MeasureText(full,size)>HUD_DAY_RAIL
}

hud_day_draw :: proc(day:int,x:f32) {
    full:[32]u8
    fmt.bprintf(full[:31],"Day %d",day)
    shown:=cstring(&full[0])
    size,split:=hud_day_style(shown)
    if !split {art_text(shown,x,50, size,art_cream);return}
    digits:[24]u8
    fmt.bprintf(digits[:23],"%d",day)
    text:=cstring(&digits[0])
    art_text("Day",x,47,13,art_cream)
    art_text(text,x,63,hud_width_for(text,HUD_DAY_RAIL,15,11),art_cream)
}

hud_profile_prefix_width :: proc(prefix:cstring)->f32 {
    return f32(rl.MeasureText(prefix,12)+11)
}

hud_profile_name_width :: proc(r:rl.Rectangle,prefix:cstring)->i32 {
    return i32(r.width-28-9-hud_profile_prefix_width(prefix))
}

hud_profile_slug_draw :: proc(g:^Game,r:rl.Rectangle,ink,marker:rl.Color) {
    prefix:cstring="DEMO" if g.demo_mode else "PROFILE"
    slug:=fmt.ctprintf("%s",g.save_profile)
    left:=r.x+28
    prefix_w:=hud_profile_prefix_width(prefix)
    size:=hud_width_for(slug,hud_profile_name_width(r,prefix),17,10)
    art_text(prefix,left,r.y+9,12,marker)
    art_text(slug,left+prefix_w,r.y+6+f32(17-size)*0.35,size,ink)
}

hud_hotbar_caption_limit :: proc(left:f32,custom,pinned:bool)->f32 {
    if custom {return left+243}
    if pinned {return left+300}
    return left+183
}

hud_hotbar_ink_caption :: proc(g:^Game,root_x,item_x,y:f32,item:Item,preview,pinned:bool) {
    label:=item_name(item)
    count:[20]u8
    reserve:=i32(0)
    if item!=.None && !preview {
        fmt.bprintf(count[:19],"x%d",g.inv[item])
        reserve=rl.MeasureText(cstring(&count[0]),15)+8
    }
    limit:=i32(hud_hotbar_caption_limit(root_x,g.bar_custom,pinned)-item_x)-reserve
    size:=hud_width_for(label,limit,18,11)
    art_text(label,item_x,y+56+f32(18-size)*0.35,size,art_cream)
    if reserve>0 {
        art_text(cstring(&count[0]),item_x+8+f32(rl.MeasureText(label,size)),y+57,15,art_gold)
    }
}

hud_slot_locked :: proc(g:^Game,item:Item)->bool {
    crop:=seed_crop(item)
    return crop!=.None && g.level<crop_unlock(crop)
}

hud_hotbar_count_draw :: proc(g:^Game,item:Item,left,y:f32,ink:rl.Color) {
    if item==.None {return}
    n:[8]u8
    fmt.bprintf(n[:7],"%d",g.inv[item])
    stack:=cstring(&n[0])
    size:=i32(12)
    w:=f32(rl.MeasureText(stack,size))
    art_text(stack,left+41-w,y+33,size,ink)
    if hud_slot_locked(g,item) {
        x:=left+10
        // Fixed, non-color lock marker, separate from the stock digits.
        art_round(x-3,y+37,6,5,0.25,ink)
        rl.DrawRing({x,y+37},1.6,2.9,180,360,12,ink)
    }
}

// root-odin-test: hud_amount_policy_test
hud_amount_policy_test :: proc(t:^testing.T) {
    g:=new_game()
    testing.expect(t,!hud_slot_locked(&g,.Wheat_Seed) && !hud_slot_locked(&g,.None) &&
        hud_slot_locked(&g,.Moon_Plum_Seed),"zero stock and a farm-level lock are distinct")
    g.inv[.Moon_Plum_Seed]=INV_LIMIT
    testing.expect(t,hud_slot_locked(&g,.Moon_Plum_Seed),
        "owning seeds does not erase their farm-level gate")
    g.level=4
    testing.expect(t,!hud_slot_locked(&g,.Moon_Plum_Seed),"the slot reflects the actual game unlock")
    testing.expect(t,hud_hotbar_caption_limit(100,false,false)==283 &&
        hud_hotbar_caption_limit(100,true,false)==343 &&
        hud_hotbar_caption_limit(100,false,true)==400,
        "default, customized and bag-picked captions each reserve their real controls rail")
}
