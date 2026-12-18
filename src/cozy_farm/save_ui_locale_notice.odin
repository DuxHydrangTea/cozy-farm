package cozy_farm_runtime

import "core:strings"
import "core:testing"

Save_UI_Notice :: enum {
    Load_Demo,
    Load_Path_Unsafe,
    Load_Succeeded,
    Load_Backup_Found,
    Load_Backup_Protected,
    Load_Initial,
    Load_Unreadable,
    Save_Demo,
    Save_Locked,
    Save_Succeeded,
    Save_Conflict,
    Save_Protected,
    Save_Busy,
    Save_Failed,
    Snapshot_Demo,
    Snapshot_Succeeded,
    Snapshot_Failed,
    Backup_Demo,
    Backup_Path_Protected,
    Backup_Changed,
    Backup_Restored,
    Backup_Primary_Protected,
    Backup_Newer,
    Backup_Invalid,
    Backup_Missing,
    Backup_IO,
    Backup_Healthy_Primary,
    Backup_Newer_Primary,
    Backup_Unsafe,
    Backup_Confirm,
    Backup_None_Readable,
    Backup_Busy,
    Persistence_Conflict,
    Snapshot_Protected,
    Snapshot_Invalid,
    Reload_Succeeded,
    Reload_Missing,
    Reload_Missing_Backup,
    Reload_Missing_Protected,
    Reload_Missing_Invalid_Backup,
    Reload_Unsupported,
    Reload_Invalid,
    Reload_IO,
}

