package cozy_farm

import rl "vendor:raylib"

Pause_Choice :: enum {Resume, Guide, Save, Motion, Photo, Quit}
PAUSE_COUNT :: 6
pause_rect :: proc() -> rl.Rectangle {
    return {f32(rl.GetScreenWidth()-620)/2,f32(rl.GetScreenHeight()-474)/2,620,474}
}
pause_choice_rect :: proc(p:rl.Rectangle,i:int) -> rl.Rectangle {
    return {p.x+26,p.y+95+f32(i)*51,568,43}
}
pause_save_allowed :: proc(s:^Session) -> bool {
    return !s.game.demo_mode && !s.game.save_locked
}
pause_action :: proc(s:^Session,which:Pause_Choice) {
    g:=&s.game
    switch which {
    case .Resume: g.panel=.None
    case .Guide: quest_open_help(g)
    case .Save:
        if pause_save_allowed(s) {manual_save(g)}
    case .Motion: s.reduced_motion=!s.reduced_motion
    case .Photo: g.panel=.None; s.photo_requested=true
    case .Quit: s.quit_requested=true
    }
}
pause_update :: proc(s:^Session) {
    dir:=int(ui_down())-int(ui_up())
    s.pause_index=(clamp(s.pause_index,0,PAUSE_COUNT-1)+dir+PAUSE_COUNT)%PAUSE_COUNT
    if rl.IsMouseButtonPressed(.LEFT) {
        r:=pause_rect()
        cursor:=rl.GetMousePosition()
        for i in 0..<PAUSE_COUNT {
            if rl.CheckCollisionPointRec(cursor,pause_choice_rect(r,i)) {
                s.pause_index=i
                pause_action(s,Pause_Choice(i))
                return
            }
        }
        return
    }
    if ui_accept() {pause_action(s,Pause_Choice(s.pause_index))}
}
pause_labels :: proc(s:^Session) -> [PAUSE_COUNT]cstring {
    labels:=[PAUSE_COUNT]cstring{"Resume","Field Guide","Save progress","Reduced motion: off","Take local photo","Save and quit"}
    if s.reduced_motion {labels[3]="Reduced motion: on"}
    if s.game.demo_mode {labels[2]="Save unavailable"; labels[5]="Quit demo"}
    else if s.game.save_locked {labels[2]="Save protected"; labels[5]="Quit without replacing the save"}
    return labels
}
pause_details :: proc(s:^Session) -> [PAUSE_COUNT]cstring {
    text:=[PAUSE_COUNT]cstring{
        "Return to your farm at the same time of day.",
        "Review controls, first steps and destinations.",
        "Keep your current progress and stay paused.",
        "Tone down effects and animated transitions.",
        "Close this panel and keep a local game image.",
        "Write progress and close the game.",
    }
    if s.game.demo_mode {
        text[2]="Demo progress is never written."
        text[5]="Close the demo without creating a save."
    } else if s.game.save_locked {
        text[2]="The original save will not be overwritten."
        text[5]="Keep the protected file unchanged and close the game."
    }
    return text
}
pause_draw_choice :: proc(s:^Session,row:rl.Rectangle,i:int,label,details:cstring) {
    focus:=i==s.pause_index
    hover:=rl.CheckCollisionPointRec(rl.GetMousePosition(),row)
    enabled:=i!=int(Pause_Choice.Save) || pause_save_allowed(s)
    selected:=(focus || hover) && enabled
    fill:=BAG_DEEP if selected else BAG_SOFT
    ink:=BAG_CREAM if selected else BAG_INK
    edge:=rl.Color{232,163,61,255}
    if !enabled {edge={196,87,75,255}}
    rl.DrawRectangleRounded(row,0.23,8,fill)
    if focus || hover {
        rl.DrawRectangleRounded({row.x+4,row.y+5,4,row.height-10},0.68,5,edge)
    }
    x,y:=i32(row.x),i32(row.y)
    rl.DrawText(label,x+17,y+4,19,ink)
    rl.DrawText(details,x+17,y+25,14,ink)
    if !enabled {rl.DrawText("UNAVAILABLE",x+447,y+14,14,BAG_INK)}
}
pause_draw :: proc(s:^Session) {
    r:=pause_rect()
    x,y:=i32(r.x),i32(r.y)
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{22,30,23,166})
    rl.DrawRectangleRounded(r,0.08,12,BAG_CREAM)
    rl.DrawText("COZY HOLLOW IS PAUSED",x+26,y+21,28,BAG_INK)
    subtitle:cstring="The farm clock waits here."
    if s.game.demo_mode {subtitle="Demo mode: progress is not written."}
    else if s.game.save_locked {subtitle="The primary save is protected. F6 can export a copy."}
    rl.DrawText(subtitle,x+26,y+63,16,BAG_INK)
    labels,details:=pause_labels(s),pause_details(s)
    for i in 0..<PAUSE_COUNT {
        pause_draw_choice(s,pause_choice_rect(r,i),i,labels[i],details[i])
    }
    rl.DrawText("Arrows / D-pad   |   Enter / A   |   Esc / B to resume",x+26,y+431,16,BAG_INK)
}

