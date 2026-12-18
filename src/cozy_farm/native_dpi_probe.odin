package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"
import rgl "vendor:raylib/rlgl"

native_fractional_framebuffer :: proc(v:Capture_Viewport)->bool {
    if !photo_capture_bounds(v,false) {return false}
    return (v.rw!=v.w || v.rh!=v.h) && (v.rw%v.w!=0 || v.rh%v.h!=0)
}

probe_png_size :: proc(bytes:[]byte)->[2]i32 {
    signature:=[8]u8{137,80,78,71,13,10,26,10}
    if len(bytes)<24 || string(bytes[12:16])!="IHDR" {return {}}
    for value,i in signature {if bytes[i]!=value {return {}}}
    result:[2]i32
    for i in 0..<2 {
        for b in bytes[16+i*4:20+i*4] {result[i]=cast(i32)((u32(result[i])<<8)|u32(b))}
    }
    return result
}

// Optional native diagnostic only. No settings, profiles, writes or implicit
// display changes; absent fractional framebuffer is not a verified result.
probe_native_dpi :: proc(o:Options) {
    init_screen(o,true)
    if !rl.IsWindowReady() {
        fmt.println("QA_NATIVE_DPI=unavailable reason=graphics-host release_eligible=false")
        return
    }
    defer rl.CloseWindow()
    if !launch_wait_drawable() {
        fmt.println("QA_NATIVE_DPI=unavailable reason=no-drawable-surface release_eligible=false")
        return
    }
    v:=capture_current_viewport()
    fmt.printfln("QA_NATIVE_DPI_VIEWPORT logical=%dx%d render=%dx%d",v.w,v.h,v.rw,v.rh)
    if !native_fractional_framebuffer(v) {
        fmt.println("QA_NATIVE_DPI=unavailable reason=no-fractional-framebuffer release_eligible=false")
        return
    }
    rl.BeginDrawing()
    defer rl.EndDrawing()
    rl.ClearBackground(rl.DARKGREEN)
    rl.DrawRectangle(3,5,149,79,rl.SKYBLUE)
    rl.DrawCircle(v.w-31,v.h-27,17,rl.GOLD)
    rgl.DrawRenderBatchActive()
    x,y:i32
    a,alen:=frame_png(&x,&y)
    defer {if a!=nil {rl.MemFree(a)}}
    b,blen:=frame_png()
    defer {if b!=nil {rl.MemFree(b)}}
    test_require(a!=nil && b!=nil && alen>24 && blen>24,"native-dpi/two native PNG readbacks")
    first:=cast([^]byte)a
    second:=cast([^]byte)b
    exact:=[2]i32{v.rw,v.rh}
    test_require(x==v.rw && y==v.rh && probe_png_size(first[:int(alen)])==exact &&
        probe_png_size(second[:int(blen)])==exact && string(first[:int(alen)])==string(second[:int(blen)]),
        "native-dpi/encoded dimensions match physical framebuffer and repeated frame bytes")
    fmt.println("QA_NATIVE_DPI=verified release_eligible=false")
}
