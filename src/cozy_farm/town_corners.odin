package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Town_Corner :: enum {Fountain,Flowers}
Town_Corner_State :: [Town_Corner]bool
Town_Corner_Profile :: struct {at:rl.Vector2,title,clue,note:cstring,title_vi,clue_vi,note_vi:string}

@(rodata) TOWN_CORNERS := [Town_Corner]Town_Corner_Profile{
    .Fountain={{720,432},"Fountain nook","Look for a planted pot west of the fountain.",
        "Hear the water here. The bench across the plaza offers a pause.",
        "Góc đài nước","Tìm chậu cây phía tây đài phun nước.",
        "Ở đây nghe rõ tiếng nước. Bên kia quảng trường có ghế nghỉ."},
    .Flowers={{1168,656},"South flowers","Follow the lane beyond the stalls on the south side.",
        "These roadside flowers change with the season. The farm gate is west.",
        "Góc hoa phía nam","Theo lối qua dãy quầy phía nam.",
        "Hoa ven đường thay đổi theo mùa. Cổng về nông trại ở phía tây."},
}
TOWN_CORNER_REACH :: f32(34)

town_corner_found_count :: proc(s:^Session)->int {
    return int(s.town_corners[.Fountain])+int(s.town_corners[.Flowers])
}

town_corner_arrive :: proc(s:^Session,from:rl.Vector2)->bool {
    g:=&s.game
    if g.area!=.Town || g.panel!=.None || s.studio.active || s.fade>0 ||
        s.window_pause.blocked || from==g.player || !walk_route_motion_bounds(from) ||
        !walk_route_motion_bounds(g.player) {return false}
    for corner in Town_Corner {
        entry:=TOWN_CORNERS[corner]
        reach:=TOWN_CORNER_REACH*TOWN_CORNER_REACH
        if s.town_corners[corner] || distance_sq(from,entry.at)<=reach || distance_sq(g.player,entry.at)>reach {continue}
        s.town_corners[corner]=true
        title:=entry.title_vi if g.vi_ui else string(entry.title)
        tell(g,fmt.tprintf("Đã tìm thấy: %s. Xem Góc phố trong bản đồ.",title) if g.vi_ui else
            fmt.tprintf("Discovered: %s. Look in Map's Town corners.",title))
        return true
    }
    return false
}

town_corner_map_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-204,r.y+271,180,29}
}

town_corner_map_open :: proc(s:^Session,intended:bool)->bool {
    if !intended || s.fade>0 || !town_errand_is_map(&s.game) {return false}
    s.game.panel=.Town_Corners
    s.town_corner_focus=.Flowers if s.game.guide.pin==.Corner_Flowers ||
        (!s.town_corners[.Fountain] && s.town_corners[.Flowers]) else .Fountain
    s.town_corner_pointer=0
    return true
}

town_corner_entry :: proc(s:^Session)->bool {
    if !town_errand_is_map(&s.game) {return false}
    key:=rl.IsKeyPressed(.D)
    chord:=pad_hold(.RIGHT_TRIGGER_2) && pad_press(.LEFT_THUMB)
    click:=frame_mouse_pressed(.LEFT) &&
        rl.CheckCollisionPointRec(rl.GetMousePosition(),town_corner_map_rect(quest_panel_rect(true)))
    return town_corner_map_open(s,key || chord || click)
}

town_corner_map_draw :: proc(s:^Session) {
    if !town_errand_is_map(&s.game) {return}
    n:=town_corner_found_count(s)
    key:="RT+L3" if pad_hint_ready() else "D"
    map_button(&s.game,town_corner_map_rect(quest_panel_rect(true)),
        fmt.ctprintf("%s: Corners %d/2",key,n),fmt.tprintf("%s: Góc phố %d/2",key,n))
}

town_corner_rect :: proc(w,h:i32)->rl.Rectangle {
    return {f32(w-720)*0.5,f32(h-370)*0.5,720,370}
}

town_corner_close :: proc(s:^Session,intended:bool)->bool {
    if !intended || s.game.panel!=.Town_Corners {return false}
    s.game.panel=.Map
    s.town_corner_pointer=0
    return true
}

town_corner_pin_button :: proc(r:rl.Rectangle,corner:Town_Corner)->rl.Rectangle {
    return {r.x+r.width-188,r.y+121+f32(int(corner))*98,150,29}
}

