package cozy_farm_runtime

import rl "vendor:raylib"

art_track_visible :: proc(view:Draw_View,x,y,w,h:f32)->bool {
    // Backing extends 2px around the route; endpoint caps/speckles are within
    // this envelope for production paths, also keeping narrow future paths.
    return draw_view_hits(view,x-3,y-3,x+max(w+3,15),y+max(h+3,11))
}
art_avenue_visible :: proc(view:Draw_View,x,y:f32)->bool {
    return draw_view_hits(view,x-1,y-1,x+34,y+17)
}

Festival_Decor_Group :: enum {Petals,Bunting,Lanterns}
festival_decor_visible :: proc(view:Draw_View,p:rl.Vector2,kind:Festival_Decor_Group)->bool {
    switch kind {
    case .Petals: return draw_view_hits(view,p.x-103,p.y+8,p.x+103,p.y+42)
    case .Bunting: return draw_view_hits(view,p.x-111,p.y-80,p.x+111,p.y-45)
    case .Lanterns: return draw_view_hits(view,p.x-94,p.y-24,p.x+94,p.y+14)
    }
    return true
}
