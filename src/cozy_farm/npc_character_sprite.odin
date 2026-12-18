package cozy_farm_runtime

import rl "vendor:raylib"

NPC_Character :: enum {Mira,Theo,Seeds,Animals,Tools,Market,Recipes}
NPC_Sprite_Spec :: struct {path:cstring,w,h:i32,scale:f32}
@(rodata) NPC_SPRITE_SPECS := [NPC_Character]NPC_Sprite_Spec{
    .Mira={"assets/NPCs (Premade)/Chef_Chloe.png",384,448,1.2},
    .Theo={"assets/NPCs (Premade)/Lumberjack_Jack.png",384,640,1.6},
    .Seeds={"assets/NPCs (Premade)/Farmer_Buba.png",384,832,1.5},
    .Animals={"assets/NPCs (Premade)/Farmer_Bob.png",384,832,1.5},
    .Tools={"assets/NPCs (Premade)/Miner_Mike.png",384,640,1.6},
    .Market={"assets/NPCs (Premade)/Fisherman_Fin.png",576,832,1.65},
    .Recipes={"assets/NPCs (Premade)/Bartender_Katy.png",384,448,1.5},
}
@(rodata) NPC_NEIGHBOR_SKINS := [2]NPC_Character{.Mira,.Theo}
@(rodata) NPC_MERCHANT_SKINS := [5]NPC_Character{.Seeds,.Animals,.Tools,.Market,.Recipes}
npc_character_atlases:[NPC_Character]Character_Atlas

npc_character_assets_open :: proc() {
    for role in NPC_Character {
        spec:=NPC_SPRITE_SPECS[role]
        _=character_atlas_open(&npc_character_atlases[role],spec.path,spec.w,spec.h)
    }
}

npc_character_assets_close :: proc() {
    for &atlas in npc_character_atlases {character_atlas_close(&atlas)}
}

NPC_Character_Pose :: struct {facing:Avatar_Dir,moving:bool,column:int}

npc_character_facing :: proc(delta:rl.Vector2)->Avatar_Dir {
    if abs(delta.x)>=abs(delta.y) && delta.x!=0 {return .East if delta.x>0 else .West}
    if delta.y<0 {return .North}
    return .South
}

npc_character_pose :: proc(g:^Game,index:int)->NPC_Character_Pose {
    if g==nil || index<0 || index>=len(QUEST_NPCS) {return {facing=.South}}
    talking:=g.panel==.NPC && g.npc_selected==index
    stationary:=festival_active(g)
    facing:=Avatar_Dir.South
    motion:rl.Vector2
    if talking {
        facing=npc_character_facing(g.player-npc_position(g,index))
    } else if !stationary {
        // Sample the same path the world uses, never a camera/render delta.
        t:=max(0,g.clock)
        motion=npc_roam_at(t+0.05,index)-npc_roam_at(t,index)
        facing=npc_character_facing(motion)
    }
    moving:=!talking && !stationary && g.panel==.None && g.clock<DAY_LENGTH &&
        distance_sq(motion,{})>0.000001
    rate:=f32(7) if moving else f32(4)
    return {facing=facing,moving=moving,column=(int(clamp(g.clock,0,DAY_LENGTH)*rate)+index)%6}
}

npc_character_idle :: proc(clock:f32,offset:int)->NPC_Character_Pose {
    return {facing=.South,column=(int(clamp(clock,0,DAY_LENGTH)*4)+offset)%6}
}

npc_character_source :: proc(pose:NPC_Character_Pose)->(source:rl.Rectangle,flip:bool) {
    row:=0
    if pose.facing==.West || pose.facing==.East {row=1}
    if pose.facing==.North {row=2}
    if pose.moving {row+=3}
    // Every populated frame ends at local Y=40 inclusive. Trim the atlas'
    // transparent perimeter but keep a fixed, centered pivot across frames.
    return {f32(64*clamp(pose.column,0,5)+16),f32(64*row+8),32,33},pose.facing==.West
}

npc_character_draw :: proc(role:NPC_Character,at:rl.Vector2,pose:NPC_Character_Pose)->bool {
    atlas:=&npc_character_atlases[role]
    if atlas.texture.id==0 {return false}
    source,flip:=npc_character_source(pose)
    rl.DrawCircleGradient(i32(at.x),i32(at.y+5),20,Q_SHADOW,{43,58,46,0})
    return character_atlas_draw(atlas,source,at,NPC_SPRITE_SPECS[role].scale,flip)
}

test_npc_character_model :: proc() {
    g:=new_game();g.area=.Town;g.day=2;g.clock=0
    before:=g
    mira:=npc_character_pose(&g,0)
    frame,flip:=npc_character_source(mira)
    test_require(mira.moving && mira.facing==.East && frame.y==264 && !flip && g==before,
        "NPC walk animation follows the same eastbound world path without editing gameplay")
    g.clock=50
    mira=npc_character_pose(&g,0)
    frame,flip=npc_character_source(mira)
    test_require(mira.facing==.West && frame.y==264 && flip,
        "Westbound movement mirrors the proper side locomotion strip")
    g.day=7;g.clock=FESTIVAL_OPEN
    fixed:=npc_position(&g,0)
    test_require(!npc_character_pose(&g,0).moving && npc_position(&g,0)==festival_neighbor_point(0),
        "Festivals retain their original stationary location and use idle art")
    g.panel=.NPC;g.npc_selected=0;g.player=fixed+{0,-21}
    pose:=npc_character_pose(&g,0)
    frame,flip=npc_character_source(pose)
    test_require(!pose.moving && pose.facing==.North && frame.y==136 && !flip && npc_character_pose(&g,0)==pose,
        "Talking faces the player with a stable idle frame at the frozen simulation clock")
    g.panel=.None;g.clock=DAY_LENGTH
    test_require(!npc_character_pose(&g,0).moving,
        "NPCs use idle navigation art when the simulation has reached its clock cap")
    test_require(NPC_NEIGHBOR_SKINS[0]==.Mira && NPC_NEIGHBOR_SKINS[1]==.Theo &&
        len(NPC_MERCHANT_SKINS)==len(STALL_POS) && npc_character_idle(0,3).column==3,
        "Both named neighbors and all five existing merchants have independent local art mappings")
}
