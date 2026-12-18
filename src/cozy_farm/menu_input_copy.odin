package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import "core:testing"
import rl "vendor:raylib"

Menu_Input_Copy :: struct {en:cstring, vi:string}

menu_input_draw :: proc(c:Menu_Input_Copy,vi:bool,x,y:f32,width,size:i32,ink:rl.Color) {
    if vi {
        vi_draw(c.vi,i32(x),i32(y),map_vi_size(c.vi,width,size),ink)
    } else {
        trade_fit_text(c.en,x,y,width,size,ink)
    }
}

trade_input_footer :: proc(panel:Panel,pad:bool)->Menu_Input_Copy {
    if pad {
        #partial switch panel {
        case .Market: return {"D-pad U/D: item | L/R: filter | A: sell 1 | RT+A: up to 5 | B: close",
            "D-pad lên/xuống: món | trái/phải: lọc | A: bán 1 | RT+A: tối đa 5 | B: đóng"}
        case .Seeds: return {"D-pad: select  |  A: buy 1  |  RT+A: up to 5  |  B: close",
            "D-pad: chọn | A: mua 1 | RT+A: tối đa 5 | B: đóng"}
        case .Processor: return {"D-pad: select  |  A: craft 1  |  RT+A: up to 5  |  B: close",
            "D-pad: chọn | A: làm 1 mẻ | RT+A: tối đa 5 | B: đóng"}
        case .Animals: return {"D-pad: select  |  A: buy 1 animal  |  B: close",
            "D-pad: chọn | A: mua 1 con | B: đóng"}
        case .Tools: return {"D-pad: select  |  A: buy available upgrade  |  B: close",
            "D-pad: chọn | A: mua nâng cấp nếu đủ | B: đóng"}
        case .Recipes: return {"D-pad: select | A: sell 1 | RT+A: up to 5 | B: close",
            "D-pad: chọn | A: bán 1 | RT+A: tối đa 5 | B: đóng"}
        case: return {}
        }
    }
    #partial switch panel {
    case .Market: return {"Arrows: select/filter | Enter/row click: sell 1 | Shift: up to 5 | Esc: close",
        "Mũi tên: chọn/lọc | Enter/nhấp dòng: bán 1 | Shift: tối đa 5 | Esc: đóng"}
    case .Seeds: return {"Arrows: select  |  Enter/Click: buy 1  |  Shift: up to 5  |  Esc: close",
        "Mũi tên: chọn | Enter/nhấp: mua 1 | Shift: tối đa 5 | Esc: đóng"}
    case .Processor: return {"Arrows: select  |  Enter/Click: craft 1  |  Shift: up to 5  |  Esc: close",
        "Mũi tên: chọn | Enter/nhấp: làm 1 mẻ | Shift: tối đa 5 | Esc: đóng"}
    case .Animals: return {"Arrows: select  |  Enter/Click: buy 1 animal  |  Esc: close",
        "Mũi tên: chọn | Enter/nhấp: mua 1 con | Esc: đóng"}
    case .Tools: return {"Arrows: select  |  Enter/Click: buy available upgrade  |  Esc: close",
        "Mũi tên: chọn | Enter/nhấp: mua nâng cấp nếu đủ | Esc: đóng"}
    case .Recipes: return {"Arrows: select | Enter/Click: sell 1 | Shift: up to 5 | Esc: close",
        "Mũi tên: chọn | Enter/nhấp: bán 1 | Shift: tối đa 5 | Esc: đóng"}
    case: return {}
    }
}

trade_outlook_chip_copy :: proc(pad:bool)->Menu_Input_Copy {
    return {"7 days / RB","7 ngày / RB"} if pad else {"7 days / Tab","7 ngày / Tab"}
}

trade_quote_chip_copy :: proc(pad:bool)->Menu_Input_Copy {
    return {"LB: Quotes","LB: Giá"} if pad else {"Q: Quotes","Q: Giá"}
}

trade_scroll_copy :: proc(offset,shown,total:int,pad:bool)->Menu_Input_Copy {
    start,finish:=offset+1,min(total,offset+shown)
    return {
        fmt.ctprintf("%d-%d of %d | %s",start,finish,total,"D-pad: rows" if pad else "Wheel: scroll"),
        fmt.tprintf("%d-%d / %d | %s",start,finish,total,"D-pad: dòng" if pad else "Lăn: cuộn"),
    }
}

