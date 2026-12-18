package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

// Strings may use the temporary allocator. This value lives on draw_frame's
// stack; only rect is copied into the presented input stamp.
HUD_Frame_Notice :: struct {
    rect:rl.Rectangle,
    bubble:Hud_Notice,
    photo:bool,
    photo_rows:Vi_Guide_Rows,
    photo_count:int,
}

hud_frame_notice_layout :: proc(g:^Game,w,h:f32)->(out:HUD_Frame_Notice) {
    if photo_receipt_current(g) {
        out.photo=true
        out.rect,out.photo_rows,out.photo_count=photo_receipt_layout(g,w,HUD_PHOTO_RECEIPT_TOP)
    } else {
        out.bubble=hud_notice_geometry(g,w,h)
        out.rect=out.bubble.rect
    }
    return
}

hud_frame_notice_paint :: proc(g:^Game,n:^HUD_Frame_Notice,sw:f32) {
    if n.photo {photo_receipt_paint(g,n.rect,n.photo_rows,n.photo_count)}
    else {hud_notice_paint(g,n.bubble,sw)}
}

hud_frame_notice_click_parity :: proc(g:^Game,w,h:f32,n:^HUD_Frame_Notice)->bool {
    previous:=hud_interaction_rects(g,w,h)
    cached:=hud_interaction_rects(g,w,h,&n.rect)
    return previous==cached && n.rect==hud_active_notice_rect(g,w,h)
}

// root-odin-test: hud_frame_notice_parity_test
hud_frame_notice_parity_test :: proc(t:^testing.T) {
    g:=new_game();g.vi_ui=true
    tell(&g,"Trời mưa.\r\nĐừng quên mang hạt.")
    ordinary:=hud_frame_notice_layout(&g,960,600)
    testing.expect(t,!ordinary.photo && ordinary.bubble==hud_notice_geometry(&g,960,600) &&
        ordinary.bubble.count==2 && hud_frame_notice_click_parity(&g,960,600,&ordinary),
        "ordinary localized rows and their visible/click bounds match the legacy layout")
    save_ui_tell(&g,.Save_Busy)
    saving:=hud_frame_notice_layout(&g,960,600)
    testing.expect(t,!saving.photo && saving.bubble==hud_notice_geometry(&g,960,600) &&
        saving.bubble.count>0 && hud_frame_notice_click_parity(&g,960,600,&saving),
        "typed save status uses the same measured rows and hover precedence")
    photo_receipt_record(&g,.Saved,"screenshots/cozy-photo-day000012-farm-studio-4850.png")
    photograph:=hud_frame_notice_layout(&g,960,600)
    photo_rect,photo_rows,photo_count:=photo_receipt_layout(&g,960,HUD_PHOTO_RECEIPT_TOP)
    p:=rl.Vector2{photograph.rect.x+2,photograph.rect.y+2}
    testing.expect(t,photograph.photo && photograph.rect==photo_rect &&
        photograph.photo_rows==photo_rows && photograph.photo_count==photo_count &&
        hud_frame_notice_click_parity(&g,960,600,&photograph) &&
        rl.CheckCollisionPointRec(p,photograph.rect) && photo_receipt_hit(&g,p,960,HUD_PHOTO_RECEIPT_TOP),
        "same-frame photo geometry and click shield match the independently measured result")
    g.notice_t=0
    after:=hud_frame_notice_layout(&g,1280,720)
    testing.expect(t,!after.photo && after.rect=={} && photograph.rect!=after.rect &&
        hud_frame_notice_click_parity(&g,1280,720,&after),
        "expiration and viewport changes rebuild current geometry without mutating the old stamped rectangle")
}
