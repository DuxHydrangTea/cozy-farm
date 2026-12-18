package cozy_farm_runtime

import "core:fmt"
import "core:math"
import "core:testing"
import rl "vendor:raylib"

focus_art_rect :: proc(w,h:f32) -> rl.Rectangle {
    width:=min(438,w-32)
    action:=hud_action_strip(w,h)
    return {(w-width)*0.5,action.y-88,width,80}
}

focus_art_button :: proc(r:rl.Rectangle,index:int) -> rl.Rectangle {
    w:=(r.width-33)/4
    return {r.x+9+f32(index)*(w+5),r.y+49,w,24}
}

focus_art_corner :: proc(x,y,dx,dy,size:f32,ink,trim:rl.Color) {
    art_line(x,y,x+size*dx,y,4.8,ink)
    art_line(x,y,x,y+size*dy,4.8,ink)
    art_line(x,y,x+size*dx,y,2.2,trim)
    art_line(x,y,x,y+size*dy,2.2,trim)
}

focus_art_direction :: proc(p,delta:rl.Vector2,ink,trim:rl.Color) {
    d:=math.sqrt(delta.x*delta.x+delta.y*delta.y)
    if d<0.01 {return}
    forward:=delta*(1/d)
    normal:=rl.Vector2{-forward.y,forward.x}
    tip,tail:=p+forward*8,p-forward*8
    wing1,wing2:=p+normal*5,p-normal*5
    art_dot(p.x,p.y,13,ink)
    art_line(tail.x,tail.y,tip.x,tip.y,2.0,trim)
    art_line(tip.x,tip.y,wing1.x,wing1.y,2.0,trim)
    art_line(tip.x,tip.y,wing2.x,wing2.y,2.0,trim)
}

focus_art_marker :: proc(s:^Session,card:rl.Rectangle,point:rl.Vector2,w:f32) {
    raw:=rl.GetWorldToScreen2D(point,s.camera)
    // The ordered bounds reject non-finite coordinates before integer drawing.
    if !(raw.x>=-10000 && raw.x<=10000 && raw.y>=-10000 && raw.y<=10000) {return}
    radius:=clamp(s.camera.zoom*19,12,26)
    top:=114+radius
    if raw.x<290 {
        chip:=hud_profile_rect(&s.game)
        if chip.width>0 {top=max(top,chip.y+chip.height+11+radius)}
        else if save_status_label(&s.game)!=nil {top=max(top,153+radius)}
    }
    bottom:=card.y-11-radius
    if bottom<=top {return}
    p:=rl.Vector2{clamp(raw.x,18+radius,w-18-radius),clamp(raw.y,top,bottom)}
    ink,trim:=art_deep,art_gold
    if s.game.high_contrast {ink,trim=SCENERY_HC_INK,SCENERY_HC_WHITE}
    delta:=raw-p
    if delta.x*delta.x+delta.y*delta.y>4 {
        focus_art_direction(p,delta,ink,trim)
        return
    }
    for ix in -1..=1 {
        if ix==0 {continue}
        for iy in -1..=1 {
            if iy==0 {continue}
            dx,dy:=f32(ix),f32(iy)
            focus_art_corner(p.x+radius*dx,p.y+radius*dy,-dx,-dy,max(6,radius*0.43),ink,trim)
        }
    }
}

focus_art_action_glyph :: proc(x,y:f32,index:int,ink:rl.Color) {
    switch index {
    case 0:
        art_line(x+3,y-4,x-2,y,1.55,ink)
        art_line(x-2,y,x+3,y+4,1.55,ink)
    case 1:
        art_line(x-3,y-4,x+2,y,1.55,ink)
        art_line(x+2,y,x-3,y+4,1.55,ink)
    case 2:
        art_line(x-4,y,x-1,y+3,1.7,ink)
        art_line(x-1,y+3,x+4,y-4,1.7,ink)
    case 3:
        art_line(x-3,y-3,x+3,y+3,1.55,ink)
        art_line(x-3,y+3,x+3,y-3,1.55,ink)
    }
}

focus_art_buttons :: proc(r:rl.Rectangle,contrast:bool) {
    using_pad:=pad_hint_ready()
    names:=[4]cstring{"Shift+Tab","Tab","Enter / E","Esc"}
    held:=[4]bool{
        rl.IsKeyDown(.LEFT)||(shift_held()&&rl.IsKeyDown(.TAB)),
        rl.IsKeyDown(.RIGHT)||(!shift_held()&&rl.IsKeyDown(.TAB)),
        rl.IsKeyDown(.ENTER)||rl.IsKeyDown(.KP_ENTER)||rl.IsKeyDown(.E),
        rl.IsKeyDown(.ESCAPE),
    }
    if using_pad {
        names=[4]cstring{"LB / Left","RB / Right","A","B"}
        previous,next:=focus_pad_keycap_directions(pad_frame)
        held=[4]bool{previous,next,pad_hold(.RIGHT_FACE_DOWN),pad_hold(.RIGHT_FACE_RIGHT)}
    }
    pointer:=rl.GetMousePosition()
    for name,i in names {
        button:=focus_art_button(r,i)
        hover:=rl.CheckCollisionPointRec(pointer,button)
        fill,ink,edge:=rl.Fade(art_cream,0.15),art_cream,art_gold
        if held[i] {fill,ink=art_gold,art_ink}
        if contrast {
            fill,ink,edge=rl.Fade(SCENERY_HC_WHITE,0.20),SCENERY_HC_WHITE,SCENERY_HC_WHITE
            if held[i] {fill,ink=SCENERY_HC_WHITE,SCENERY_HC_INK}
        }
        if hover && !held[i] {
            art_round(button.x,button.y,button.width,button.height,0.39,edge)
            art_round(button.x+1.4,button.y+1.4,button.width-2.8,button.height-2.8,0.36,SCENERY_HC_INK if contrast else art_deep)
        } else {
            art_round(button.x,button.y,button.width,button.height,0.39,fill)
        }
        focus_art_action_glyph(button.x+13,button.y+12,i,ink)
        art_center(name,button.x+button.width/2+6,button.y+5,14,ink)
    }
}

