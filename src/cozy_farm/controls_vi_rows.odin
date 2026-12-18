package cozy_farm_runtime

import "core:testing"
import "core:fmt"
import rl "vendor:raylib"

Control_VI_Row :: struct { action, note: string }

// The bindings are still provided by controls_rows so a translation cannot
// accidentally introduce a different shortcut.
controls_vi_rows :: proc(tab:int)->[7]Control_VI_Row {
    switch tab {
    case 0: return {
        {"Di chuyển", "Trong game. E hoặc A để tương tác."},
        {"Chạy / bước chậm", "Giữ Alt để bước chậm."},
        {"Bản đồ, ghim", "Ghim ở bản đồ, không phải sổ tay."},
        {"Vạch chỉ đường", "Đi theo ghim đang chọn trên bản đồ."},
        {"Chọn mục gần", "Use/E/Enter/A: dùng mục chọn."},
        {"Sổ tay", "Hướng dẫn bắt đầu, đường đi và mẹo."},
        {"Bài tập", "Chỉ có với --practice. Không lưu."},
    }
    case 1: return {
        {"Tương tác", "Đứng trong tầm của mục tiêu."},
        {"Chăm hàng loạt", "Chăm luống gần hoặc thú cùng chuồng."},
        {"Rương nông trại", "Đứng gần rương cạnh nhà."},
        {"Ủ phân", "Đứng cạnh xưởng nông trại."},
        {"Chăm vật nuôi", "Xem tình trạng, không tự cho ăn."},
        {"Lịch gieo trồng", "Xem ngày gieo và dự kiến thu hoạch."},
        {"Kho công thức", "Xem nguyên liệu và nơi lấy."},
    }
    case 2: return {
        {"Mở quầy, nói chuyện", "Đứng gần mục tiêu trong thị trấn."},
        {"Chọn món ở quầy", "Món hợp lệ sẽ mua hoặc bán ngay."},
        {"Mua bán theo lô", "Quầy hạt, chợ, xưởng: tối đa 5."},
        {"Giá chợ, bộ lọc", "Chỉ ở chợ. Q/LB xem giá, không bán."},
        {"Giao hàng ngày", "Chỉ giao ở chợ tại thị trấn."},
        {"Bảng lễ hội", "Chỉ xem; dùng cả ngày không có lễ."},
        {"Túi, tùy chọn", "Shift+2-9 gán ô; lưu bố cục ở F4."},
    }
    case 3: return {
        {"Tùy chọn", "Lưu nếu muốn; Demo chỉ tạm thời."},
        {"Lưu tiến độ", "Lưu trại đang chơi; Demo không lưu."},
        {"Xuất bản sao", "Tạo bản riêng; tắt trong Demo."},
        {"Khôi phục", "Xác nhận nếu có; tắt trong Demo."},
        {"Tải lại tiến độ", "Có thể mất phần chưa lưu; tắt ở Demo."},
        {"Hồ sơ nông trại", "Chỉ xem, không đổi trại đang chơi."},
        {"Tình trạng bản lưu", "Chỉ xem; Demo không đọc tệp."},
    }
    }
    return {}
}

controls_vi_fit :: proc(value:string,limit,normal:i32)->i32 {
    size:=normal
    for size>11 && vi_width(value,size)>limit { size-=1 }
    return size
}

Controls_Theme :: struct { overlay,paper,card,selected,selected_text,ink,secondary:rl.Color }

controls_theme :: proc(contrast:bool)->Controls_Theme {
    if contrast {
        return {{0,0,0,211},SCENERY_HC_WHITE,{234,225,197,255},SCENERY_HC_INK,
            SCENERY_HC_WHITE,SCENERY_HC_INK,SCENERY_HC_INK}
    }
    return {{22,30,23,168},BAG_CREAM,BAG_SOFT,BAG_DEEP,BAG_CREAM,BAG_INK,BAG_DEEP}
}

// root-odin-test: controls_localized_rows_fit_test
controls_localized_rows_fit_test :: proc(t:^testing.T) {
    fits:=true
    for tab in 0..<4 {
        original:=controls_rows(tab)
        localized:=controls_vi_rows(tab)
        for row,i in localized {
            action_ok:=len(row.action)>0 && vi_supported(row.action) &&
                vi_width(row.action,controls_vi_fit(row.action,167,15))<=167
            note_ok:=len(row.note)>0 && vi_supported(row.note) &&
                vi_width(row.note,controls_vi_fit(row.note,270,14))<=270
            if !action_ok {fmt.printfln("Vietnamese action %d/%d: %s (width=%d; supported=%v)",
                tab,i,row.action,vi_width(row.action,11),vi_supported(row.action))}
            if !note_ok {fmt.printfln("Vietnamese note %d/%d: %s (width=%d; supported=%v)",
                tab,i,row.note,vi_width(row.note,11),vi_supported(row.note))}
            fits=fits && action_ok && note_ok && original[i].keys!=nil && original[i].pad!=nil
        }
    }
    testing.expect(t,fits,"all 28 Vietnamese Controls rows fit and share the original bindings")
}

// root-odin-test: controls_contrast_theme_test
controls_contrast_theme_test :: proc(t:^testing.T) {
    normal,contrast:=controls_theme(false),controls_theme(true)
    testing.expect(t,normal.paper==BAG_CREAM && normal.ink==BAG_INK &&
        contrast.paper==SCENERY_HC_WHITE && contrast.ink==SCENERY_HC_INK &&
        contrast.ink!=contrast.paper && contrast.selected!=contrast.selected_text &&
        contrast.secondary==contrast.ink && contrast.overlay.a>normal.overlay.a,
        "both palettes keep the board legible; high contrast covers text, tabs and overlay")
    ink:=read_panel_dismiss_luma(contrast.ink)
    paper:=read_panel_dismiss_luma(contrast.paper)
    card:=read_panel_dismiss_luma(contrast.card)
    selected:=read_panel_dismiss_luma(contrast.selected)
    marker:=read_panel_dismiss_luma(contrast.selected_text)
    testing.expect(t,(paper+0.05)/(ink+0.05)>=4.5 && (card+0.05)/(ink+0.05)>=4.5 &&
        (marker+0.05)/(selected+0.05)>=4.5,"high-contrast text and active marker meet 4.5:1")
}
