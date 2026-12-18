package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

FARM_TRANSPLANT_REACH :: f32(112)
Farm_Transplant :: struct {
    active:bool,
    from,to,day:int,
    plant:Plot,
}

farm_transplant_source :: proc(g:^Game,from:int)->bool {
    if g==nil || g.area!=.Farm || g.panel!=.Farm_Chores || from<0 ||
        from>=plot_capacity(g.level) || distance_sq(g.player,plot_pos(from))>FARM_TRANSPLANT_REACH*FARM_TRANSPLANT_REACH {return false}
    p:=g.plots[from]
    return p.crop!=.None && p.growth<1
}

farm_transplant_destination :: proc(g:^Game,v:Farm_Transplant,to:int)->bool {
    if !v.active || !farm_transplant_source(g,v.from) || g.day!=v.day || g.plots[v.from]!=v.plant ||
        to<0 || to>=plot_capacity(g.level) || to==v.from || g.plots[to].crop!=.None ||
        distance_sq(g.player,plot_pos(to))>FARM_TRANSPLANT_REACH*FARM_TRANSPLANT_REACH {return false}
    for adjacent in farm_cardinal_plots(v.from) {if adjacent==to {return true}}
    return false
}

farm_transplant_proposal :: proc(s:^Session)->Farm_Transplant {
    g:=&s.game
    if s.chores.filter==.Pens || !farm_transplant_source(g,s.chores.plot) {return {}}
    from:=s.chores.plot
    v:=Farm_Transplant{active=true,from=from,to=-1,day=g.day,plant=g.plots[from]}
    for i in farm_cardinal_plots(from) {
        if farm_transplant_destination(g,v,i) {return v}
    }
    return {}
}

farm_transplant_begin :: proc(s:^Session)->bool {
    v:=farm_transplant_proposal(s)
    if v.active {s.chores.transplant=v}
    return v.active
}

farm_transplant_pick :: proc(s:^Session,to:int)->bool {
    if !farm_transplant_destination(&s.game,s.chores.transplant,to) {return false}
    s.chores.transplant.to=to
    return true
}

farm_transplant_cancel :: proc(s:^Session) {s.chores.transplant={}}

farm_transplant_confirm :: proc(s:^Session)->bool {
    g:=&s.game
    v:=s.chores.transplant
    if !farm_transplant_destination(g,v,v.to) {return false}
    // Retain subpixel simulation precision along with the serialized plot.
    g.plots[v.to],g.plots[v.from]=g.plots[v.from],Plot{}
    g.timing.plots[v.to],g.timing.plots[v.from]=g.timing.plots[v.from],Plot_Timing{}
    if s.chores.marker.target.kind==.Plot && s.chores.marker.target.index==v.from {s.chores.marker={}}
    s.chores.plot=v.to
    farm_transplant_cancel(s)
    tell(g,"Đã dời cây. Giữ nguyên mức lớn và phân bón." if g.vi_ui else
        "Transplanted. Growth and fertilizer unchanged.")
    return true
}

farm_transplant_button :: proc(r:rl.Rectangle)->rl.Rectangle {return {r.x+688,r.y+477,173,31}}

farm_transplant_input :: proc(s:^Session,r:rl.Rectangle,point:rl.Vector2,click:bool) {
    v:=s.chores.transplant
    if ui_back() || rl.IsKeyPressed(.G) || (click && rl.CheckCollisionPointRec(point,log_x(r))) {
        farm_transplant_cancel(s)
        return
    }
    if click {
        if rl.CheckCollisionPointRec(point,farm_transplant_button(r)) {
            _=farm_transplant_confirm(s)
            return
        }
        for i in farm_cardinal_plots(v.from) {
            if i>=0 && i<len(s.game.plots) && rl.CheckCollisionPointRec(point,farm_chores_tile(r,i)) {
                _=farm_transplant_pick(s,i)
                return
            }
        }
        return
    }
    col:=v.from%PLOT_COLUMNS
    if ui_up() {_=farm_transplant_pick(s,v.from-PLOT_COLUMNS);return}
    if ui_down() {_=farm_transplant_pick(s,v.from+PLOT_COLUMNS);return}
    if ui_left() {
        if col>0 {_=farm_transplant_pick(s,v.from-1)}
        return
    }
    if ui_right() {
        if col<PLOT_COLUMNS-1 {_=farm_transplant_pick(s,v.from+1)}
        return
    }
    if ui_accept() {_=farm_transplant_confirm(s)}
}

