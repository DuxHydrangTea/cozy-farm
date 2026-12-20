package cozy_farm_runtime

import "core:os"
import "core:fmt"
import "core:strings"
import "core:testing"
import rl "vendor:raylib"

HUD_PHOTO_RECEIPT_TOP :: f32(153)

Photo_Outcome :: enum {None, Saved, Capture_Failed, Folder_Protected, Write_Failed}
Photo_Receipt :: struct {
    outcome:Photo_Outcome, basename:[84]u8, count:int,
    prior:[84]u8, prior_count:int,
    context_known,studio:bool, day:int, area:Area,
}

photo_receipt_notice :: proc(outcome:Photo_Outcome,vi:bool)->string {
    switch outcome {
    case .None: return ""
    case .Saved: return "Đã lưu ảnh vào thư mục screenshots." if vi else "Photo saved to the screenshots folder."
    case .Capture_Failed: return "Không lấy được ảnh từ cửa sổ game." if vi else "Photo capture failed."
    case .Folder_Protected: return "screenshots là liên kết hoặc tệp, không phải thư mục." if vi else "Screenshots folder is linked or is not a directory."
    case .Write_Failed: return "Không ghi được ảnh vào thư mục screenshots." if vi else "Could not write to the screenshots folder."
    }
    return ""
}

photo_receipt_advice :: proc(outcome:Photo_Outcome,vi:bool)->string {
    switch outcome {
    case .Capture_Failed: return "Quay lại cửa sổ game rồi chụp lại." if vi else "Bring the game window back, then try again."
    case .Folder_Protected: return "Dùng thư mục screenshots thật trong thư mục game." if vi else "Use a game folder with a regular screenshots folder."
    case .Write_Failed: return "Kiểm tra chỗ trống và quyền ghi của thư mục game." if vi else "Check free space and permission to write in the game folder."
    case .None,.Saved: return ""
    }
    return ""
}

photo_receipt_record :: proc(g:^Game,outcome:Photo_Outcome,path: string="") {
    if g==nil {return}
    old:=&g.photo_receipt
    receipt:=Photo_Receipt{outcome=outcome}
    if outcome!=.Saved && outcome!=.None {
        if old.outcome==.Saved && old.count>0 && old.count<=len(old.basename) {
            receipt.prior,receipt.prior_count=old.basename,old.count
        } else {receipt.prior,receipt.prior_count=old.prior,old.prior_count}
    }
    if outcome==.Saved {
        name:=os.base(path)
        safe:=len(name)<=len(receipt.basename) && strings.has_prefix(name,"cozy-photo-day") && strings.has_suffix(name,".png")
        for c in name {
            if !(('a'<=c && c<='z') || ('A'<=c && c<='Z') || ('0'<=c && c<='9') ||
                c=='-' || c=='_' || c=='.') {safe=false;break}
        }
        if safe {
            receipt.count=copy(receipt.basename[:],transmute([]u8)name)
            // Trust the capture mode and area only for this game's generated prefix.
            kind:="farm" if g.area==.Farm else "town"
            prefix:=fmt.tprintf("cozy-photo-day%06d-%s-",g.day,kind)
            if playable_day(g.day) && strings.has_prefix(name,prefix) {
                tail:=name[len(prefix):len(name)-4]
                receipt.studio=strings.has_prefix(tail,"studio-")
                if receipt.studio {tail=tail[len("studio-"):]}
                receipt.context_known=len(tail)>0
                receipt.day,receipt.area=g.day,g.area
            }
        }
    }
    g.photo_receipt=receipt
    tell(g,photo_receipt_notice(outcome,g.vi_ui))
}

photo_receipt_failure :: proc(g:^Game,status:Save_Status) {
    photo_receipt_record(g,.Folder_Protected if status==.Protected else .Write_Failed)
}

photo_receipt_current :: proc(g:^Game)->bool {
    return g.photo_receipt.outcome!=.None && g.notice_t>0 &&
        g.notice==photo_receipt_notice(g.photo_receipt.outcome,g.vi_ui)
}

photo_context_heading :: proc(r:^Photo_Receipt,vi:bool)->string {
    if r.outcome!=.Saved || !r.context_known {return photo_receipt_notice(r.outcome,vi)}
    if vi {
        area:="Nông trại" if r.area==.Farm else "Thị trấn"
        mode:="Ảnh Studio" if r.studio else "Ảnh thường"
        return fmt.tprintf("%s đã lưu trong screenshots | %s, ngày %d",mode,area,r.day)
    }
    area:="Farm" if r.area==.Farm else "Town"
    mode:="Studio photo" if r.studio else "Quick photo"
    return fmt.tprintf("%s saved in screenshots | %s, Day %d",mode,area,r.day)
}

