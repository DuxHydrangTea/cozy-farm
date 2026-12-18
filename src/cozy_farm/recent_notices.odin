package cozy_farm_runtime

import "core:fmt"
import "core:testing"
import rl "vendor:raylib"

RECENT_NOTICE_LIMIT :: 5
RECENT_NOTICE_BYTES :: 384

Recent_Notice_Entry :: struct {
    text:[RECENT_NOTICE_BYTES]u8,
    count:int,
    long_input:Progress_Stamp,
}

Recent_Notices :: struct {
    entries:[RECENT_NOTICE_LIMIT]Recent_Notice_Entry,
    count,head:int,
    profile:[PROFILE_NAME_LIMIT]u8,
    profile_len:int,
    demo:bool,
}

// The history belongs to this running profile only and is never in Save_Data.
recent_notices_scope :: proc(g:^Game)->bool {
    scope:=&g.recent_notices
    profile:=g.save_profile
    if profile=="main" {profile=""}
    if len(profile)>len(scope.profile) {scope^={};return false}
    if scope.demo!=g.demo_mode || string(scope.profile[:scope.profile_len])!=profile {
        scope^={demo=g.demo_mode}
        scope.profile_len=copy(scope.profile[:],transmute([]u8)profile)
    }
    return true
}

recent_notice_text :: proc(entry:^Recent_Notice_Entry)->string {
    if entry==nil || entry.count<=0 || entry.count>len(entry.text) {return ""}
    return string(entry.text[:entry.count])
}

recent_notice_at :: proc(history:^Recent_Notices,offset:int)->^Recent_Notice_Entry {
    if offset<0 || offset>=history.count {return nil}
    return &history.entries[(history.head+len(history.entries)-1-offset)%len(history.entries)]
}

recent_notice_record :: proc(g:^Game,raw:string) {
    if !recent_notices_scope(g) {return}
    message:=hud_notice_trim(raw)
    if message=="" {return}
    history:=&g.recent_notices
    keep:=min(len(message),RECENT_NOTICE_BYTES)
    // If the byte budget ends inside a UTF-8 rune, omit that entire rune.
    if keep<len(message) {
        for keep>0 && message[keep]&0xc0==0x80 {keep-=1}
    }
    shortened:=keep<len(message)
    fingerprint:Progress_Stamp
    if shortened {fingerprint=progress_stamp(transmute([]u8)message)}
    recent:=recent_notice_at(history,0)
    if recent!=nil {
        if shortened && recent.long_input==fingerprint {return}
        if !shortened && !recent.long_input.known && recent_notice_text(recent)==message {return}
    }
    entry:=&history.entries[history.head]
    entry.long_input=fingerprint
    entry.count=copy(entry.text[:],transmute([]u8)message[:keep])
    history.head=(history.head+1)%len(history.entries)
    history.count=min(len(history.entries),history.count+1)
}

recent_notice_rows :: proc(entry:^Recent_Notice_Entry,vi:bool,width,size:i32)->(rows:[3]string,count:int) {
    remaining:=recent_notice_text(entry)
    for i in 0..<len(rows) {
        if remaining=="" {break}
        first,rest:=hud_notice_break(remaining,width,size,vi)
        if first=="" {break}
        remaining=rest
        if (i==len(rows)-1 && rest!="") || (entry.long_input.known && rest=="") {
            first,_=hud_notice_break(first,width-hud_notice_text_width("...",size,vi),size,vi)
            first=fmt.tprintf("%s...",first)
        }
        rows[i]=first
        count+=1
    }
    return
}

recent_notices_open :: proc(s:^Session) {
    _=recent_notices_scope(&s.game)
    s.commit_ui.pointer=0
    s.commit_ui.notices_open=true
}

recent_notices_back_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+26,r.y+r.height-68,310,44}
}

recent_notices_input :: proc(s:^Session,geometry_changed:bool) {
    if geometry_changed {s.commit_ui.pointer=0;return}
    clipped:=recent_notices_back_rect(pause_rect())
    pointed:=1 if rl.CheckCollisionPointRec(rl.GetMousePosition(),clipped) else 0
    if ui_back() || ui_accept() || commit_pointer_now(s,pointed)==1 {
        s.commit_ui.notices_open=false
        s.commit_ui.pointer=0
    }
}

