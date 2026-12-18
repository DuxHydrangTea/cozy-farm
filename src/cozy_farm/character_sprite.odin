package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

// Atlases are private, optional local files. Never embed them or include them in releases.
Character_Atlas :: struct {texture:rl.Texture2D}

character_atlas_open :: proc(atlas:^Character_Atlas,path:cstring,w,h:i32)->bool {
    if atlas==nil || !rl.IsWindowReady() || path==nil || w<=0 || h<=0 {return false}
    character_atlas_close(atlas)
    file:=path
    if !rl.FileExists(file) {
        base:=rl.GetApplicationDirectory()
        if base==nil {return false}
        file=fmt.ctprintf("%s/%s",base,path)
        if !rl.FileExists(file) {return false}
    }
    data:=rl.LoadImage(file)
    if data.data==nil {return false}
    defer rl.UnloadImage(data)
    if data.width!=w || data.height!=h {return false}
    texture:=rl.LoadTextureFromImage(data)
    if texture.id==0 {return false}
    rl.SetTextureFilter(texture,.POINT)
    atlas.texture=texture
    return true
}

character_atlas_close :: proc(atlas:^Character_Atlas) {
    if atlas==nil {return}
    if atlas.texture.id!=0 && rl.IsWindowReady() {rl.UnloadTexture(atlas.texture)}
    atlas^={}
}

character_atlas_draw :: proc(atlas:^Character_Atlas,source:rl.Rectangle,feet:rl.Vector2,scale:f32,flip:=false,anchor:=rl.Vector2{-1,-1})->bool {
    if atlas==nil || atlas.texture.id==0 || !(scale>0 && scale<=16) ||
       !(source.x>=0 && source.y>=0 && source.width>0 && source.height>0 &&
         source.x+source.width<=f32(atlas.texture.width) && source.y+source.height<=f32(atlas.texture.height)) {return false}
    src:=source
    ax,ay:=anchor.x,anchor.y
    if ax<0 {ax=source.width/2}
    if ay<0 {ay=source.height}
    if flip {src.width=-src.width;ax=source.width-ax}
    rl.DrawTexturePro(atlas.texture,src,{feet.x,feet.y,source.width*scale,source.height*scale},{ax*scale,ay*scale},0,rl.WHITE)
    return true
}