// This is purely presentation. Stored Trade_Menu rows, activation quantities,
// limits, prices, and a future cache key do not depend on the hint device.
trade_device_detail :: proc(base:cstring,pad:bool)->cstring {
    if !pad || base==nil {return base}
    s:=string(base)
    at:=strings.index(s,"Shift max ")
    if at<0 {return base}
    return fmt.ctprintf("%sRT%s",s[:at],s[at+len("Shift"):])
}

bag_find_chip_copy :: proc(pad:bool)->Menu_Input_Copy {
    return {"LB+X: Find","LB+X: Tìm"} if pad else {"F: Find","F: Tìm"}
}

bag_page_copy :: proc(page,total:int,pad:bool)->Menu_Input_Copy {
    keys:="LB/RB" if pad else "PgUp/PgDn"
    return {fmt.ctprintf("%d/%d  %s",page,total,keys),fmt.tprintf("%d/%d  %s",page,total,keys)}
}

bag_equip_copy :: proc(g:^Game,item:Item,pad:bool)->Menu_Input_Copy {
    slot:=bag_slot(g,item)
    if pad {
        if slot>0 {return {fmt.ctprintf("D-pad: focus | A: equip slot %d | Y/B: close",slot+1),
            fmt.tprintf("D-pad: chọn | A: dùng ô %d | Y/B: đóng",slot+1)}}
        if bag_equip_possible(item) {return {"D-pad: focus | A: equip from Bag | Y/B: close",
            "D-pad: chọn | A: dùng từ túi | Y/B: đóng"}}
        return {"D-pad: focus | Inspect only | Y/B: close","D-pad: chọn | Chỉ xem | Y/B: đóng"}
    }
    if slot>0 {return {fmt.ctprintf("Arrows/Click: focus | Enter: equip slot %d | I/Esc: close",slot+1),
        fmt.tprintf("Mũi tên/nhấp: chọn | Enter: dùng ô %d | I/Esc: đóng",slot+1)}}
    if bag_equip_possible(item) {return {"Arrows/Click: focus | Enter: equip from Bag | I/Esc: close",
        "Mũi tên/nhấp: chọn | Enter: dùng từ túi | I/Esc: đóng"}}
    return {"Arrows/Click: focus | Inspect only | I/Esc: close","Mũi tên/nhấp: chọn | Chỉ xem | I/Esc: đóng"}
}

bag_assignment_copy :: proc(s:^Session,item:Item,pad:bool)->Menu_Input_Copy {
    if !bag_equip_possible(item) {return {"Select a seed, feed or fertilizer to assign.",
        "Chọn hạt giống, thức ăn hoặc phân bón để gán."}}
    if !pad {return {"Shift+2..9: assign | F4: save layout","Shift+2..9: gán | F4: lưu bố cục"}}
    target:=bag_bind_target(s)+1
    return {fmt.ctprintf("RT+LB/RB: target %d | RT+A: assign",target),
        fmt.tprintf("RT+LB/RB: chọn ô %d | RT+A: gán",target)}
}

bag_finder_actions :: proc(pad:bool)->(Menu_Input_Copy,Menu_Input_Copy) {
    if pad {
        return {"D-pad: browse results","D-pad: lướt kết quả"},
            {"LB: clear query","LB: xóa ô tìm"}
    }
    return {"Home/End: first/last   PgUp/PgDn: 7 rows","Home/End: đầu/cuối   PgUp/PgDn: 7 dòng"},
        {"Ctrl+Backspace: clear search","Ctrl+Backspace: xóa ô tìm"}
}

bag_finder_footer :: proc(vi,pad:bool)->(string,string) {
    if !pad {return bag_search_help(vi)}
    if vi {return "Có thể dùng bàn phím để gõ. Chỉ tìm trong túi.", "A: hiện dòng trong túi, không trang bị. B: trở về."}
    return "Optional: type with the keyboard. Bag only, not chest.",
        "A: show row in Bag, no equip. B: back."
}

focus_pad_keycap_directions :: proc(frame:Controller_Frame)->(prev,next:bool) {
    return frame.down[.LEFT_TRIGGER_1] || frame.down[.LEFT_FACE_LEFT],
        frame.down[.RIGHT_TRIGGER_1] || frame.down[.LEFT_FACE_RIGHT]
}

menu_hint_fits_vi :: proc(copy:Menu_Input_Copy,maximum,size:i32)->bool {
    return copy.en!=nil && len(copy.vi)>0 && vi_supported(copy.vi) &&
        vi_width(copy.vi,map_vi_size(copy.vi,maximum,size))<=maximum
}

