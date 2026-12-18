package cozy_farm_runtime

import "core:fmt"
import "core:testing"
import rl "vendor:raylib"

PROFILE_PICKER_ROWS :: 6
Profile_Input_Feedback :: enum {None,Invalid,Full}

profile_picker_row_limit :: proc(s:^Profile_Picker)->int {
    return clamp(s.catalog.count,0,PROFILE_CATALOG_LIMIT)
}

profile_picker_span :: proc(s:^Profile_Picker)->(start,shown,total:int) {
    limit:=profile_picker_row_limit(s)
    total=limit+1 // Include Main even when named farms are unavailable.
    start=clamp(s.row,0,limit)/PROFILE_PICKER_ROWS*PROFILE_PICKER_ROWS
    shown=min(PROFILE_PICKER_ROWS,total-start)
    return
}

profile_picker_list_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+25,r.y+110,370,240}
}

profile_picker_page_button :: proc(r:rl.Rectangle,next:bool)->rl.Rectangle {
    return {r.x+(328 if next else 25),r.y+326,67,24}
}

profile_picker_can_page :: proc(s:^Profile_Picker,next:bool)->bool {
    start,shown,total:=profile_picker_span(s)
    return start+shown<total if next else start>0
}

profile_picker_page :: proc(s:^Profile_Picker,next:bool) {
    if !profile_picker_can_page(s,next) {return}
    start,_,_:=profile_picker_span(s)
    s.row=start+(PROFILE_PICKER_ROWS if next else -PROFILE_PICKER_ROWS)
    s.typed=false
    s.input_feedback=.None
}

profile_picker_move :: proc(s:^Profile_Picker,delta:int) {
    limit:=profile_picker_row_limit(s)
    s.row=clamp(clamp(s.row,0,limit)+clamp(delta,-PROFILE_CATALOG_LIMIT,PROFILE_CATALOG_LIMIT),0,limit)
}

profile_picker_pointer :: proc(s:^Profile_Picker,r:rl.Rectangle,point:rl.Vector2,clicked:bool,wheel:f32)->bool {
    if clicked {
        if rl.CheckCollisionPointRec(point,profile_picker_page_button(r,false)) {
            profile_picker_page(s,false)
            return false
        }
        if rl.CheckCollisionPointRec(point,profile_picker_page_button(r,true)) {
            profile_picker_page(s,true)
            return false
        }
        if rl.CheckCollisionPointRec(point,profile_picker_field(r)) {
            s.typed=true
            return false
        }
        start,shown,_:=profile_picker_span(s)
        for i in 0..<shown {
            if rl.CheckCollisionPointRec(point,profile_picker_row(r,i)) {
                s.row=start+i
                s.typed=false
                s.input_feedback=.None
                return false
            }
        }
        if rl.CheckCollisionPointRec(point,profile_picker_play(r)) {return true}
    }
    if wheel!=0 && rl.CheckCollisionPointRec(point,profile_picker_list_rect(r)) {
        profile_picker_move(s,-1 if wheel>0 else 1)
        s.typed=false
        s.input_feedback=.None
    }
    return false
}

profile_picker_append :: proc(s:^Profile_Picker,code:i32) {
    if profile_slug_append(&s.field,code) {
        s.input_feedback=.Full if s.field.count==PROFILE_NAME_LIMIT else .None
    } else if s.field.count==PROFILE_NAME_LIMIT {
        s.input_feedback=.Full
    } else {
        s.input_feedback=.Invalid
    }
}

profile_picker_feedback :: proc(s:^Profile_Picker)->(cstring,string) {
    if s.typed {
        switch s.input_feedback {
        case .Invalid: return "Use only a-z, 0-9 or a hyphen.", "Chỉ dùng a-z, 0-9 hoặc dấu gạch nối."
        case .Full: return "Name is full. Backspace removes one character.", "Tên đã đủ 24 ký tự. Backspace để xóa."
        case .None:
        }
    }
    return nil,""
}

