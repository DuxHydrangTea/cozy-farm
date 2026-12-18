package cozy_farm_runtime

import "core:testing"

farmhouse_chimney_scene :: proc(g:^Game,elapsed:f32,clean:bool)->(bool,i32) {
    if g.area!=.Farm || g.high_contrast || clean || !night(g.clock) {return false,0}
    if !(elapsed>0 && elapsed<1.0e7) {return true,0}
    return true,i32(elapsed*4)%5
}

farmhouse_chimney_draw :: proc(g:^Game,elapsed:f32,view:Draw_View,clean:bool) {
    show,frame:=farmhouse_chimney_scene(g,elapsed,clean)
    if show {_=farm_structure_draw(.Chimney_Smoke,BED_POS+{18,-109},false,view,frame)}
}

test_farmhouse_chimney_smoke :: proc(t:^testing.T) {
    g:=new_game()
    g.demo_mode=true
    g.clock=DUSK-1
    show,frame:=farmhouse_chimney_scene(&g,0.75,false)
    testing.expect(t,!show && frame==0)
    g.clock=DUSK
    before:=g
    show,frame=farmhouse_chimney_scene(&g,0,false)
    testing.expect(t,show && frame==0)
    show,frame=farmhouse_chimney_scene(&g,0.75,false)
    testing.expect(t,show && frame==3 && g==before)
    show,frame=farmhouse_chimney_scene(&g,1.25,false)
    testing.expect(t,show && frame==0)
    show,_=farmhouse_chimney_scene(&g,0.75,true)
    testing.expect(t,!show)
    g.high_contrast=true
    show,_=farmhouse_chimney_scene(&g,0.75,false)
    testing.expect(t,!show)
    g.high_contrast=false
    g.area=.Town
    show,_=farmhouse_chimney_scene(&g,0.75,false)
    testing.expect(t,!show)
    r:=farm_structure_bounds(.Chimney_Smoke,BED_POS+{18,-109})
    testing.expect(t,r.y+r.height<BED_POS.y-95 && !farm_structure_draw(.Chimney_Smoke,BED_POS,true,{}))
}
