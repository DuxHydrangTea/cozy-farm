package cozy_farm_runtime

import rl "vendor:raylib"

// Session-only survey. Stable plot ordinals are the production grid IDs, not
// positions in a filtered list. The board never calls a farm/storage action.
Farm_Chore_Filter :: enum {All, Ready, Growing, Blocked, Pens}
Farm_Chore_Plot_State :: enum {Locked, Empty, Growing, Ready, Blocked}
Farm_Chore_Plot :: struct {
    state:Farm_Chore_Plot_State,
    crop:Crop,
    item:Item,
    remaining:f32,
    day,second:int,
}
Farm_Chore_Marker :: struct {target:Target,crop:Crop}
Farm_Chores :: struct {filter:Farm_Chore_Filter, plot:int, pen:Beast, marker:Farm_Chore_Marker}
Farm_Chore_Stock :: struct {ready,room,collectible:int}
Farm_Chore_Survey :: struct {
    plots:[36]Farm_Chore_Plot,
    crops:[Item]Farm_Chore_Stock,
    pens:[Beast]Care_Collection_Stock,
    ready,growing,blocked,collectible,animal_ready,animal_collectible,fertilizer_room:int,
}
Farm_Chore_Batch :: struct {tiles:[5]int,count:int,items:[Item]int,fits:bool}
Farm_Chore_Space :: struct {needed,can_store:int}

farm_chores_room :: proc(g:^Game,item:Item)->int {
    return clamp(INV_LIMIT-g.inv[item],0,INV_LIMIT)
}

farm_chores_plot :: proc(g:^Game,i:int)->(p:Farm_Chore_Plot) {
    p.day,p.second=-1,-1
    if i<0 || i>=plot_capacity(g.level) {return}
    tile:=g.plots[i]
    p.crop=tile.crop
    if tile.crop==.None {p.state=.Empty;return}
    p.item=crop_produce(tile.crop)
    if tile.growth>=1 {
        p.state=.Ready if farm_chores_room(g,p.item)>0 else .Blocked
        return
    }
    p.state=.Growing
    p.remaining=crop_work_left(g,tile)
    p.day,p.second=planting_maturity(g.day,g.clock,p.remaining)
    return
}

farm_chores_survey :: proc(g:^Game)->(view:Farm_Chore_Survey) {
    for &p,i in view.plots {
        p=farm_chores_plot(g,i)
        switch p.state {
        case .Ready,.Blocked:
            view.crops[p.item].ready+=1
            view.ready+=1
            if p.state==.Blocked {view.blocked+=1}
        case .Growing: view.growing+=1
        case .Locked,.Empty:
        }
    }
    for &stock,item in view.crops {
        if stock.ready==0 {continue}
        stock.room=farm_chores_room(g,item)
        stock.collectible=min(stock.ready,stock.room)
        view.collectible+=stock.collectible
    }
    view.fertilizer_room=farm_chores_room(g,.Fertilizer)
    for pen in Beast {
        view.pens[pen]=care_collection_stock(g,pen)
        view.animal_ready+=view.pens[pen].ready
        view.animal_collectible+=view.pens[pen].collectible
    }
    // The production rules give each species a different product, but every
    // collection also uses the *same* fertilizer stack.
    view.animal_collectible=min(view.animal_collectible,view.fertilizer_room)
    return
}

farm_chores_match :: proc(state:Farm_Chore_Plot_State,filter:Farm_Chore_Filter)->bool {
    switch filter {
    case .All: return true
    case .Ready: return state==.Ready || state==.Blocked
    case .Growing: return state==.Growing
    case .Blocked: return state==.Blocked
    case .Pens: return false
    }
    return false
}

farm_chores_next_plot :: proc(v:^Farm_Chore_Survey,f:Farm_Chore_Filter,active,dx,dy:int)->int {
    if active<0 || active>=len(v.plots) || (dx==0 && dy==0) {return active}
    x,y:=active%PLOT_COLUMNS+dx,active/PLOT_COLUMNS+dy
    for x>=0 && x<PLOT_COLUMNS && y>=0 && y<len(v.plots)/PLOT_COLUMNS {
        i:=y*PLOT_COLUMNS+x
        if farm_chores_match(v.plots[i].state,f) {return i}
        x+=dx;y+=dy
    }
    return active
}