town_corner_pin :: proc(s:^Session,corner:Town_Corner,intended:bool)->bool {
    g:=&s.game
    if !intended || g.panel!=.Town_Corners || s.fade>0 || s.studio.active || s.window_pause.blocked ||
        int(corner)<0 || int(corner)>=len(Town_Corner) || !s.town_corners[corner] {return false}
    pin:=Quest_Waypoint.Corner_Fountain if corner==.Fountain else .Corner_Flowers
    if g.guide.pin!=pin {s.guide_pause_source=.None}
    town_stroll_cancel(g)
    favor_track_clear(g,false)
    g.guide.pin,g.guide.focus,g.guide.roadmap_pin,g.guide.keyboard=pin,.None,{},false
    s.walk_pin=.None;s.walk_path={};s.walk_cooldown=0
    s.town_corner_focus=corner
    return town_corner_close(s,true)
}

town_corner_panel_input :: proc(s:^Session,changed:bool) {
    if rl.IsKeyPressed(.F11) {_=capture_window_toggle(s);s.town_corner_pointer=0;return}
    if changed {s.town_corner_pointer=0;return}
    r:=town_corner_rect(rl.GetScreenWidth(),rl.GetScreenHeight())
    mouse:=rl.GetMousePosition()
    close:=frame_mouse_pressed(.LEFT) && rl.CheckCollisionPointRec(mouse,read_panel_close_rect(r))
    if town_corner_close(s,close || ui_back() || rl.IsKeyPressed(.D) ||
        (pad_hold(.RIGHT_TRIGGER_2) && pad_press(.LEFT_THUMB))) {return}
    pressed,released:=rl.IsMouseButtonPressed(.LEFT),rl.IsMouseButtonReleased(.LEFT)
    cycle:=ui_up() || ui_down() || rl.IsKeyPressed(.TAB)
    key:=rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER)
    pad:=pad_press(.RIGHT_FACE_DOWN) && !pad_hold(.LEFT_TRIGGER_2) && !pad_hold(.RIGHT_TRIGGER_2)
    if cycle || key || pad {
        mixed:=int(key)+int(pad)>1 || pressed || released || s.town_corner_pointer!=0
        s.town_corner_pointer=0
        if cycle {
            s.town_corner_focus=Town_Corner(1-int(s.town_corner_focus))
        } else if !mixed {
            _=town_corner_pin(s,s.town_corner_focus,true)
        }
        return
    }
    button:=0
    for corner in Town_Corner {
        if s.town_corners[corner] && rl.CheckCollisionPointRec(mouse,town_corner_pin_button(r,corner)) {
            button=1+int(corner);break
        }
    }
    chosen:=commit_pointer(&s.town_corner_pointer,button,pressed,released)
    if chosen>0 {_=town_corner_pin(s,Town_Corner(chosen-1),true)}
}

town_corner_panel_draw :: proc(s:^Session) {
    g:=&s.game
    r:=town_corner_rect(rl.GetScreenWidth(),rl.GetScreenHeight())
    x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,170})
    paper,ink:=Q_CREAM,Q_INK
    if g.high_contrast {paper,ink=SCENERY_HC_WHITE,SCENERY_HC_INK}
    rl.DrawRectangleRounded(r,0.10,8,paper)
    n:=town_corner_found_count(s)
    locale_ui_text(g.vi_ui,fmt.ctprintf("Town corners %d/2",n),
        fmt.tprintf("Góc phố %d/2",n),x+26,y+22,25,ink)
    locale_ui_text(g.vi_ui,"Find either place first. There is no deadline.",
        "Tìm chỗ nào trước cũng được. Không có hạn chót.",x+26,y+66,15,ink)
    for corner in Town_Corner {
        entry:=TOWN_CORNERS[corner]
        found:=s.town_corners[corner]
        row:=r.y+112+f32(int(corner))*98
        fill:=Q_READY if found else Q_PARCHMENT
        if g.high_contrast {fill=SCENERY_HC_WHITE;rl.DrawRectangleRounded({r.x+22,row,r.width-44,88},0.20,6,ink)}
        rl.DrawRectangleRounded({r.x+24,row+2,r.width-48,84},0.20,6,fill)
        title:=fmt.ctprintf("%s%s","Found: " if found else "Hint: ",string(entry.title))
        vi:=fmt.tprintf("%s%s","Đã tìm: " if found else "Gợi ý: ",entry.title_vi)
        locale_ui_text(g.vi_ui,title,vi,x+36,i32(row)+8,20,ink)
        locale_ui_text(g.vi_ui,entry.note if found else entry.clue,entry.note_vi if found else entry.clue_vi,
            x+36,i32(row)+42,15,ink)
        if found {
            button:=town_corner_pin_button(r,corner)
            picked:=s.town_corner_focus==corner
            if picked {rl.DrawRectangleRounded({button.x-2,button.y-2,button.width+4,button.height+4},0.34,6,ink)}
            en:cstring="Pin"
            txt:="Ghim"
            if picked {
                en="A: Pin" if pad_hint_ready() else "Enter: Pin"
                txt="A: Ghim" if pad_hint_ready() else "Enter: Ghim"
            }
            map_button(g,button,en,txt)
        }
    }
    locale_ui_text(g.vi_ui,"Up/down: select. Pin replaces your route. Back keeps it.",
        "Lên/xuống: chọn. Ghim thay đường đi. Quay lại: giữ nguyên.",x+27,y+323,15,ink)
    read_panel_dismiss_art(read_panel_close_rect(r),rl.GetMousePosition(),g.high_contrast)
}