// root-odin-test: trade_menu_device_copy_test
trade_menu_device_copy_test :: proc(t:^testing.T) {
    panels:=[6]Panel{.Market,.Seeds,.Processor,.Animals,.Tools,.Recipes}
    for p in panels {
        kb,pad:=trade_input_footer(p,false),trade_input_footer(p,true)
        testing.expect(t,menu_hint_fits_vi(kb,722,16) && menu_hint_fits_vi(pad,722,16) &&
            !strings.contains(string(pad.en),"Enter") && strings.contains(string(pad.en),"B: close"),
            "every trade footer fits both locales and controller never advertises keyboard confirm")
    }
    testing.expect(t,strings.contains(string(trade_input_footer(.Market,true).en),"RT+A: up to 5") &&
        strings.contains(string(trade_input_footer(.Market,true).en),"L/R: filter") &&
        strings.contains(string(trade_input_footer(.Market,false).en),"Esc: close") &&
        strings.contains(string(trade_outlook_chip_copy(true).en),"RB") &&
        strings.contains(string(trade_quote_chip_copy(true).en),"LB"),
        "Market batch, filter, quoted prices and Outlook all name their real buttons")
    testing.expect(t,menu_hint_fits_vi(trade_outlook_chip_copy(true),114,15) &&
        menu_hint_fits_vi(trade_quote_chip_copy(true),76,15) &&
        strings.contains(string(trade_scroll_copy(1,6,7,true).en),"2-7 of 7 | D-pad"),
        "mode-aware quote/forecast chips fit and position count does not change")
    raw:cstring="Need 3 | Shift max 3 (coins)"
    testing.expect(t,trade_device_detail(raw,false)==raw &&
        string(trade_device_detail(raw,true))=="Need 3 | RT max 3 (coins)" &&
        string(trade_device_detail("Opens in 3 days",true))=="Opens in 3 days",
        "presentation swaps only modifier tokens, preserving costs and limits")
}

// root-odin-test: bag_menu_device_copy_test
bag_menu_device_copy_test :: proc(t:^testing.T) {
    g:=new_game()
    s:=Session{game=g,bag_bind_slot=6}
    old:=s.game
    testing.expect(t,strings.contains(string(bag_equip_copy(&s.game,.Wheat_Seed,true).en),"A: equip slot 2") &&
        strings.contains(string(bag_equip_copy(&s.game,.Egg,true).en),"Inspect only") &&
        strings.contains(string(bag_equip_copy(&s.game,.Moon_Plum_Seed,true).en),"A: equip from Bag") &&
        strings.contains(string(bag_assignment_copy(&s,.Wheat_Seed,true).en),"target 7") &&
        !strings.contains(string(bag_assignment_copy(&s,.Egg,true).en),"RT+A") &&
        s.game==old && s.bag_bind_slot==6,
        "equip and binding copy use the real current target, not Hands or a guessed slot")
    modes:=[2]bool{false,true}
    for pad in modes {
        testing.expect(t,menu_hint_fits_vi(bag_equip_copy(&g,.Wheat_Seed,pad),574,16) &&
            menu_hint_fits_vi(bag_assignment_copy(&s,.Wheat_Seed,pad),450,14) &&
            menu_hint_fits_vi(bag_find_chip_copy(pad),150,15) &&
            menu_hint_fits_vi(bag_page_copy(2,2,pad),250,15),
            "Bag options fit both input modes and preserve the real extra slot")
    }
    _,clear:=bag_finder_actions(true)
    one,two:=bag_finder_footer(true,true)
    testing.expect(t,string(clear.en)=="LB: clear query" && vi_supported(one) &&
        vi_supported(two) && vi_width(two,14)<=730 && strings.contains(two,"không trang bị"),
        "controller Finder only highlights, and optional keyboard text is honest")
}

// root-odin-test: focus_direction_keycap_test
focus_direction_keycap_test :: proc(t:^testing.T) {
    pad:=Controller_Frame{connected=true}
    pad.down[.LEFT_FACE_LEFT]=true
    l,r:=focus_pad_keycap_directions(pad)
    testing.expect(t,l && !r,"D-pad Left illuminates the same previous affordance as LB")
    pad.down[.LEFT_FACE_LEFT]=false
    pad.down[.RIGHT_TRIGGER_1]=true
    l,r=focus_pad_keycap_directions(pad)
    testing.expect(t,!l && r,"RB still illuminates the right affordance")
}