farm_transplant_draw :: proc(s:^Session,r:rl.Rectangle,ink:rl.Color,pad:bool) {
    g:=&s.game
    v:=s.chores.transplant
    from:=farm_chores_tile(r,v.from)
    art_rect_outline(from,2,ink)
    for i in farm_cardinal_plots(v.from) {
        if !farm_transplant_destination(g,v,i) {continue}
        farm_chores_button(g,farm_chores_tile(r,i),fmt.tprintf("%02d",i+1),fmt.tprintf("%02d",i+1),v.to==i,true,17)
    }
    x,y:=r.x+35,r.y+368
    en:=fmt.tprintf("Move crop from plot %02d",v.from+1)
    vi:=fmt.tprintf("Dời cây từ ô %02d",v.from+1)
    ready:=farm_transplant_destination(g,v,v.to)
    if ready {
        en=fmt.tprintf("%s to %02d",en,v.to+1)
        vi=fmt.tprintf("%s đến ô %02d",vi,v.to+1)
    }
    field_draft_text(g.vi_ui,en,vi,x,y,806,17,ink)
    field_draft_text(g.vi_ui,"Select a highlighted empty neighbor. Growth and fertilizer are kept.",
        "Chọn ô trống cạnh bên. Giữ nguyên mức lớn và phân đã bón.",x,y+27,806,15,ink)
    farm_chores_button(g,farm_transplant_button(r),"Move / A" if pad else "Move / Enter",
        "Dời / A" if pad else "Dời / Enter",true,ready)
    field_draft_text(g.vi_ui,"B: cancel" if pad else "Esc: cancel","B: hủy" if pad else "Esc: hủy",
        r.x+22,r.y+521,830,14,ink)
}

test_farm_transplant :: proc() {
    s:=Session{game=Game{day=2,level=1,panel=.Farm_Chores,player=plot_pos(0)}}
    g:=&s.game
    g.plots[0]={crop=.Berry,growth=0.63,fertilized=true}
    g.plots[9]={crop=.Wheat,growth=0.2}
    g.timing.plots[0]={crop=.Berry,sample={known=true,value=0.630000001,shown=0.63}}
    before:=g.plots
    kept:=g.timing.plots[0]
    stock:=g.inv
    test_require(farm_transplant_begin(&s) && !farm_transplant_confirm(&s) &&
        !farm_transplant_pick(&s,9) && !farm_transplant_pick(&s,10) &&
        farm_transplant_pick(&s,1) && g.plots==before,
        "Farm R3 transplant preview rejects occupied and diagonal plots and requires fresh confirmation")
    farm_transplant_cancel(&s)
    test_require(g.plots==before && !farm_transplant_confirm(&s),"Farm R3 cancel never moves or replants a crop")
    test_require(farm_transplant_begin(&s) && farm_transplant_pick(&s,1),"Farm R3 can reopen the same optional move")
    s.chores.marker={target={.Plot,0},crop=.Berry}
    test_require(farm_transplant_confirm(&s) && g.plots[0]==Plot{} && g.plots[1]==before[0] &&
        g.timing.plots[1]==kept && g.timing.plots[0]==Plot_Timing{} && g.inv==stock &&
        s.chores.marker.target.kind==.None && s.chores.plot==1 && !farm_transplant_confirm(&s),
        "Farm R3 confirmed move keeps growth precision, fertilizer and stock, clearing stale marker only once")
    r:=farm_chores_bounds(960,600)
    b:=farm_transplant_button(r);d:=farm_chores_direct_rect(r)
    test_require(b.x>=d.x+d.width && b.x+b.width<=r.x+r.width && b.y+b.height<=r.y+r.height,
        "Farm R3 move control fits compact Chores without covering Back to Farm")
    test_require(farm_transplant_begin(&s) && farm_transplant_pick(&s,0),"Farm R3 can choose empty original cell after move")
    g.day+=1
    test_require(!farm_transplant_confirm(&s) && g.plots[1]==before[0] && g.plots[0]==Plot{},
        "Farm R3 stale day rejects a confirmation without moving progress")
    farm_transplant_cancel(&s)
    g.level=0;s.chores.plot=5;g.player=plot_pos(5);g.plots[5]=before[0]
    test_require(farm_transplant_begin(&s) && !farm_transplant_pick(&s,6),
        "Farm R3 locked plot cannot receive a transplant")
    farm_transplant_cancel(&s)
    g.area=.Town
    test_require(!farm_transplant_begin(&s),"Farm R3 Town cannot remotely move a farm crop")
}
test_farm_transplant_ui :: proc() {
    s:=Session{game=new_game()}
    s.game.demo_mode=true
    s.game.panel=.Farm_Chores
    s.game.player=plot_pos(0)
    s.game.plots[0]={crop=.Wheat,growth=0.26,fertilized=true}
    before:=s.game.plots
    qa_press_key(&s,.G)
    qa_press_key(&s,.RIGHT)
    test_require(s.chores.transplant.active && s.chores.transplant.to==1 && s.game.plots==before,
        "Farm R3 native G plus arrow only previews move")
    qa_press_key(&s,.ESCAPE)
    test_require(!s.chores.transplant.active && s.game.panel==.Farm_Chores && s.game.plots==before,
        "Farm R3 native cancel closes only the move preview")
    qa_press_key(&s,.G)
    qa_press_key(&s,.RIGHT)
    qa_press_key(&s,.ENTER)
    test_require(s.game.plots[0]==Plot{} && s.game.plots[1]==before[0] && !s.chores.transplant.active &&
        profile_entry_status(SAVE_FILE,false)==.Missing,
        "Farm R3 native fresh confirmation moves crop once without writing a save")
}
