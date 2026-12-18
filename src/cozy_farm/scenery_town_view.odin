package cozy_farm_runtime

import rl "vendor:raylib"

// Includes the shadow, front badge, and the longest sign at the larger contrast font.
TOWN_STALL_VIEW_X :: f32(176)
TOWN_STALL_VIEW_UP :: f32(88)
TOWN_STALL_VIEW_DOWN :: f32(44)

// Includes the animated head, quest bubble, ground shadow, and optional talk nameplate.
TOWN_ACTOR_VIEW_X :: f32(72)
TOWN_ACTOR_VIEW_UP :: f32(64)
TOWN_ACTOR_VIEW_DOWN :: f32(44)

art_stall_visible :: proc(p:rl.Vector2,view:Draw_View) -> bool {
    return draw_view_hits(view,p.x-TOWN_STALL_VIEW_X,p.y-TOWN_STALL_VIEW_UP,
        p.x+TOWN_STALL_VIEW_X,p.y+TOWN_STALL_VIEW_DOWN)
}

art_town_actor_visible :: proc(p:rl.Vector2,view:Draw_View) -> bool {
    return draw_view_hits(view,p.x-TOWN_ACTOR_VIEW_X,p.y-TOWN_ACTOR_VIEW_UP,
        p.x+TOWN_ACTOR_VIEW_X,p.y+TOWN_ACTOR_VIEW_DOWN)
}

test_scenery_town_view :: proc() {
    stall:=STALL_POS[3]
    merchant:=stall+rl.Vector2{68,45}
    sign_edge:=Draw_View{left=stall.x+150,top=stall.y-84,right=stall.x+170,bottom=stall.y-59,valid=true}
    shadow_edge:=Draw_View{left=stall.x-54,top=stall.y+28,right=stall.x-43,bottom=stall.y+40,valid=true}
    far_stall:=Draw_View{left=stall.x+184,top=stall.y-100,right=stall.x+219,bottom=stall.y+50,valid=true}
    test_require(art_stall_visible(stall,sign_edge) && art_stall_visible(stall,shadow_edge) &&
        !art_stall_visible(stall,far_stall),"Town stall clipping preserves wide signs and shadow edges but rejects distant stalls")

    marker_edge:=Draw_View{left=merchant.x-12,top=merchant.y-61,right=merchant.x+13,bottom=merchant.y-51,valid=true}
    name_edge:=Draw_View{left=merchant.x+18,top=merchant.y+29,right=merchant.x+49,bottom=merchant.y+37,valid=true}
    far_actor:=Draw_View{left=merchant.x+80,top=merchant.y-80,right=merchant.x+110,bottom=merchant.y+50,valid=true}
    test_require(art_town_actor_visible(merchant,marker_edge) && art_town_actor_visible(merchant,name_edge) &&
        !art_town_actor_visible(merchant,far_actor),"Town actor clipping retains bubbles and nameplates beyond the body")

    merchant_only:=Draw_View{left=merchant.x-3,top=merchant.y+22,right=merchant.x+4,bottom=merchant.y+26,valid=true}
    test_require(!art_stall_visible(stall,merchant_only) && art_town_actor_visible(merchant,merchant_only),
        "offscreen stall never hides a merchant's separately visible shadow")
    test_require(art_stall_visible(stall,{}) && art_town_actor_visible(merchant,{}),
        "invalid Town viewport fails open and preserves normal rendering")
}