profile_picker_pager_draw :: proc(s:^Profile_Picker,r:rl.Rectangle) {
    start,shown,total:=profile_picker_span(s)
    for i in 0..<2 {
        next:=i==1
        b:=profile_picker_page_button(r,next)
        enabled:=profile_picker_can_page(s,next)
        rl.DrawRectangleRounded(b,0.25,7,BAG_DEEP if enabled else BAG_SOFT)
        ink:=BAG_CREAM if enabled else BAG_DEEP
        if s.vi_ui {
            label:="Sau" if next else "Trước"
            vi_draw(label,i32(b.x+(b.width-f32(vi_width(label,13)))*0.5),i32(b.y)+2,13,ink)
        } else {
            art_center("Next" if next else "Prev",b.x+b.width*0.5,b.y+5,14,ink)
        }
    }
    center:=r.x+210
    if s.vi_ui {
        label:=fmt.tprintf("Trại %d-%d / %d",start+1,start+shown,total)
        vi_draw(label,i32(center)-vi_width(label,13)/2,i32(r.y)+329,13,BAG_DEEP)
    } else {
        art_center(fmt.ctprintf("Farms %d-%d of %d",start+1,start+shown,total),center,r.y+331,14,BAG_DEEP)
    }
}

// root-odin-test: profile_picker_page_navigation_test
profile_picker_page_navigation_test :: proc(t:^testing.T) {
    counts:=[6]int{0,5,6,7,12,PROFILE_CATALOG_LIMIT}
    for count in counts {
        s:=Profile_Picker{catalog=Profile_Catalog{count=count,status=.OK}}
        for i in 0..=count {
            s.row=i
            start,shown,total:=profile_picker_span(&s)
            testing.expect(t,total==count+1 && shown>=1 && shown<=PROFILE_PICKER_ROWS &&
                i>=start && i<start+shown && start+shown<=total &&
                profile_picker_can_page(&s,false)==(start>0) &&
                profile_picker_can_page(&s,true)==(start+shown<total),
                "all visible pages include the highlighted row and accurate edges")
        }
    }
    s:=Profile_Picker{catalog=Profile_Catalog{count=12,status=.OK}}
    r:=rl.Rectangle{0,0,778,451}
    before:=s.catalog
    next:=profile_picker_page_button(r,true)
    at_next:=rl.Vector2{next.x+3,next.y+3}
    testing.expect(t,!profile_picker_pointer(&s,r,at_next,true,0) && s.row==6,
        "pointer Next changes page but does not submit")
    testing.expect(t,!profile_picker_pointer(&s,r,at_next,true,0) && s.row==12,
        "pointer Next reaches the partial final page")
    testing.expect(t,!profile_picker_pointer(&s,r,at_next,true,0) && s.row==12,
        "disabled Next cannot change or submit")
    testing.expect(t,!profile_picker_pointer(&s,r,{0,0},false,1) && s.row==12,
        "wheel outside the roster is ignored")
    testing.expect(t,!profile_picker_pointer(&s,r,{40,200},false,1) && s.row==11 &&
        !s.accepted && s.catalog==before,
        "wheel on the list navigates without opening a save")
    profile_picker_move(&s,-PROFILE_PICKER_ROWS)
    testing.expect(t,s.row==5,"page-sized keyboard step is bounded")
    profile_picker_move(&s,-PROFILE_CATALOG_LIMIT)
    testing.expect(t,s.row==0,"home-sized jump clamps to Main")
    profile_picker_move(&s,PROFILE_CATALOG_LIMIT)
    testing.expect(t,s.row==12 && !s.accepted,"end-sized jump clamps to the last named row")
    s=Profile_Picker{catalog=Profile_Catalog{status=.Protected}}
    testing.expect(t,!profile_picker_can_page(&s,false) && !profile_picker_can_page(&s,true),
        "a protected folder keeps Main reachable without a phantom page")
}

// root-odin-test: profile_picker_slug_feedback_test
profile_picker_slug_feedback_test :: proc(t:^testing.T) {
    s:=Profile_Picker{typed=true}
    profile_picker_append(&s,'!')
    en,vi:=profile_picker_feedback(&s)
    testing.expect(t,s.input_feedback==.Invalid && profile_slug_value(&s.field)=="" &&
        en!=nil && vi_supported(vi) && vi_width(vi,15)<=728,
        "rejected input leaves the slug unchanged and emits brief bilingual feedback")
    for _ in 0..<PROFILE_NAME_LIMIT {profile_picker_append(&s,'A')}
    valid:=s.field
    profile_picker_append(&s,'x')
    en,vi=profile_picker_feedback(&s)
    testing.expect(t,s.input_feedback==.Full && s.field==valid &&
        profile_slug_value(&s.field)=="aaaaaaaaaaaaaaaaaaaaaaaa" &&
        en!=nil && vi_supported(vi) && vi_width(vi,15)<=728 && !s.accepted,
        "full input preserves normalized text and never opens a profile")
}