test_town_corners :: proc() {
    for first in Town_Corner {
        g:=new_game();g.area=.Town;g.guide.pin=.Tools
        s:=Session{game=g}
        second:=Town_Corner(1-int(first))
        p:=TOWN_CORNERS[first].at
        q:=TOWN_CORNERS[second].at
        s.game.player=p
        test_require(!town_corner_arrive(&s,p) && town_corner_found_count(&s)==0,
            "loading inside a corner or standing still does not award a discovery")
        s.game.panel=.Map
        test_require(!town_corner_arrive(&s,p+{0,36}) &&
            !town_corner_map_open(&s,false) && town_corner_map_open(&s,true) &&
            s.game.panel==.Town_Corners && town_corner_close(&s,true) && s.game.panel==.Map,
            "map and preview never award discoveries or modify the map pin")
        s.game.panel=.None;s.studio.active=true
        test_require(!town_corner_arrive(&s,p+{0,36}),"photo mode cannot discover outside live world movement")
        s.studio.active=false
        test_require(town_corner_arrive(&s,p+{0,36}) && !town_corner_arrive(&s,p+{0,36}) &&
            s.town_corners[first] && !s.town_corners[second],
            "crossing into either town corner as a first choice marks only that place and never repeats")
        s.game.player=q
        test_require(town_corner_arrive(&s,q+{0,36}) && town_corner_found_count(&s)==2 &&
            s.game.guide.pin==.Tools && s.game.inv==g.inv && s.game.coins==g.coins &&
            s.game.save_token==g.save_token,"both orders work without changing inventory, progress persistence or route pins")
        test_require(walk_route_open(.Town,p) && walk_route_open(.Town,q),"both note locations are actual accessible ground")
    }
    r:=rl.Rectangle{20,35,920,530}
    badge:=town_corner_map_rect(r)
    test_require(badge.y+badge.height<r.y+306 && badge.x>r.x+r.width*0.7 &&
        !rl.CheckCollisionRecs(badge,town_errand_map_rect(r)),
        "Map badge stays clear of quest rows and Town Errands at the compact viewport")
    fit:=true
    for corner in Town_Corner {
        entry:=TOWN_CORNERS[corner]
        cell,in_grid:=terrain_cell_at_world(terrain_map_grid(.Town),entry.at)
        tile,rect_ok:=terrain_tile_world_rect(terrain_map_grid(.Town),cell)
        fit=fit && in_grid && rect_ok && entry.at=={tile.x+tile.width/2,tile.y+tile.height/2} &&
            vi_supported(entry.note_vi) && vi_supported(entry.clue_vi) &&
            vi_width(entry.note_vi,15)<650 && vi_width(entry.clue_vi,15)<650
    }
    test_require(fit && TOWN_CORNERS[.Flowers].at==seasonal_flower_sample(.Town,1,4).foot,
        "both notes fit Vietnamese and reuse real scenery at tile centers")
}