recent_notices_draw :: proc(s:^Session,r:rl.Rectangle,ink:rl.Color) {
    g:=&s.game
    x,y:=i32(r.x)+26,i32(r.y)
    locale_ui_text(g.vi_ui,"RECENT NOTICES","THÔNG BÁO GẦN ĐÂY",x,y+21,26,ink)
    locale_ui_text(g.vi_ui,"Newest first. Only kept while this game is open.",
        "Mới nhất ở trên. Không lưu khi thoát game.",x,y+60,15,ink)
    history:=&g.recent_notices
    if history.count==0 {
        locale_ui_text(g.vi_ui,"No notices yet.","Chưa có thông báo.",x,y+110,17,ink)
    }
    for i in 0..<history.count {
        entry:=recent_notice_at(history,i)
        text:=recent_notice_text(entry)
        // Read previously displayed Vietnamese correctly after a locale switch.
        use_vi:=g.vi_ui
        for ch in text {if ch>127 {use_vi=true;break}}
        use_vi=use_vi && vi_supported(text)
        rows,total:=recent_notice_rows(entry,use_vi,515,15)
        top:=y+92+i32(i)*61
        fill,label_ink:=options_row_palette(false,g.high_contrast)
        art_round(f32(x),f32(top),r.width-52,57,0.25,fill)
        bedtime_draw_text(false,fmt.tprintf("%d.",i+1),x+10,top+3,15,label_ink)
        for row_index in 0..<total {
            bedtime_draw_text(use_vi,rows[row_index],x+35,top+3+17*i32(row_index),15,label_ink)
        }
    }
    back:=recent_notices_back_rect(r)
    commit_button(back,g.vi_ui,g.high_contrast,true,rl.CheckCollisionPointRec(rl.GetMousePosition(),back),
        s.commit_ui.pointer==1,"Về menu (Esc / B / Enter / A)" if g.vi_ui else "Back (Esc / B / Enter / A)")
}

// root-odin-test: recent_notice_history_test
recent_notice_history_test :: proc(t:^testing.T) {
    s:=Session{game=new_game()}
    s.game.panel=.Pause
    before,previous_status:=save_payload(&s.game)
    defer delete(before)
    for i in 1..=6 {tell(&s.game,fmt.tprintf("Notice %d",i))}
    tell(&s.game,"Notice 6")
    history:=&s.game.recent_notices
    testing.expect(t,history.count==5 && recent_notice_text(recent_notice_at(history,0))=="Notice 6" &&
        recent_notice_text(recent_notice_at(history,4))=="Notice 2" && recent_notice_at(history,5)==nil &&
        recent_notice_at(history,-1)==nil,"most recent five distinct sequential messages, newest first")
    prior_clock:=s.game.clock
    recent_notices_open(&s)
    testing.expect(t,s.commit_ui.notices_open && s.game.panel==.Pause && s.game.clock==prior_clock,
        "history is read-only and keeps the same paused game clock")
    payload,status:=save_payload(&s.game)
    defer delete(payload)
    testing.expect(t,previous_status==.OK && status==.OK && string(before)==string(payload),
        "notices do not change any byte of the serialized save")
    layout:=pause_rect()
    last:=pause_choice_rect(layout,int(Pause_Choice.Recent_Notices))
    back:=recent_notices_back_rect(layout)
    testing.expect(t,pause_vi_fits(pause_vi_copy(&s),true) && last.y+last.height<layout.y+452 &&
        back.y+back.height<layout.y+layout.height,"new Pause choice and return control fit the compact panel")
    s.game.save_profile="new-farm"
    recent_notices_open(&s)
    testing.expect(t,history.count==0,"changing profile never offers the prior farm's messages")
    tell(&s.game,"Một dòng\r\nDòng sau")
    vi:=recent_notice_at(history,0)
    lines,count:=recent_notice_rows(vi,true,515,15)
    testing.expect(t,count==2 && lines[0]=="Một dòng" && lines[1]=="Dòng sau",
        "history uses shared UTF-8 paragraph wrapping")
    tell(&s.game,"One\nTwo\nThree\nFour\nFive")
    lines,count=recent_notice_rows(recent_notice_at(history,0),false,515,15)
    testing.expect(t,count==3 && lines[2]=="Three...","long histories leave room for following notices")
    long:[RECENT_NOTICE_BYTES+1]u8
    for &ch in long {ch='a'}
    long[RECENT_NOTICE_BYTES-1],long[RECENT_NOTICE_BYTES]=0xc3,0xa9
    tell(&s.game,string(long[:]))
    tell(&s.game,string(long[:]))
    latest:=recent_notice_at(history,0)
    testing.expect(t,latest.count==RECENT_NOTICE_BYTES-1 && latest.long_input.known &&
        vi_supported(recent_notice_text(latest)) && history.count==3,
        "bounded messages keep complete UTF-8 glyphs and still collapse consecutive repeats")
    s.game.demo_mode=true
    recent_notices_open(&s)
    testing.expect(t,history.count==0,"entering a demo context clears the prior history")
}