farm_chores_nearest :: proc(g:^Game)->int {
    if g.area!=.Farm {return -1}
    best:=-1
    score:f32
    for i in 0..<plot_capacity(g.level) {
        p:=g.plots[i]
        if p.crop==.None || p.growth<1 || farm_chores_room(g,crop_produce(p.crop))==0 {continue}
        d:=distance_sq(g.player,plot_pos(i))
        if best<0 || d<score {best,score=i,d}
    }
    return best
}

farm_chores_batch :: proc(g:^Game,plot:int)->(out:Farm_Chore_Batch) {
    if plot<0 || plot>=plot_capacity(g.level) {return}
    selected:=g.plots[plot]
    if selected.crop==.None || selected.growth<1 {return}
    action,tiles,count:=farm_batch_targets(g,plot,.None)
    if action!=.Harvest || count<2 {return}
    out.tiles,out.count=tiles,count
    out.items,out.fits=farm_batch_yield(g,tiles[:count])
    return
}

farm_chores_space :: proc(g:^Game,item:Item,take:int)->(result:Farm_Chore_Space) {
    if !storage_valid_item(item) {return}
    result.needed=max(0,take-farm_chores_room(g,item))
    if result.needed==0 {return}
    if farm_chest_near(g) {
        result.can_store=storage_projection(g,item,result.needed,true).amount
    } else {
        // At a distance these figures describe capacity IF you go to the
        // farmhouse chest; they do not bypass the transfer's reach check.
        result.can_store=min(result.needed, g.inv[item], max(0,STASH_ITEM_LIMIT-g.stash[item]))
    }
    return
}

farm_chores_selected_marker :: proc(g:^Game,d:^Farm_Chores)->Farm_Chore_Marker {
    if g.area!=.Farm {return {}}
    if d.filter==.Pens {
        if care_collection_stock(g,d.pen).ready>0 {return {target={kind=.Pen,index=int(d.pen)}}}
        return {}
    }
    p:=farm_chores_plot(g,d.plot)
    if p.crop==.None || !farm_chores_match(p.state,d.filter) {return {}}
    return {target={kind=.Plot,index=d.plot},crop=p.crop}
}

farm_chores_marker_point :: proc(g:^Game,m:Farm_Chore_Marker)->(rl.Vector2,bool) {
    if g.area!=.Farm {return {},false}
    #partial switch m.target.kind {
    case .Plot:
        i:=m.target.index
        if i>=0 && i<plot_capacity(g.level) && m.crop!=.None && g.plots[i].crop==m.crop {
            return plot_pos(i),true
        }
    case .Pen:
        i:=m.target.index
        if i>int(Beast.None) && i<len(BEAST_RULES) && care_collection_stock(g,Beast(i)).ready>0 {
            return pen_pos(Beast(i)),true
        }
    }
    return {},false
}

farm_chores_prune :: proc(s:^Session) {
    if s.chores.marker.target.kind==.None {return}
    if _,valid:=farm_chores_marker_point(&s.game,s.chores.marker);!valid {s.chores.marker={}}
}

farm_chores_toggle_marker :: proc(s:^Session) {
    m:=farm_chores_selected_marker(&s.game,&s.chores)
    if m.target.kind==.None {return}
    if m==s.chores.marker {s.chores.marker={}}
    else {s.chores.marker=m}
}

farm_chores_diamond :: proc(p:rl.Vector2,r:f32,fill:rl.Color) {
    left,right:=p+{-r,0},p+{r,0}
    rl.DrawTriangle(left,right,p+{0,-r},fill)
    rl.DrawTriangle(left,p+{0,r},right,fill)
}

farm_chores_world_draw :: proc(m:Farm_Chore_Marker,g:^Game) {
    p,valid:=farm_chores_marker_point(g,m)
    if !valid {return}
    // Above the position, so a map pin directly on the ground can coexist.
    a:=p+{0,-18};b:=p+{24,-39}
    fill:=rl.Color{53,100,135,255}
    outline:=rl.Color{250,249,231,255}
    if g.high_contrast {fill,outline=SCENERY_HC_INK,SCENERY_HC_WHITE}
    rl.DrawLineEx(a,b,4,outline)
    rl.DrawLineEx(a,b,2,fill)
    art_dot(a.x,a.y,2.4,outline)
    farm_chores_diamond(b,12,outline)
    farm_chores_diamond(b,9,fill)
    art_dot(b.x,b.y,2.0,outline)
}
