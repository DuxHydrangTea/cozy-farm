package cozy_farm_runtime

import "core:fmt"
import win "core:sys/windows"
import rl "vendor:raylib"

Frame_Viewport_Stamp :: struct {view:Capture_Viewport,known:bool}

frame_viewport_drawable :: proc(v:Capture_Viewport,minimized:bool)->bool {
    return photo_drawable(v.w,v.h,v.rw,v.rh,minimized) &&
        max(v.w,v.h,v.rw,v.rh)<=1_000_000
}

frame_pointer_layout_changed :: proc(last:^Frame_Viewport_Stamp,current:Capture_Viewport)->bool {
    return !last.known || last.view!=current
}

frame_invalidate_drawable :: proc(s:^Session,last:^Frame_Viewport_Stamp) {
    last^={}
    s.capture.seen=false
    s.photo_requested=false
    s.studio.shot=false
    s.presented_hud={}
    s.presented_npcs={}
    s.window_pause.resume_view={}
    s.order_armed=false
    s.pantry_withdraw_review={}
    backup_disarm(s)
    commit_cancel_intent(s)
}

frame_present :: proc(s:^Session,last:^Frame_Viewport_Stamp,v:Capture_Viewport,dt:f32) {
    if s.studio.active {
        studio_bound(&s.studio.camera,f32(v.w),f32(v.h))
    } else {
        s.camera=fit_camera_in_view(s.camera.target,s.game.player,dt,f32(v.w),f32(v.h),s.overview,s.reduced_motion)
    }
    last^={v,true}
    draw_frame(s)
}

launch_wait_drawable :: proc()->bool {
    // Some Windows shells surface framebuffer metrics a poll after a
    // window handle. Never open profile/settings data before this gate.
    for _ in 0..<12 {
        if !rl.IsWindowReady() || rl.WindowShouldClose() {return false}
        if frame_viewport_drawable(capture_current_viewport(),rl.IsWindowMinimized()) {return true}
        rl.PollInputEvents()
        rl.WaitTime(0.0125)
    }
    return false
}

launch_graphics_unavailable :: proc(language:Launch_Language) {
    fmt.println("Không mở được cửa sổ. Không đọc hay ghi bản lưu." if language==.Vietnamese else
        "Could not open a playable window. No farm data was read or written.")
}

borderless_layout_allowed :: proc(already:bool,w,h:i32)->bool {
    // Never trap a player in borderless when a monitor changes.
    return already || (w>=960 && h>=600)
}

borderless_refused_copy :: proc(vi:bool)->string {
    return "Cần vùng hiển thị 960x600 để mở cửa sổ không viền." if vi else
        "Borderless needs a display area of at least 960x600."
}

borderless_display_units :: proc()->(w,h:i32) {
    when ODIN_OS==.Windows {
        hwnd:=cast(win.HWND)rl.GetWindowHandle()
        mod:=win.GetModuleHandleA("user32.dll")
        if hwnd!=nil && mod!=nil {
            Monitor_Query :: proc "system"(win.HWND,win.Monitor_From_Flags)->win.HMONITOR
            Work_Query :: proc "system"(win.HMONITOR,^win.MONITORINFO)->win.BOOL
            Rect_Query :: proc "system"(win.HWND,^win.RECT)->win.BOOL
            locate:=transmute(Monitor_Query)win.GetProcAddress(mod,"MonitorFromWindow")
            measure:=transmute(Work_Query)win.GetProcAddress(mod,"GetMonitorInfoW")
            client_size:=transmute(Rect_Query)win.GetProcAddress(mod,"GetClientRect")
            if locate!=nil && measure!=nil && client_size!=nil {
                monitor:=locate(hwnd,.MONITOR_DEFAULTTONEAREST)
                info:=win.MONITORINFO{cbSize=size_of(win.MONITORINFO)}
                client:win.RECT
                if monitor!=nil && measure(monitor,&info) && client_size(hwnd,&client) {
                    full:=info.rcMonitor
                    // Unlike the decorated startup fit, borderless uses the
                    // full monitor rect and no frame padding.
                    px,py:=full.right-full.left,full.bottom-full.top
                    w=launch_client_work_units(px,0,client.right-client.left,rl.GetScreenWidth())
                    h=launch_client_work_units(py,0,client.bottom-client.top,rl.GetScreenHeight())
                    if w>0 && h>0 {return}
                }
            }
        }
    }
    m:=rl.GetCurrentMonitor()
    if m>=0 && m<rl.GetMonitorCount() {return rl.GetMonitorWidth(m),rl.GetMonitorHeight(m)}
    return 0,0
}
