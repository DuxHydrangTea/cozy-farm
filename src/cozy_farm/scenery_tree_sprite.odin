package cozy_farm_runtime

import rl "vendor:raylib"

Scenery_Tree_Kind :: enum { Oak, Birch, Spruce, Fruit }
Scenery_Tree_Sprite :: struct {
    path:cstring,
    width,height:i32,
    source:rl.Rectangle,
    foot:rl.Vector2,
}

// The central frame is the complete tree, between the stump and the isolated
// crown. Source bounds include the artist's shadow; foot is the solid trunk
// bottom measured from the cropped source, not the shadow or the sheet edge.
@(rodata) SCENERY_TREES := [Scenery_Tree_Kind]Scenery_Tree_Sprite{
    .Oak    = {"assets/Trees/Big_Oak_Tree.png",192,80,{75,9,41,63},{21.5,55}},
    .Birch  = {"assets/Trees/Big_Birch_Tree.png",96,80,{33,1,30,69},{16,63}},
    .Spruce = {"assets/Trees/Big_Spruce_tree.png",192,80,{78,3,36,69},{18.5,61}},
    .Fruit  = {"assets/Trees/Big_Fruit_Tree.png",96,64,{34,7,27,46},{14,41}},
}
@(private) scenery_trees:[Scenery_Tree_Kind]Character_Atlas

scenery_tree_assets_open :: proc()->int {
    loaded:=0
    for sprite,kind in SCENERY_TREES {
        if character_atlas_open(&scenery_trees[kind],sprite.path,sprite.width,sprite.height) {loaded+=1}
    }
    return loaded
}

scenery_tree_assets_close :: proc() {
    for &atlas in scenery_trees {character_atlas_close(&atlas)}
}

scenery_tree_kind :: proc(town:bool,index:int)->Scenery_Tree_Kind {
    farm_types := [7]Scenery_Tree_Kind{.Oak,.Birch,.Spruce,.Oak,.Fruit,.Spruce,.Birch}
    town_types := [7]Scenery_Tree_Kind{.Fruit,.Oak,.Birch,.Fruit,.Spruce,.Oak,.Oak}
    pick:=clamp(int(art_noise(index)*7),0,6)
    return town_types[pick] if town else farm_types[pick]
}

scenery_tree_sprite_geometry :: proc(sprite:Scenery_Tree_Sprite,x,y,scale:f32)->(dest:rl.Rectangle,origin:rl.Vector2) {
    // Keep the old 96-unit silhouette height and y+14 ground contact.
    s:=96*scale/sprite.foot.y
    return {x,y+14*scale,sprite.source.width*s,sprite.source.height*s}, {sprite.foot.x*s,sprite.foot.y*s}
}

scenery_tree_sprite_draw :: proc(x,y,scale:f32,kind:Scenery_Tree_Kind,season_index:int)->bool {
    texture:=scenery_trees[kind].texture
    if texture.id==0 {return false}
    sprite:=SCENERY_TREES[kind]
    dest,origin:=scenery_tree_sprite_geometry(sprite,x,y,scale)
    // Subtle seasonal color changes keep recognizable species and silhouettes.
    tints:=[4]rl.Color{rl.WHITE,{246,255,236,255},{255,223,178,255},{203,222,244,255}}
    rl.DrawTexturePro(texture,sprite.source,dest,origin,0,tints[clamp(season_index,0,3)])
    return true
}
