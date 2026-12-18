package cozy_farm_runtime

import "core:fmt"
import "core:testing"
import rl "vendor:raylib"

Hud_Notice :: struct {
    rect:rl.Rectangle,
    rows:[4]string,
    count:int,
    size,line_height,padding:i32,
    vi,practice:bool,
}

hud_notice_text_width :: proc(text:string,size:i32,vi:bool)->i32 {
    if vi {return vi_width(text,size)}
    return rl.MeasureText(fmt.ctprintf("%s",text),size)
}

hud_notice_trim :: proc(t:string)->string {
    a,b:=0,len(t)
    for a<b && (t[a]==' ' || t[a]=='\t' || t[a]=='\r' || t[a]=='\n') {a+=1}
    for b>a && (t[b-1]==' ' || t[b-1]=='\t' || t[b-1]=='\r' || t[b-1]=='\n') {b-=1}
    return t[a:b]
}

hud_notice_break :: proc(raw:string,limit,size:i32,vi:bool)->(first,rest:string) {
    if len(raw)==0 {return "",""}
    // Keep paragraph boundaries after a soft wrap, including CRLF and bare CR.
    text:=hud_notice_trim(raw)
    newline:=len(text)
    for r,i in text {
        if r=='\n' || r=='\r' {newline=i;break}
    }
    line:=hud_notice_trim(text[:newline])
    suffix:=""
    if newline<len(text) {suffix=hud_notice_trim(text[newline+1:])}
    if hud_notice_text_width(line,size,vi)<=limit {return line,suffix}
    last:=0
    for r,i in line {
        if (r==' ' || r=='\t') && i>0 {
            if hud_notice_text_width(line[:i],size,vi)>limit {break}
            last=i
        }
    }
    if last==0 {
        // Every i below is a character boundary, never the middle of UTF-8.
        for _,i in line {
            if i==0 {continue}
            if hud_notice_text_width(line[:i],size,vi)>limit {break}
            last=i
        }
    }
    if last==0 {
        // The caller has already supplied a minimum text rail, but keep the
        // routine total even for an artificially microscopic test viewport.
        for _,i in line {if i>0 {last=i;break}}
        if last==0 {last=len(line)}
    }
    if last>=len(line) {return line,suffix}
    return hud_notice_trim(line[:last]),hud_notice_trim(text[last:])
}

hud_notice_use_vi :: proc(g:^Game)->bool {
    if !g.vi_ui && !compost_notice_matches(g.notice,true) {return false}
    if !vi_supported(g.notice) {return false}
    for r in g.notice {
        if r>127 {return true}
    }
    return false
}

hud_notice_practice :: proc(g:^Game)->bool {
    if !g.demo_mode {return false}
    for _,i in PRACTICE_FIRST_EN {
        for device in Practice_Device {
            if practice_first_action(Practice_Scenario(i),g.vi_ui,device)==g.notice {return true}
        }
    }
    return false
}

hud_notice_geometry :: proc(g:^Game,sw,sh:f32)->(n:Hud_Notice) {
    if g==nil || g.notice_t<=0 || len(g.notice)==0 || sw<160 || sh<160 {return}
    n.vi,n.practice=hud_notice_use_vi(g),hud_notice_practice(g)
    if g.save_feedback.active {n.vi,n.practice=g.vi_ui,false}
    n.padding=12 if n.practice else 18
    n.size=17 if n.vi else 20
    if n.practice {n.size=16 if n.vi else 18}
    text_max:=max(80,i32(sw)-2*n.padding-34)
    text:=hud_notice_trim(save_feedback_display_text(g))
    largest:=i32(0)
    for text!="" && n.count<len(n.rows) {
        first,rest:=hud_notice_break(text,text_max,n.size,n.vi)
        if first=="" {break}
        if n.count==len(n.rows)-1 && rest!="" {
            // Reserve room for an ellipsis; even this fallback keeps runes intact.
            first,_=hud_notice_break(first,text_max-hud_notice_text_width("...",n.size,n.vi),n.size,n.vi)
            first=fmt.tprintf("%s...",first)
        }
        n.rows[n.count]=first
        n.count+=1
        largest=max(largest,hud_notice_text_width(first,n.size,n.vi))
        text=rest
    }
    if n.count==0 {return}
    n.line_height=vi_line_height(n.size) if n.vi else n.size+3
    w:=f32(largest+2*n.padding)
    h:=f32(i32(n.count)*n.line_height+8)
    y:=f32(71 if g.area==.Farm else 20)
    if n.practice {
        action:=hud_action_strip(sw,sh)
        y=min(sh-205,action.y-h-8)
    }
    x:=(sw-w)*0.5
    // These are the exact visible card rectangles, not guessed widths. Test
    // the resulting pill against each and move below any actual overlap.
    profile:=hud_profile_rect(g)
    status:=hud_save_status_rect(g)
    keepouts:=[5]rl.Rectangle{{16,16,258,87},{sw-231,16,215,87},{(sw-342)/2,16,342,47},status,profile}
    if g.area!=.Farm {keepouts[2]={}}
    if !n.practice {
        for _ in 0..<len(keepouts) {
            for item in keepouts {
                if item.width>0 && rl.CheckCollisionRecs({x-6,y-6,w+12,h+12},item) {
                    y=max(y,item.y+item.height+8)
                }
            }
        }
    }
    n.rect={x,max(0,y),w,h}
    return
}

