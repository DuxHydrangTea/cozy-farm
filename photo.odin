package cozy_farm
import "core:c"
import "core:fmt"
import "core:os"
import rl "vendor:raylib"
import rgl "vendor:raylib/rlgl"

frame_png :: proc() -> (rawptr,c.int) {
    frame:=rl.LoadImageFromScreen()
    defer rl.UnloadImage(frame)
    width,height:=rl.GetScreenWidth(),rl.GetScreenHeight()
    // Keep the logical scene instead of including unused Windows DPI backbuffer edges.
    if rl.GetRenderWidth()==width && rl.GetRenderHeight()==height &&
       (frame.width>width || frame.height>height) &&
       frame.width>=width && frame.height>=height {
        rl.ImageCrop(&frame,{0,f32(frame.height-height),f32(width),f32(height)})
    }
    if frame.data==nil || frame.width<=0 || frame.height<=0 {return nil,0}
    size:c.int
    data:=rl.ExportImageToMemory(frame,".png",&size)
    return data,size
}
save_player_photo :: proc(g:^Game) {
    // Flush current geometry before swap; the other back buffer can still be black.
    rgl.DrawRenderBatchActive()
    data,size:=frame_png()
    if data==nil || size<=0 {
        if data!=nil {rl.MemFree(data)}
        tell(g,"Photo capture failed.")
        return
    }
    defer rl.MemFree(data)
    _=os.make_directory("screenshots")
    payload:=cast([^]byte)data
    area:="farm" if g.area==.Farm else "town"
    pattern:=fmt.tprintf("cozy-photo-day%06d-%s-*.png",g.day,area)
    path,status:=save_stage("screenshots/cozy.png",pattern,payload[:int(size)])
    if status!=.OK {tell(g,"Could not write to the screenshots folder.");return}
    fmt.println("Cozy photo saved:",path)
    delete(path)
    tell(g,"Photo saved to the screenshots folder.")
}