focus_art_preview :: proc(s:^Session,r:rl.Rectangle,t:Target,ink:rl.Color) {
    if s.game.vi_ui {
        label:=focus_town_preview_vi(&s.game,t) if s.game.area==.Town else focus_farm_preview_vi(&s.game,t)
        if label=="" {return}
        size:=map_vi_size(label,i32(r.width)-34,14)
        vi_draw(label,i32(r.x+(r.width-f32(vi_width(label,size)))*0.5),i32(r.y)+24,size,ink)
        return
    }
    copy:=focus_action_preview(&s.game,t)
    if copy==nil || len(string(copy))==0 {return}
    scratch:[144]u8
    shown:=art_fit_action_hint(scratch[:],copy,false,r.width-34,false)
    art_center(shown,r.x+r.width/2,r.y+29,15,ink)
}


focus_art_card :: proc(s:^Session,r:rl.Rectangle,t:Target,count:int) {
    ink,trim:=art_cream,art_gold
    if s.game.high_contrast {
        scenery_hc_card(r.x,r.y,r.width,r.height,0.30)
        ink,trim=SCENERY_HC_WHITE,SCENERY_HC_WHITE
    } else {
        art_round(r.x,r.y+3,r.width,r.height,0.28,rl.Fade(art_ink,0.25))
        art_round(r.x,r.y,r.width,r.height,0.28,rl.Fade(art_deep,0.96))
    }
    if s.game.vi_ui {
        vi_draw("CHỌN",i32(r.x)+13,i32(r.y)+6,14,trim)
        label:=focus_target_vi(&s.game,t)
        if label=="" {label="Tương tác"}
        size:=map_vi_size(label,i32(r.width)-142,16)
        vi_draw(label,i32(r.x+(r.width-f32(vi_width(label,size)))*0.5),i32(r.y)+3,size,ink)
    } else {
        art_text("FOCUS",r.x+13,r.y+10,15,trim)
        scratch:[112]u8
        label:=focus_target_label(&s.game,t)
        if label==nil || len(string(label))==0 {label="Interact"}
        shown:=art_fit_action_hint(scratch[:],label,false,r.width-142,false)
        art_center(shown,r.x+r.width/2,r.y+8,17,ink)
    }
    index:[20]u8
    fmt.bprintf(index[:19],"%d / %d",s.focus_index+1,count)
    sequence:=cstring(&index[0])
    art_text(sequence,r.x+r.width-13-f32(rl.MeasureText(sequence,14)),r.y+10,14,trim)
    focus_art_preview(s,r,t,ink)
    focus_art_buttons(r,s.game.high_contrast)
}

focus_draw :: proc(s:^Session,entries:^Focus_List) {
    if s==nil || entries==nil || !s.focus_active || s.studio.active || s.game.panel!=.None {return}
    n:=entries.count
    if n<1 || n>len(entries.entries) || s.focus_index<0 || s.focus_index>=n {return}
    entry:=entries.entries[s.focus_index]
    if entry.target.kind==.None {return}
    w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
    card:=focus_art_rect(w,h)
    foot,_:=farm_structure_focus_foot(s.game.area,entry.target.kind,entry.point)
    focus_art_marker(s,card,foot,w)
    focus_art_card(s,card,entry.target,n)
}

// root-odin-test: focus_art_layout_headless_test
focus_art_layout_headless_test :: proc(t:^testing.T) {
    test_farm_structure_focus(t)
    screens:=[3]rl.Vector2{{960,600},{1280,720},{1920,1080}}
    for screen in screens {
        w,h:=screen.x,screen.y
        r:=focus_art_rect(w,h)
        first,last:=focus_art_button(r,0),focus_art_button(r,3)
        action:=hud_action_strip(w,h)
        testing.expect(t,r.x>=16 && r.y>=178 && r.y+r.height+8==action.y &&
                         first.height==24 && first.y>r.y+44 && last.y+last.height<=r.y+r.height-5 &&
                         first.x>=r.x+8 && last.x+last.width<r.x+r.width,
                         "focus title, action preview and four clickable keycaps fit above the action strip")
        before:=first
        for i in 1..<4 {
            next:=focus_art_button(r,i)
            testing.expect(t,next.x>before.x+before.width && next.height==before.height,
                             "focus click rectangles remain disjoint and equally tall")
            before=next
        }
    }

}