hud_notice_draw :: proc(g:^Game,sw,sh:f32) {
    hud_notice_paint(g,hud_notice_geometry(g,sw,sh),sw)
}

hud_notice_paint :: proc(g:^Game,n:Hud_Notice,sw:f32) {
    if n.count==0 {return}
    r:=n.rect
    paper,ink:=rl.Fade(art_cream,0.97),art_ink
    if g.high_contrast {paper,ink=SCENERY_HC_WHITE,SCENERY_HC_INK}
    art_round(r.x,r.y,r.width,r.height,0.47,paper)
    for i in 0..<n.count {
        line:=n.rows[i]
        y:=r.y+4+f32(i)*f32(n.line_height)
        if n.vi {
            vi_draw(line,i32((sw-f32(vi_width(line,n.size)))*0.5),i32(y),n.size,ink)
        } else {
            art_center(fmt.ctprintf("%s",line),sw*0.5,y,n.size,ink)
        }
    }
}

hud_notice_hit :: proc(g:^Game,p:rl.Vector2,sw,sh:f32)->bool {
    n:=hud_notice_geometry(g,sw,sh)
    return n.count>0 && rl.CheckCollisionPointRec(p,n.rect)
}

// root-odin-test: hud_notice_utf8_model_test
hud_notice_utf8_model_test :: proc(t:^testing.T) {
    phrase:="Không thể lưu tiến độ ngay. Hãy đợi cửa sổ kia."
    available:=vi_width("Không thể lưu",16)
    first,rest:=hud_notice_break(phrase,available,16,true)
    testing.expect(t,first=="Không thể lưu" && rest=="tiến độ ngay. Hãy đợi cửa sổ kia." &&
        vi_supported(first) && vi_supported(rest),
        "wrapping Vietnamese notices keeps accents and exact words")
    long_word:="ắắắắắắắ"
    head,tail:=hud_notice_break(long_word,vi_width("ắắ",16),16,true)
    testing.expect(t,head=="ắắ" && tail=="ắắắắắ" && vi_supported(head) && vi_supported(tail),
        "a long token is split on UTF-8 character boundaries")
    first,rest=hud_notice_break("Khong the luu som\r\nMoi thu lai.",vi_width("Khong the",16),16,true)
    testing.expect(t,first=="Khong the" && rest=="luu som\r\nMoi thu lai.",
        "a soft wrap retains the complete following paragraph")
    first,rest=hud_notice_break(rest,vi_width("luu som",16),16,true)
    testing.expect(t,first=="luu som" && rest=="Moi thu lai.",
        "an exact-width paragraph does not include the CR or drop the next sentence")
    first,rest=hud_notice_break("First paragraph.\rSecond sentence.",1000,18,false)
    testing.expect(t,first=="First paragraph." && rest=="Second sentence.",
        "a bare CR is also a paragraph boundary in English")
    g:=new_game()
    tell(&g,"One\nTwo\nThree\nFour\nFive")
    pages:=hud_notice_geometry(&g,960,600)
    testing.expect(t,pages.count==4 && pages.rows[3]=="Four...",
        "a fifth paragraph produces an ellipsis in the visible fourth row")
    g.demo_mode=true;g.vi_ui=true
    tell(&g,practice_first_action(.Rest,true))
    n:=hud_notice_geometry(&g,960,600)
    testing.expect(t,n.count>0 && n.practice && n.vi && n.rect.y+n.rect.height<hud_action_strip(960,600).y,
        "Practice's own notice uses the shared visible rectangle above the action strip")
    point:=rl.Vector2{n.rect.x+5,n.rect.y+5}
    testing.expect(t,hud_notice_hit(&g,point,960,600),"visible notice consumes user clicks")
    g.notice_t=0
    testing.expect(t,!hud_notice_hit(&g,point,960,600),"expired notice keeps no hit rectangle")
}
