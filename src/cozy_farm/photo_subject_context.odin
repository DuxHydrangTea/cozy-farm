package cozy_farm_runtime

import rl "vendor:raylib"

// A composition is chosen only on Tab/RB, from the current game (not the
// Studio sky or lighting preview). Nothing here replants, collects or pins.
Photo_Field_Bounds :: struct {lo,hi:rl.Vector2,count:int}
photo_field_include :: proc(b:^Photo_Field_Bounds,p:rl.Vector2) {
    if b.count==0 {b.lo=p;b.hi=p} else {
        b.lo={min(b.lo.x,p.x),min(b.lo.y,p.y)}
        b.hi={max(b.hi.x,p.x),max(b.hi.y,p.y)}
    }
    b.count+=1
}

photo_field_subject :: proc(g:^Game)->Photo_Anchor {
    grown,ripe:Photo_Field_Bounds
    for i in 0..<plot_capacity(g.level) {
        plot:=g.plots[i]
        if plot.crop<=.None || int(plot.crop)>=len(CROP_RULES) {continue}
        // Use the same world position as the live marker, not the assumed center
        // of a hard-coded grid. This also works on farms with repositioned slots.
        p,ok:=farm_chores_marker_point(g,{target={kind=.Plot,index=i},crop=plot.crop})
        if !ok {continue}
        photo_field_include(&grown,p)
        if plot.growth>=1 {photo_field_include(&ripe,p)}
    }
    if ripe.count>0 {return {(ripe.lo+ripe.hi)*0.5,"Ripe crops"}}
    if grown.count>0 {return {(grown.lo+grown.hi)*0.5,"Planted field"}}
    return {photo_field_center(g.level),"Crop field"}
}

photo_pen_subject :: proc(g:^Game)->Photo_Anchor {
    // A real occupied enclosure beats an empty but recently unlocked one.
    // Ready stock wins; then the larger herd; then canonical enclosure order.
    chosen:=Beast.None
    best_ready,best_count:=-1,0
    for b in Beast {
        if b==.None || g.level<beast_unlock(b) {continue}
        count:=beast_count(g,b)
        if count==0 {continue}
        ready:=care_collection_stock(g,b).ready
        if ready>best_ready || (ready==best_ready && count>best_count) {
            chosen,best_ready,best_count=b,ready,count
        }
    }
    if chosen==.None {chosen=.Duck if g.level>=beast_unlock(.Duck) else .Chicken}
    labels:=[Beast]cstring{.None="",.Chicken="Henhouse",.Duck="Duck pond",.Cow="Cow pasture",.Sheep="Sheep pen",.Bee="Apiary"}
    return {pen_pos(chosen),labels[chosen]}
}
