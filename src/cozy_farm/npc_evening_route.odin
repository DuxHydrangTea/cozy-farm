package cozy_farm_runtime

import rl "vendor:raylib"

NEIGHBOR_EVENING_START :: DUSK-42
NEIGHBOR_EVENING_ARRIVE :: DUSK+14
@(rodata) NEIGHBOR_EVENING_POINTS := [2]rl.Vector2{{736,502},{1248,498}}

// Keep both existing patrol loops. Blend continuously onto walkable
// meeting places where the two neighbors stay reachable after dusk.
neighbor_evening_position :: proc(clock:f32,index:int,roam:rl.Vector2)->rl.Vector2 {
    if index<0 || index>=len(NEIGHBOR_EVENING_POINTS) || !(clock>=NEIGHBOR_EVENING_START) {return roam}
    a:=clamp((clock-NEIGHBOR_EVENING_START)/(NEIGHBOR_EVENING_ARRIVE-NEIGHBOR_EVENING_START),0,1)
    smooth:=a*a*(3-2*a)
    return roam+(NEIGHBOR_EVENING_POINTS[index]-roam)*smooth
}

test_neighbor_evening_route :: proc() {
    g:=new_game();g.area=.Town;g.day=3
    for i in 0..<len(QUEST_NPCS) {
        path_ok:=true
        for k in 0..<int(4*(NEIGHBOR_EVENING_ARRIVE-NEIGHBOR_EVENING_START+2)) {
            t:=NEIGHBOR_EVENING_START-1+f32(k)*0.25
            a,b:=npc_roam_at(t,i),npc_roam_at(t+0.25,i)
            path_ok=path_ok && walk_route_open(.Town,a) && walk_route_open(.Town,b) &&
                distance_sq(a,b)<16 && walk_route_segment_clear(.Town,a,b)
        }
        g.clock=NEIGHBOR_EVENING_ARRIVE+2
        at:=npc_position(&g,i)
        g.player=at
        g.guide.pin=favor_track_waypoint(i)
        pin,_,ok:=quest_waypoint_target(&g)
        test_require(path_ok && at==NEIGHBOR_EVENING_POINTS[i] && !npc_character_pose(&g,i).moving &&
            target_at(&g,at)==Target{.NPC,i} && ok && pin==at,
            "normal evening patrol settles smoothly along walkable ground and keeps talk, markers and pins at one point")
    }
    g.clock=NEIGHBOR_EVENING_START-1
    test_require(npc_character_pose(&g,0).moving,"neighbors still walk in their old daytime patrol")
    g.day=7;g.clock=FESTIVAL_OPEN
    test_require(npc_position(&g,0)==festival_neighbor_point(0) &&
        npc_position(&g,1)==festival_neighbor_point(1) && !npc_character_pose(&g,1).moving,
        "the existing Festival meeting spots take precedence over evening patrols")
    g.clock=FESTIVAL_CLOSE
    test_require(npc_position(&g,1)!=festival_neighbor_point(1) &&
        walk_route_find(.Town,GATE_TOWN,npc_position(&g,1)).found,
        "festival close resumes the same walkable normal-route behavior")
}
