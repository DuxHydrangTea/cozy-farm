package cozy_farm_runtime

import rl "vendor:raylib"

Neighbor_Portrait :: struct {
    role:NPC_Character,
    source,card:rl.Rectangle,
    tint:rl.Color,
    monogram:cstring,
}

neighbor_portrait :: proc(npc:int, panel:rl.Rectangle)->(portrait:Neighbor_Portrait,ok:bool) {
    if npc<0 || npc>=len(NPC_NEIGHBOR_SKINS) {return {},false}
    source,_:=npc_character_source({facing=.South})
    // The idle front-facing row starts at frame zero. Crop off legs for the card.
    source.height=23
    neighbors:=QUEST_NPCS
    return {NPC_NEIGHBOR_SKINS[npc],source,{panel.x+24,panel.y+21,44,53},neighbors[npc].tint,
        "M" if npc==0 else "T"},true
}

neighbor_portrait_draw :: proc(npc:int,panel:rl.Rectangle) {
    p,ok:=neighbor_portrait(npc,panel)
    if !ok {return}
    rl.DrawRectangleRounded(p.card,0.34,5,Q_DARK)
    at:=rl.Vector2{p.card.x+p.card.width/2,p.card.y+40}
    if character_atlas_draw(&npc_character_atlases[p.role],p.source,at,1.25) {return}
    // Geometry-only release: a recognizable label stays available without asset I/O.
    rl.DrawCircle(i32(at.x),i32(p.card.y)+27,16,p.tint)
    quest_text(p.monogram,at.x-f32(rl.MeasureText(p.monogram,19))/2,p.card.y+17,19,Q_DARK)
}

test_neighbor_portrait :: proc() {
    panel:=rl.Rectangle{100,80,760,440}
    mira,m:=neighbor_portrait(0,panel)
    theo,t:=neighbor_portrait(1,panel)
    _,bad:=neighbor_portrait(2,panel)
    test_require(m && t && !bad && mira.role==.Mira && theo.role==.Theo &&
        mira.monogram=="M" && theo.monogram=="T" && mira.tint!=theo.tint,
        "conversation portraits map to existing distinct neighbor atlases and fallback cards")
    full,_:=npc_character_source({facing=.South})
    test_require(mira.source==theo.source && mira.source.x==full.x && mira.source.y==full.y &&
        mira.source.width==full.width && mira.source.height<full.height &&
        mira.source.x+mira.source.width<=f32(NPC_SPRITE_SPECS[.Mira].w) &&
        theo.source.y+theo.source.height<=f32(NPC_SPRITE_SPECS[.Theo].h),
        "portrait uses the stable atlas face crop without walking frames or atlas changes")
    test_require(mira.card.x+mira.card.width<panel.x+82 &&
        mira.card.y+mira.card.height<panel.y+88 && mira.card.width>=mira.source.width*1.25,
        "portrait leaves compact-panel name and greeting footprints clear at 960x600")
}
