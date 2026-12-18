package cozy_farm_runtime

import "core:fmt"
import "core:os"
import "core:testing"
import rl "vendor:raylib"

Terrain_Ground_Art :: enum {Grass_1,Grass_2,Grass_3,Grass_4,Path,Farmland,Duck_Shore,Duck_Ripple,Gate_Pavement,Duck_Deck,Cloud_Silhouettes,Autumn_Wind,Fountain_Stone}
Terrain_Art_Sheet :: struct {path:cstring,width,height:i32}

@(rodata) TERRAIN_GROUND_SHEETS := [Terrain_Ground_Art]Terrain_Art_Sheet{
    .Grass_1={"assets/Tiles/Grass/Grass_1_Middle.png",16,16},
    .Grass_2={"assets/Tiles/Grass/Grass_2_Middle.png",16,16},
    .Grass_3={"assets/Tiles/Grass/Grass_3_Middle.png",16,16},
    .Grass_4={"assets/Tiles/Grass/Grass_4_Middle.png",16,16},
    .Path={"assets/Tiles/Grass/Path_Middle.png",16,16},
    .Farmland={"assets/Tiles/FarmLand/FarmLand_Tile.png",112,128},
    .Duck_Shore={"assets/Tiles/Water/Water_Tile_1.png",48,80},
    .Duck_Ripple={"assets/Tiles/Water/Water_Middle_Anim_1.png",128,16},
    .Gate_Pavement={"assets/Tiles/Pavement_Tiles.png",144,128},
    .Duck_Deck={"assets/Tiles/Bridge/Bridge_Wood.png",144,64},
    .Cloud_Silhouettes={"assets/Weather effects/Clouds.png",128,128},
    .Autumn_Wind={"assets/Weather effects/Wind_Anim.png",224,16},
    .Fountain_Stone={"assets/Tiles/Water/Water_Stone_Tile_1.png",48,80},
}
@(private) terrain_ground_atlases:[Terrain_Ground_Art]Character_Atlas

terrain_ground_assets_open :: proc()->int {
    loaded:=0
    for sheet,i in TERRAIN_GROUND_SHEETS {
        // The original opaque outside grass becomes transparent in memory
        // so the existing pen meadow/season remains visible at the corners.
        key:=rl.Color{62,137,72,255} if i==.Duck_Shore || i==.Fountain_Stone else rl.Color{}
        if character_atlas_open(&terrain_ground_atlases[i],sheet.path,sheet.width,sheet.height,key) {loaded+=1}
    }
    return loaded
}

terrain_ground_qa_open :: proc(requested:bool) {
    if !requested {return}
    loaded:=terrain_ground_assets_open()
    fmt.printf("QA_TERRAIN_ASSETS=%d/%d\n",loaded,len(TERRAIN_GROUND_SHEETS))
    if loaded!=len(TERRAIN_GROUND_SHEETS) {os.exit(1)}
}

terrain_ground_assets_close :: proc() {
    for &atlas in terrain_ground_atlases {character_atlas_close(&atlas)}
}

terrain_ground_texture :: proc(art:Terrain_Ground_Art)->rl.Texture2D {
    return terrain_ground_atlases[art].texture
}

terrain_ground_grass_draw :: proc(area:Area,season_index:int,view:Draw_View)->bool {
    texture:=terrain_ground_texture(Terrain_Ground_Art(clamp(season_index,0,3)))
    if texture.id==0 {return false}
    cells:=terrain_map_visible_cells(area,view)
    for row in cells.row_begin..<cells.row_end {
        for col in cells.col_begin..<cells.col_end {
            src,dst,ok:=terrain_map_draw_rects(area,{col,row},{},texture.width,texture.height)
            if ok {rl.DrawTexturePro(texture,src,dst,{},0,rl.WHITE)}
        }
    }
    return true
}

// Keep the coarse path footprint and rounded border that guide players today.
// Texture only the interior with a stable, globally aligned tile origin.
terrain_ground_path_rects :: proc(area:Area,cell:Terrain_Tile_Cell,interior:rl.Rectangle)->(src,dst:rl.Rectangle,ok:bool) {
    src,dst,ok=terrain_map_draw_rects(area,cell,{},TERRAIN_SOURCE_TILE_PX,TERRAIN_SOURCE_TILE_PX)
    if !ok {return {},{},false}
    l,t:=max(dst.x,interior.x),max(dst.y,interior.y)
    r,b:=min(dst.x+dst.width,interior.x+interior.width),min(dst.y+dst.height,interior.y+interior.height)
    if !(l<r && t<b) {return {},{},false}
    scale_x,scale_y:=src.width/dst.width,src.height/dst.height
    return {src.x+(l-dst.x)*scale_x,src.y+(t-dst.y)*scale_y,(r-l)*scale_x,(b-t)*scale_y},
           {l,t,r-l,b-t},true
}

terrain_ground_path_draw :: proc(area:Area,interior:rl.Rectangle,view:Draw_View) {
    texture:=terrain_ground_texture(.Path)
    if texture.id==0 || !(interior.width>0 && interior.height>0) {return}
    span:=Draw_View{interior.x,interior.y,interior.x+interior.width,interior.y+interior.height,true}
    if view.valid {
        span.left=max(span.left,view.left-DRAW_VIEW_GUARD)
        span.top=max(span.top,view.top-DRAW_VIEW_GUARD)
        span.right=min(span.right,view.right+DRAW_VIEW_GUARD)
        span.bottom=min(span.bottom,view.bottom+DRAW_VIEW_GUARD)
    }
    cells:=terrain_map_visible_cells(area,span)
    for row in cells.row_begin..<cells.row_end {
        for col in cells.col_begin..<cells.col_end {
            src,dst,ok:=terrain_ground_path_rects(area,{col,row},interior)
            if ok {rl.DrawTexturePro(texture,src,dst,{},0,rl.WHITE)}
        }
    }
}

// root-odin-test: terrain_ground_layer_headless_test
terrain_ground_layer_headless_test :: proc(t:^testing.T) {
    interior:=rl.Rectangle{35,67,30,20}
    src,dst,ok:=terrain_ground_path_rects(.Farm,{1,2},interior)
    testing.expect(t,ok && src=={1.5,1.5,14.5,10} && dst=={35,67,29,20},
                     "path clipping holds the atlas origin while retaining the original footprint")
    src,dst,ok=terrain_ground_path_rects(.Town,{2,2},interior)
    testing.expect(t,ok && src=={0,1.5,0.5,10} && dst=={64,67,1,20},
                     "adjacent path fragments share the tile boundary without a seam")
    src,dst,ok=terrain_ground_path_rects(.Town,{49,31},{1560,990,60,20})
    testing.expect(t,ok && src=={0,0,16,4} && dst=={1568,992,32,8},
                     "path fragments cannot cross the right or bottom boundary")
    _,_,ok=terrain_ground_path_rects(.Farm,{0,0},interior)
    testing.expect(t,!ok,"an unrelated ground cell draws no path fragment")
}
