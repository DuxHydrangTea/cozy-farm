package cozy_farm_runtime

import rl "vendor:raylib"

render_animal_places_match :: proc(g:^Game, elapsed:f32)->bool {
    positions:=render_animal_places(g,elapsed)
    if len(positions)!=len(g.animals) {return false}
    for i in 0..<len(g.animals) {
        // Equality is exact, not an approximate positional / screenshot tolerance.
        if positions[i]!=animal_pos(g,i,elapsed) {return false}
    }
    return true
}

test_render_animal_places :: proc() {
    g:=new_game()
    g.level=4
    g.clock=178
    g.animals[0]={.Duck,20,0.55}
    g.animals[2]={.Cow,0,1}
    g.animals[4]={.Bee,17,0.8}
    g.animals[7]={.Duck,0,0}
    g.animals[10]={.Chicken,26,0.41}
    g.animals[14]={.Sheep,0,1}
    g.animals[16]={.Bee,0,1}
    g.animals[19]={.Duck,22,0.04}
    before:=g
    test_require(render_animal_places_match(&g,18.45),
        "render-animal-places/mixed species and empty gaps exactly match each legacy slot")

    points:=render_animal_places(&g,18.45)
    test_require(points[1]==(rl.Vector2{}) && points[18]==(rl.Vector2{}) &&
        points[0]!=(rl.Vector2{}) && points[19]!=(rl.Vector2{}) && points[0]!=points[19],
        "render-animal-places/empty entries stay empty and nonadjacent ducks retain different ranks")

    advance:=render_animal_places(&g,263.25)
    repeat:=render_animal_places(&g,18.45)
    test_require(advance[4]!=points[4] && repeat==points && g==before,
        "render-animal-places/elapsed positions are fresh and neither Game nor prior samples change")

    for &animal,i in g.animals {
        animal={kind=Beast(1+i%5),feed=f32(i%3)*13,progress=f32(i%3)/2}
    }
    clocks:=[6]f32{0,2,DUSK-5,DUSK-2,DUSK+4,DUSK+25}
    phases:=[3]f32{0,4.75,204.125}
    full_match:=true
    for c in clocks {
        g.clock=c
        before=g
        for phase in phases {
            full_match=full_match && render_animal_places_match(&g,phase) && g==before
        }
    }
    test_require(full_match,
        "render-animal-places/full herd matches exactly at dawn, dusk and shelter across all feeds and phases")

    kind_number:=-1
    g.animals[2].kind=Beast(kind_number)
    g.animals[15].kind=Beast(kind_number)
    empty:=render_animal_places(nil,12.0)
    test_require(render_animal_places_match(&g,12.0) && empty==([20]rl.Vector2{}),
        "render-animal-places/defensive legacy fallback for an invalid kind and empty result for nil")
}