photo_receipt_rows :: proc(receipt:^Photo_Receipt,vi:bool,width:i32)->Vi_Guide_Rows {
    status:=photo_context_heading(receipt,vi)
    detail:=photo_receipt_advice(receipt.outcome,vi)
    if receipt.outcome==.Saved && receipt.count>0 && receipt.count<=len(receipt.basename) {
        detail=string(receipt.basename[:receipt.count])
    }
    previous_title,previous_name:="",""
    if receipt.outcome!=.Saved && receipt.prior_count>0 && receipt.prior_count<=len(receipt.prior) {
        previous_title="Ảnh đã lưu trước đó:" if vi else "Previously saved photo:"
        previous_name=string(receipt.prior[:receipt.prior_count])
    }
    return vi_guide_flatten({status,detail,previous_title,previous_name,"",""},width,16)
}

photo_receipt_layout :: proc(g:^Game,sw,top:f32)->(r:rl.Rectangle,rows:Vi_Guide_Rows,count:int) {
    receipt:=&g.photo_receipt
    if receipt.outcome==.None {return}
    width:=min(sw-36,710)
    if width<200 {return}
    rows=photo_receipt_rows(receipt,g.vi_ui,i32(width)-62)
    count=min(4,rows.count)
    if count>0 {r={(sw-width)*0.5,top,width,f32(count*25+12)}}
    return
}

photo_receipt_hit :: proc(g:^Game,p:rl.Vector2,sw,top:f32)->bool {
    r,_,count:=photo_receipt_layout(g,sw,top)
    return count>0 && rl.CheckCollisionPointRec(p,r)
}

photo_receipt_draw :: proc(g:^Game,sw,top:f32) {
    r,rows,count:=photo_receipt_layout(g,sw,top)
    photo_receipt_paint(g,r,rows,count)
}

photo_receipt_paint :: proc(g:^Game,r:rl.Rectangle,rows:Vi_Guide_Rows,count:int) {
    if count<=0 {return}
    receipt:=&g.photo_receipt
    x,top:=r.x,r.y
    bg,ink:=BAG_CREAM,BAG_INK
    if g.high_contrast {bg,ink=SCENERY_HC_INK,SCENERY_HC_WHITE}
    art_round(r.x,r.y,r.width,r.height,0.23,bg)
    mark_x,mark_y:=x+20,top+19
    if receipt.outcome==.Saved {
        art_line(mark_x-4,mark_y,mark_x,mark_y+4,2.2,ink)
        art_line(mark_x,mark_y+4,mark_x+7,mark_y-5,2.2,ink)
    } else {
        art_line(mark_x-4,mark_y-5,mark_x+5,mark_y+5,2.2,ink)
        art_line(mark_x+5,mark_y-5,mark_x-4,mark_y+5,2.2,ink)
    }
    for i in 0..<count {vi_draw(rows.lines[i],i32(x)+41,i32(top)+3+25*i32(i),16,ink)}
}

// root-odin-test: photo_receipt_text_test
photo_receipt_text_test :: proc(t:^testing.T) {
    g:=new_game();g.vi_ui=true
    photo_receipt_record(&g,.Saved,"C:/private/person/screenshots/cozy-photo-day000001-farm-studio-Zp826wmTjb.png")
    r:=g.photo_receipt
    testing.expect(t,r.count>0 && !strings.contains(string(r.basename[:r.count]),"private"))
    photo_receipt_record(&g,.Saved,"screenshots/cozy-photo-day1000000-town-studio-4294967295.png")
    longest:=photo_receipt_rows(&g.photo_receipt,true,648)
    testing.expect(t,longest.count==2 && longest.lines[1]=="cozy-photo-day1000000-town-studio-4294967295.png",
        "real maximum-day generated basename stays on one readable line at compact resolution")
    for outcome in Photo_Outcome {
        if outcome==.None {continue}
        locales:=[2]bool{false,true}
        for vi in locales {
            r.outcome=outcome
            rows:=photo_receipt_rows(&r,vi,598)
            testing.expect(t,!rows.truncated && rows.count>0 && rows.count<=4)
            for i in 0..<rows.count {
                testing.expect(t,vi_supported(rows.lines[i]) && vi_width(rows.lines[i],16)<=598)
            }
        }
    }
    photo_receipt_record(&g,.Folder_Protected)
    testing.expect(t,photo_receipt_current(&g) && g.photo_receipt.count==0 &&
        g.notice==photo_receipt_notice(.Folder_Protected,true))
    tell(&g,"Different notice.")
    testing.expect(t,!photo_receipt_current(&g))
}
