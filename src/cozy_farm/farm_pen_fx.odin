package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Pen_Fx_Kind :: enum {None,Fed,Collected}
Pen_Fx :: struct {kind:Pen_Fx_Kind, item:Item, count:int, life:f32}
PEN_FX_SECONDS :: f32(0.7)

// Observe only the exact, already validated pen transaction. The caller has
// updated the game; previews and failed interactions have zero stock delta.
pen_fx_record :: proc(s:^Session,b:Beast,before:[Item]int) {
    if s.game.area!=.Farm || !care_beast_valid(b) {return}
    product:=beast_product(b)
    units:=s.game.inv[product]-before[product]
    if units>0 {
        s.pen_fx[b]={.Collected,product,units,PEN_FX_SECONDS}
        return
    }
    total,kinds:=0,0
    food:=Item.None
    for item in Item {
        if !feed_crop(item) {continue}
        spent:=before[item]-s.game.inv[item]
        if spent<=0 {continue}
        food=item
        kinds+=1
        total+=spent
    }
    if total>0 {s.pen_fx[b]={.Fed,food if kinds==1 else .None,total,PEN_FX_SECONDS}}
}

pen_fx_rise :: proc(f:Pen_Fx,reduced:bool)->f32 {
    return 0 if reduced else 16*clamp(1-f.life/PEN_FX_SECONDS,0,1)
}

pen_fx_visible :: proc(s:^Session)->bool {
    return s.game.area==.Farm && s.game.panel==.None && !s.studio.active &&
        !s.photo_requested && s.fade<=0
}

pen_fx_copy :: proc(f:Pen_Fx,vi:bool)->string {
    if f.kind==.None {return ""}
    if f.item==.None {
        return fmt.tprintf("Đã cho ăn %d phần",f.count) if vi else fmt.tprintf("Fed %d portions",f.count)
    }
    label:=chest_vi_item(f.item) if vi else string(item_name(f.item))
    if f.kind==.Fed {
        return fmt.tprintf("Đã cho ăn: %s x%d",label,f.count) if vi else fmt.tprintf("Fed: %s x%d",label,f.count)
    }
    return fmt.tprintf("Đã lấy: %s x%d",label,f.count) if vi else fmt.tprintf("Collected: %s x%d",label,f.count)
}

pen_fx_draw :: proc(s:^Session) {
    if !pen_fx_visible(s) {return}
    for f,kind in s.pen_fx {
        if f.life<=0 || f.kind==.None {continue}
        pos:=pen_pos(kind)
        pos.y-=55
        p:=rl.GetWorldToScreen2D(pos,s.camera)
        text:=pen_fx_copy(f,s.game.vi_ui)
        cap_ink:=SCENERY_HC_WHITE if s.game.high_contrast else art_cream
        paper:=SCENERY_HC_INK if s.game.high_contrast else art_deep
        size:=i32(14)
        width:=f32(vi_width(text,size)) if s.game.vi_ui else f32(rl.MeasureText(fmt.ctprintf("%s",text),size))
        half:=(width+42)/2
        if !fx_projected_visible(p,f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()),half) {continue}
        top:=p.y-pen_fx_rise(f,s.reduced_motion)
        art_round(p.x-half,top,2*half,26,0.35,paper)
        art_tool_icon(f.item,p.x-half+13,top+13,cap_ink)
        if s.game.vi_ui {vi_draw(text,i32(p.x-half+26),i32(top+3),size,cap_ink)}
        else {art_text(fmt.ctprintf("%s",text),p.x-half+26,top+6,size,cap_ink)}
    }
}

test_farm_pen_fx :: proc() {
    s:=Session{game=new_game()}
    g:=&s.game
    g.inv[.Wheat]=1
    test_require(add_animal(g,.Chicken),"Farm R2 pen FX fixture adds a hen")
    t:=Target{.Pen,int(Beast.Chicken)}
    _=apply_target(&s,t,true)
    fed:=s.pen_fx[.Chicken]
    test_require(fed==Pen_Fx{.Fed,.Wheat,1,PEN_FX_SECONDS} && g.inv[.Wheat]==0,
        "Farm R2 pen FX reads the actual spent crop from the world single action")
    fx_step(&s,0.12)
    old:=s.pen_fx[.Chicken]
    _=apply_target(&s,t,true)
    test_require(s.pen_fx[.Chicken]==old,"Farm R2 feeding an already working animal does not restart the cue")
    g.animals[0]={kind=.Chicken,progress=1}
    g.inv[.Fertilizer]=INV_LIMIT
    _=apply_target(&s,t,true)
    test_require(s.pen_fx[.Chicken]==old && g.inv[.Egg]==0,
        "Farm R2 rolled-back collection never plays a successful product cue")
    g.inv[.Fertilizer]=0
    _=apply_target(&s,t,true)
    test_require(s.pen_fx[.Chicken]==Pen_Fx{.Collected,.Egg,1,PEN_FX_SECONDS} && g.inv[.Egg]==1,
        "Farm R2 successfully collected product gets a matching typed cue")
    test_require(add_animal(g,.Chicken),"Farm R2 pen FX fixture adds a second hen")
    g.inv[.Wheat]=1;g.inv[.Berry]=1
    snapshot:=g.inv
    farm_animals(g,.Chicken,.None,true)
    pen_fx_record(&s,.Chicken,snapshot)
    mixed:=s.pen_fx[.Chicken]
    test_require(mixed==Pen_Fx{.Fed,.None,2,PEN_FX_SECONDS} && pen_fx_copy(mixed,false)=="Fed 2 portions",
        "Farm R2 mixed batch reports the real count without guessing a single crop")
    fx_step(&s,0.2)
    test_require(pen_fx_rise(s.pen_fx[.Chicken],true)==0 && pen_fx_rise(s.pen_fx[.Chicken],false)>0 && pen_fx_visible(&s),
        "Farm R2 reduced motion keeps a still cue while ordinary animation rises")
    s.studio.active=true
    test_require(!pen_fx_visible(&s),"Farm R2 Studio excludes pen FX from clean exports")
    s.studio.active=false
    g.area=.Town
    test_require(!pen_fx_visible(&s),"Farm R2 pen cue cannot leak into town")
    fx_step(&s,PEN_FX_SECONDS)
    test_require(s.pen_fx[.Chicken]==Pen_Fx{},"Farm R2 pen cue expires instead of lingering during inactive frames")
    s.pen_fx[.Chicken]=fed
    fx_reset(&s)
    _=apply_target(&s,{.Pen,0},true)
    test_require(s.pen_fx[.Chicken]==Pen_Fx{},"Farm R2 reload/area reset and an invalid pen cannot show a success cue")
}
