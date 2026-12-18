package cozy_farm_runtime

import "core:fmt"
import "core:os"
import rl "vendor:raylib"

// Atlases are private, optional local files. Never embed them or include them in releases.
Character_Atlas :: struct {texture:rl.Texture2D}

character_atlas_read :: proc(path:string)->([]byte,bool) {
    data,err:=os.read_entire_file(path,context.allocator)
    if err==nil {return data,true}
    if err!=.Not_Exist {return nil,false}
    // On Windows the executable can be under a Unicode OneDrive path.
    // Odin's OS layer opens the full UTF-8 path; raylib only decodes the bytes.
    exe,path_err:=os.get_executable_path(context.allocator)
    if path_err!=nil {return nil,false}
    defer delete(exe)
    base,_:=os.split_path(exe)
    if base=="" {return nil,false}
    file:=fmt.aprintf("%s/%s",base,path)
    defer delete(file)
    data,err=os.read_entire_file(file,context.allocator)
    return data,err==nil
}

character_atlas_open :: proc(atlas:^Character_Atlas,path:cstring,w,h:i32,clear:=rl.Color{})->bool {
    if atlas==nil || !rl.IsWindowReady() || path==nil || w<=0 || h<=0 {return false}
    character_atlas_close(atlas)
    bytes,ok:=character_atlas_read(string(path))
    if !ok {return false}
    defer delete(bytes)
    if len(bytes)==0 || len(bytes)>0x7fff_ffff {return false}
    data:=rl.LoadImageFromMemory(".png",rawptr(raw_data(bytes)),i32(len(bytes)))
    if data.data==nil {return false}
    defer rl.UnloadImage(data)
    if data.width!=w || data.height!=h {return false}
    if clear.a!=0 {rl.ImageColorReplace(&data,clear,{0,0,0,0})}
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
