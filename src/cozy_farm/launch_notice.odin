package cozy_farm_runtime

import "core:fmt"
import "core:testing"
import rl "vendor:raylib"

Launch_Window_Notice :: struct {w,h:i32,active,dismissed:bool}
Launch_Notice_Layout :: struct {
    box,button:rl.Rectangle,
    copy:Vi_Guide_Rows,
}

launch_window_notice :: proc(target:Launch_Window_Size,w,h:i32,dismissed:bool)->Launch_Window_Notice {
    return {w=w,h=h,active=target.below_minimum && !dismissed,dismissed=dismissed}
}
launch_window_notice_copy :: proc(vi:bool)->(string,string) {
    if vi {return "Vùng hiển thị nhỏ hơn 960x600","Dùng màn hình lớn hơn hoặc giảm tỷ lệ hiển thị Windows."}
    return "Display smaller than 960x600","Use a larger display or lower Windows display scaling."
}
launch_window_notice_log :: proc(n:Launch_Window_Notice,vi:bool) {
    if n.active {
        headline,detail:=launch_window_notice_copy(vi)
        fmt.printfln("%s. %s",headline,detail)
    }
}
launch_window_notice_layout :: proc(n:Launch_Window_Notice,w,h:i32,vi:bool)->Launch_Notice_Layout {
    room_w,room_h:=min(n.w,w),min(n.h,h)
    if !n.active || room_w<132 || room_h<54 {return {}}
    width:=min(470,room_w-16)
    headline,detail:=launch_window_notice_copy(vi)
    lines:=vi_guide_flatten({headline,detail,"","","",""},width-24,15)
    if int(room_h)<54+22*lines.count {
        lines=vi_guide_flatten({"960x600","","","","",""},width-24,15)
    }
    height:=42+22*lines.count
    height=min(height,int(room_h)-8)
    box:=rl.Rectangle{8,8,f32(width),f32(height)}
    return {box,{box.x+12,box.y+box.height-32,min(box.width-24,160),24},lines}
}
launch_window_notice_dismiss :: proc(n:^Launch_Window_Notice,key,click:bool,point:rl.Vector2,button:rl.Rectangle)->bool {
    if !n.active {return false}
    if key || (click && button.width>0 && rl.CheckCollisionPointRec(point,button)) {
        n.active=false
        n.dismissed=true
    }
    return true
}
launch_window_notice_input :: proc(n:^Launch_Window_Notice,vi:bool)->bool {
    if !n.active {return false}
    layout:=launch_window_notice_layout(n^,rl.GetScreenWidth(),rl.GetScreenHeight(),vi)
    // If not even a small readable panel can fit, don't create an invisible modal.
    if layout.box.width<=0 {n.active=false;return false}
    return launch_window_notice_dismiss(n,ui_accept() || ui_back(),frame_mouse_pressed(.LEFT),rl.GetMousePosition(),layout.button)
}
launch_window_notice_draw :: proc(n:Launch_Window_Notice,vi:bool) {
    layout:=launch_window_notice_layout(n,rl.GetScreenWidth(),rl.GetScreenHeight(),vi)
    b,button:=layout.box,layout.button
    if b.width<=0 {return}
    art_round(b.x,b.y,b.width,b.height,0.12,SCENERY_HC_INK)
    for i in 0..<layout.copy.count {
        if b.y+8+22*f32(i)+20>button.y {break}
        vi_draw(layout.copy.lines[i],i32(b.x)+12,i32(b.y)+8+22*i32(i),15,SCENERY_HC_WHITE)
    }
    art_round(button.x,button.y,button.width,button.height,0.2,SCENERY_HC_WHITE)
    locale_ui_text(vi,"Dismiss","Bỏ qua",i32(button.x)+8,i32(button.y)+3,15,SCENERY_HC_INK)
}

// root-odin-test: launch_notice_compact_test
launch_notice_compact_test :: proc(t:^testing.T) {
    rooms:=[3][2]i32{{950,580},{500,280},{154,91}}
    locales:=[2]bool{false,true}
    for room in rooms {
        for vi in locales {
            n:=launch_window_notice(launch_window_fit(1280,720,room[0],room[1]),room[0],room[1],false)
            l:=launch_window_notice_layout(n,960,600,vi)
            testing.expect(t,n.active && l.box.x+l.box.width<=f32(room[0]) && l.box.y+l.box.height<=f32(room[1]))
            testing.expect(t,l.copy.count>0 && !l.copy.truncated && l.button.y+24<=l.box.y+l.box.height)
            for i in 0..<l.copy.count {
                testing.expect(t,vi_supported(l.copy.lines[i]) && vi_width(l.copy.lines[i],15)<=i32(l.box.width)-24)
            }
            testing.expect(t,launch_window_notice_dismiss(&n,false,true,{l.button.x+1,l.button.y+1},l.button) && !n.active && n.dismissed)
            testing.expect(t,!launch_window_notice(launch_window_fit(1280,720,room[0],room[1]),room[0],room[1],n.dismissed).active)
        }
    }
    testing.expect(t,!launch_window_notice(launch_window_fit(1280,720,960,600),960,600,false).active)
}
