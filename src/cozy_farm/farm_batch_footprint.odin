package cozy_farm_runtime

import rl "vendor:raylib"

Farm_Batch_Footprint :: struct {
    tiles:[5]int,
    count:int,
    ready:bool,
}

farm_batch_footprint :: proc(g:^Game,t:Target,held,clean:bool)->(foot:Farm_Batch_Footprint) {
    if g==nil || !held || clean || g.area!=.Farm || g.panel!=.None ||
       t.kind!=.Plot || t.index<0 || t.index>=plot_capacity(g.level) {return}
    item:=selected_item(g)
    action,tiles,count:=farm_batch_targets(g,t.index,item)
    if count<2 {return}
    foot.tiles,foot.count=tiles,count
    if action==.Harvest {
        _,foot.ready=farm_batch_yield(g,tiles[:count])
    } else {foot.ready=has(g,item,count)}
    return
}

farm_batch_outline :: proc(box:rl.Rectangle,ready:bool,contrast:bool) {
    r:=rl.Rectangle{box.x+3,box.y+3,box.width-6,box.height-6}
    color:=art_cream if ready else art_gold
    if contrast {color=SCENERY_HC_WHITE}
    if ready {
        art_rect_outline(r,4,art_ink)
        art_rect_outline({r.x+1,r.y+1,r.width-2,r.height-2},2,color)
        return
    }
    // Dashes, not color, distinguish a batch with blocked resources.
    for i in 0..<4 {
        dx:=(f32(i)+0.2)*r.width/4
        dy:=(f32(i)+0.2)*r.height/4
        art_line(r.x+dx,r.y,r.x+dx+7,r.y,4,art_ink)
        art_line(r.x+dx,r.y+r.height,r.x+dx+7,r.y+r.height,4,art_ink)
        art_line(r.x,r.y+dy,r.x,r.y+dy+7,4,art_ink)
        art_line(r.x+r.width,r.y+dy,r.x+r.width,r.y+dy+7,4,art_ink)
        art_line(r.x+dx,r.y,r.x+dx+7,r.y,2,color)
        art_line(r.x+dx,r.y+r.height,r.x+dx+7,r.y+r.height,2,color)
        art_line(r.x,r.y+dy,r.x,r.y+dy+7,2,color)
        art_line(r.x+r.width,r.y+dy,r.x+r.width,r.y+dy+7,2,color)
    }
}

farm_batch_footprint_draw :: proc(g:^Game,t:Target,held:bool,view:Draw_View) {
    f:=farm_batch_footprint(g,t,held,false)
    for index in f.tiles[:f.count] {
        r:=plot_world_footprint(index)
        if draw_view_hits(view,r.x,r.y,r.x+r.width,r.y+r.height) {
            farm_batch_outline(r,f.ready,g.high_contrast)
        }
    }
}

test_farm_batch_footprint :: proc() {
    g:=new_game()
    g.tool_pin=.Wheat_Seed
    g.inv[.Wheat_Seed]=1
    target:=Target{.Plot,0}
    before:=g
    f:=farm_batch_footprint(&g,target,true,false)
    test_require(f.count==2 && f.tiles[0]==0 && f.tiles[1]==1 && !f.ready && g==before,
        "Farm R2 footprint previews only unlocked cardinal cells and shows blocked stock without mutation")
    g.inv[.Wheat_Seed]=2
    test_require(farm_batch_footprint(&g,target,true,false).ready &&
        farm_batch_footprint(&g,target,false,false).count==0 &&
        farm_batch_footprint(&g,target,true,true).count==0 &&
        farm_batch_footprint(&g,{.Plot,6},true,false).count==0,
        "Farm R2 footprint appears only with the modifier, enough resources and a playable target")
    g.plots[0]={crop=.Wheat,growth=1}
    g.plots[1]=g.plots[0]
    g.inv[.Wheat]=INV_LIMIT-1
    f=farm_batch_footprint(&g,target,true,false)
    test_require(f.count==2 && !f.ready,"Farm R2 full crop bag dashes the exact harvest preview")
    g.inv[.Wheat]-=1
    test_require(farm_batch_footprint(&g,target,true,false).ready,"Farm R2 exact harvest capacity switches to solid")
    g.panel=.Map
    test_require(farm_batch_footprint(&g,target,true,false).count==0,"Farm R2 footprint never shows under a panel")
}
