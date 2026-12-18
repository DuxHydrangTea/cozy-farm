package cozy_farm

import "core:fmt"
import "core:testing"
import win "core:sys/windows"
import rl "vendor:raylib"

Launch_Window_Size :: struct {w,h:i32,below_minimum:bool}

launch_window_fit :: proc(requested_w,requested_h,usable_w,usable_h:i32)->Launch_Window_Size {
    result:=Launch_Window_Size{w=clamp(requested_w,960,3840),h=clamp(requested_h,600,2160)}
    if usable_w<=0 || usable_h<=0 {return result}
    result.below_minimum=usable_w<960 || usable_h<600
    result.w=min(result.w,max(usable_w,960))
    result.h=min(result.h,max(usable_h,600))
    return result
}

launch_client_work_units :: proc(work_px,outer_px,client_px,logical:i32)->i32 {
    if work_px<=0 || client_px<=0 || logical<=0 {return 0}
    // Use one coordinate system for work area and decorations, then convert
    // back to raylib client units. Keep rounding on the fitting side.
    room:=max(0,work_px-max(outer_px-client_px,0))
    return i32(clamp(i64(room)*i64(logical)/i64(client_px),0,i64(2_147_483_647)))
}

launch_window_origin :: proc(old,start,end,size:i32)->i32 {
    return clamp(old,start,max(start,end-max(size,0)))
}

launch_window_measure :: proc(o:Options) {
    when ODIN_OS==.Windows {
        if !rl.IsWindowReady() {return}
        hwnd:=cast(win.HWND)rl.GetWindowHandle()
        if hwnd==nil {return}
        // Static user32 imports also pull its CloseWindow symbol, which
        // collides with raylib CloseWindow. Use only fixed system exports from
        // the already loaded module; do not load a local DLL or change DPI.
        mod:=win.GetModuleHandleA("user32.dll")
        if mod==nil {return}
        Monitor_Query :: proc "system"(win.HWND,win.Monitor_From_Flags)->win.HMONITOR
        Work_Query :: proc "system"(win.HMONITOR,^win.MONITORINFO)->win.BOOL
        Rect_Query :: proc "system"(win.HWND,^win.RECT)->win.BOOL
        Place_Window :: proc "system"(win.HWND,win.HWND,win.INT,win.INT,win.INT,win.INT,win.UINT)->win.BOOL
        monitor_from:=transmute(Monitor_Query)win.GetProcAddress(mod,"MonitorFromWindow")
        get_work:=transmute(Work_Query)win.GetProcAddress(mod,"GetMonitorInfoW")
        get_outer:=transmute(Rect_Query)win.GetProcAddress(mod,"GetWindowRect")
        get_client:=transmute(Rect_Query)win.GetProcAddress(mod,"GetClientRect")
        place:=transmute(Place_Window)win.GetProcAddress(mod,"SetWindowPos")
        if monitor_from==nil || get_work==nil || get_outer==nil || get_client==nil || place==nil {return}
        monitor:=monitor_from(hwnd,.MONITOR_DEFAULTTONEAREST)
        if monitor==nil {return}
        info:=win.MONITORINFO{cbSize=size_of(win.MONITORINFO)}
        outer,client:win.RECT
        if !get_work(monitor,&info) || !get_outer(hwnd,&outer) || !get_client(hwnd,&client) {return}
        work:=info.rcWork
        view_w,view_h:=rl.GetScreenWidth(),rl.GetScreenHeight()
        usable_w:=launch_client_work_units(work.right-work.left,outer.right-outer.left,client.right-client.left,view_w)
        usable_h:=launch_client_work_units(work.bottom-work.top,outer.bottom-outer.top,client.bottom-client.top,view_h)
        if usable_w<=0 || usable_h<=0 {return}
        target:=launch_window_fit(o.w,o.h,usable_w,usable_h)
        if target.w!=view_w || target.h!=view_h {rl.SetWindowSize(target.w,target.h)}
        if get_outer(hwnd,&outer) {
            x:=launch_window_origin(outer.left,work.left,work.right,outer.right-outer.left)
            y:=launch_window_origin(outer.top,work.top,work.bottom,outer.bottom-outer.top)
            if x!=outer.left || y!=outer.top {
                _=place(hwnd,nil,x,y,0,0,win.SWP_NOSIZE|win.SWP_NOZORDER|win.SWP_NOACTIVATE)
            }
        }
        if target.below_minimum {
            if o.language==.Vietnamese {
                fmt.println("Màn hình nhỏ hơn vùng chơi 960x600. Hãy dùng màn hình lớn hơn hoặc giảm mức phóng chữ của Windows.")
            } else {
                fmt.println("Display work area is below 960x600. Use a larger display or lower Windows display scaling.")
            }
        }
    }
}

@(test)
launch_window_fit_test :: proc(t:^testing.T) {
    testing.expect(t,launch_window_fit(1280,720,1001,641)==Launch_Window_Size{1001,641,false})
    testing.expect(t,launch_window_fit(1280,720,950,580)==Launch_Window_Size{960,600,true})
    testing.expect(t,launch_window_fit(1440,800,0,0)==Launch_Window_Size{1440,800,false})
    testing.expect(t,launch_window_fit(960,600,961,601)==Launch_Window_Size{960,600,false})
    testing.expect(t,launch_client_work_units(1620,1520,1500,1200)==1280)
    testing.expect(t,launch_client_work_units(1025,1540,1500,1200)==788)
    testing.expect(t,launch_window_origin(-200,-1920,0,1280)==-1280)
    testing.expect(t,launch_window_origin(-300,-100,100,500)==-100)
}