save_ui_notice :: proc(kind:Save_UI_Notice,vi:bool)->string {
    switch kind {
    case .Load_Demo: return "Không nạp bản lưu trong chế độ chơi thử." if vi else "Load is disabled in demo mode."
    case .Load_Path_Unsafe: return "Không thể đọc đường dẫn bản lưu an toàn. Các tệp gốc được giữ nguyên." if vi else "Save path is not safe to read. Original files are protected."
    case .Load_Succeeded: return "Đã nạp bản lưu. Chào mừng trở lại Cozy Hollow." if vi else "Welcome back to Cozy Hollow."
    case .Load_Backup_Found: return "Có bản dự phòng. Nhấn F8 để kiểm tra khả năng khôi phục." if vi else "Earlier backup found. Press F8 to review recovery."
    case .Load_Backup_Protected: return "Bản dự phòng được bảo vệ. F6 có thể xuất một bản sao riêng." if vi else "Backup protected. F6 can export a new snapshot."
    case .Load_Initial: return "Chào bạn! Nhấn 2 chọn hạt, rồi gieo vào ô đất trống." if vi else "Welcome! Select 2, then plant in a plot."
    case .Load_Unreadable: return "Không đọc được bản lưu. Tệp gốc được giữ nguyên." if vi else "Save unreadable. Original file protected."
    case .Save_Demo: return "Không lưu tiến trình trong chế độ chơi thử." if vi else "Saving is disabled in demo mode."
    case .Save_Locked: return "Bản lưu được bảo vệ. F8 kiểm tra dự phòng; F6 xuất bản sao riêng." if vi else "Save protected. Use F8 to check for a backup or F6 to export a copy."
    case .Save_Succeeded: return "Đã lưu tiến trình." if vi else "Progress saved."
    case .Save_Conflict: return "Bản lưu đã đổi. F6 xuất bản sao; F9 nạp lại tệp và bỏ thay đổi chưa lưu." if vi else "Save file changed. F6 exports this game; F9 reloads the file."
    case .Save_Protected: return "Bản lưu hoặc hồ sơ được bảo vệ. Không tệp nào bị ghi đè." if vi else "Save or profile is protected. Nothing was overwritten."
    case .Save_Busy: return "Một cửa sổ Cozy Farm khác đang ghi. Hãy chờ rồi thử F5 lại." if vi else save_busy_notice(.Manual)
    case .Save_Failed: return "Không lưu được tiến trình." if vi else "Save failed."
    case .Snapshot_Demo: return "Không xuất bản sao trong chế độ chơi thử." if vi else "Snapshot export is disabled in demo mode."
    case .Snapshot_Succeeded: return "Đã xuất bản sao riêng. Bản lưu chính không đổi." if vi else "Snapshot exported. The primary save was not changed."
    case .Snapshot_Failed: return "Không ghi được bản sao. Bản lưu chính không đổi." if vi else "Could not write the snapshot. The primary save was not changed."
    case .Snapshot_Protected: return "Nơi xuất bản sao được bảo vệ. Không ghi tệp." if vi else "The snapshot destination is protected. No file was written."
    case .Snapshot_Invalid: return "Không thể xuất tiến trình hiện tại. Không ghi tệp." if vi else "Current progress could not be exported. No file was written."
    case .Reload_Succeeded: return "Đã nạp lại tiến trình từ tệp. Không ghi bản lưu." if vi else "Progress reloaded from the file. No save was written."
    case .Reload_Missing: return "Không có tệp để nạp lại. Tiến trình đang chơi không đổi." if vi else "No save to reload. Your current play was kept."
    case .Reload_Missing_Backup: return "Không có tệp chính. Vẫn chơi tiếp; F8 kiểm tra bản dự phòng." if vi else "Primary missing. Current play was kept; F8 reviews the earlier backup."
    case .Reload_Missing_Protected: return "Không có tệp chính. Bản dự phòng được bảo vệ; vẫn chơi tiếp." if vi else "Primary missing. The backup is protected; current play was kept."
    case .Reload_Missing_Invalid_Backup: return "Thiếu tệp chính. Bản dự phòng không hợp lệ; vẫn chơi tiếp." if vi else "Primary missing. The invalid backup was not loaded; current play was kept."
    case .Reload_Unsupported: return "Phiên bản bản lưu chưa được hỗ trợ. Tiến trình đang chơi không đổi." if vi else "Save version unsupported. Current play and the file were kept."
    case .Reload_Invalid: return "Bản lưu không hợp lệ. Tiến trình đang chơi không đổi." if vi else "Save file is invalid. Current play and the file were kept."
    case .Reload_IO: return "Không đọc được bản lưu. Tiến trình đang chơi không đổi." if vi else "Could not read the save file. Current play was kept."
    case .Backup_Demo: return "Chế độ chơi thử không đọc bản dự phòng." if vi else "Backup access is disabled in demo mode."
    case .Backup_Path_Protected: return "Đường dẫn bản lưu được bảo vệ. Không dữ liệu nào đổi." if vi else "Save path is protected. No data changed."
    case .Backup_Changed: return "Bản lưu hoặc dự phòng đã đổi. Nhấn F8 để kiểm tra lại." if vi else "The save or backup changed. Press F8 to review the current files."
    case .Backup_Restored: return "Đã khôi phục tiến trình từ bản dự phòng." if vi else "Earlier progress restored from backup."
    case .Backup_Primary_Protected: return "Tệp chính được bảo vệ. Không dữ liệu nào đổi." if vi else "The primary file is protected. No data changed."
    case .Backup_Newer: return "Bản lưu phiên bản mới hơn được giữ nguyên." if vi else "A newer save version was left untouched."
    case .Backup_Invalid: return "Bản dự phòng không hợp lệ. Không dữ liệu nào đổi." if vi else "Backup invalid. No data changed."
    case .Backup_Missing: return "Không có bản dự phòng. Không dữ liệu nào đổi." if vi else "No backup found. No data changed."
    case .Backup_IO: return "Không khôi phục được bản dự phòng. Hãy kiểm tra thư mục game." if vi else "Could not restore backup. Check the game directory."
    case .Backup_Healthy_Primary: return "Bản lưu chính đọc được. Bản dự phòng không đổi." if vi else "Primary save is healthy. Backup stays unchanged."
    case .Backup_Newer_Primary: return "Bản lưu chính phiên bản mới hơn được giữ nguyên." if vi else "A newer primary save was left untouched."
    case .Backup_Unsafe: return "Không thể khôi phục bản lưu chính an toàn. Các tệp vẫn nguyên vẹn." if vi else "Primary save could not be safely recovered. Files were not changed."
    case .Backup_Confirm: return "Đã kiểm tra bản dự phòng. Nhấn F8 lần nữa để khôi phục." if vi else "Press F8 again to restore the validated backup."
    case .Backup_None_Readable: return "Không có bản dự phòng đọc được. Các tệp vẫn nguyên vẹn." if vi else "No readable backup is available. Files were not changed."
    case .Persistence_Conflict: return "Hãy bấm từng phím F5, F6, F8 hoặc F9. Chưa thay đổi tệp." if vi else "Press just one of F5, F6, F8 or F9. No files changed."
    case .Backup_Busy: return "Cửa sổ Cozy Farm khác đang ghi. Không đổi dữ liệu. Nhấn F8 để kiểm tra lại." if vi else "Another Cozy Farm is writing. No data changed. Press F8 to recheck the backup."
    }
    return ""
}

save_ui_tell :: proc(g:^Game,kind:Save_UI_Notice,snapshot_path:string="") {
    tell(g,save_ui_notice(kind,g.vi_ui))
    save_feedback_add(g,kind,snapshot_path)
}

// root-odin-test: save_ui_notice_locale_test
save_ui_notice_locale_test :: proc(t:^testing.T) {
    all:=true
    for kind in Save_UI_Notice {
        vi,en:=save_ui_notice(kind,true),save_ui_notice(kind,false)
        all=all && vi!="" && en!="" && vi!=en && vi_supported(vi) && vi_width(vi,17)<=890
    }
    testing.expect(t,all && strings.contains(save_ui_notice(.Backup_Confirm,true),"lần nữa") &&
        strings.contains(save_ui_notice(.Backup_Changed,true),"kiểm tra lại") &&
        strings.contains(save_ui_notice(.Save_Conflict,true),"bỏ thay đổi chưa lưu") &&
        strings.contains(save_ui_notice(.Snapshot_Succeeded,true),"chính không đổi"))
}
