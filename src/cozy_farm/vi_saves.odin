package cozy_farm_runtime

import "core:fmt"
import "core:strings"

// Guide copy only. The named label uses frame-temporary memory; no filesystem
// action, save-state inspection or preference change is made here.
vi_save_lines :: proc(g: ^Game) -> [5]string {
    if g.demo_mode {
        return {
            "Chế độ chơi thử: không đọc hoặc ghi tiến trình.",
            "F5 và F6 không lưu hay xuất bản sao trong chế độ thử.",
            "F8 và F9 không mở bản dự phòng hay bản lưu.",
            "F12 chỉ hiện thông tin, không đọc tệp lưu.",
            "F4 đổi tùy chọn cho lượt này, không ghi tệp.",
        }
    }
    profile := "Đang chơi hồ sơ chính."
    if g.save_profile != "" && g.save_profile != "main" {
        profile = fmt.tprintf("Hồ sơ đang chơi: %s.", g.save_profile)
    }
    saving := "F5 lưu tiến trình. F6 xuất một bản sao riêng."
    if g.save_locked {
        saving = "F5 đang bị khóa. F6 có thể xuất một bản sao riêng."
    }
    return {
        profile,
        saving,
        "F8 kiểm tra bản dự phòng. Cần xác nhận để khôi phục.",
        "F9 tải lại bản lưu. F12 xem tình trạng tệp lưu.",
        "F4 mở tùy chọn. Lưu tùy chọn không lưu tiến trình.",
    }
}

test_vi_save_lines :: proc() {
    g := new_game()
    main := vi_save_lines(&g)
    test_require(main[0] == "Đang chơi hồ sơ chính.", "Vietnamese save help identifies default profile")
    test_require(strings.contains(main[1], "F5 lưu") && strings.contains(main[1], "F6 xuất"), "Vietnamese help separates save and snapshot")
    test_require(strings.contains(main[2], "Cần xác nhận") && strings.contains(main[3], "F9 tải") && strings.contains(main[3], "F12 xem"), "Vietnamese help distinguishes recovery confirmation, reload and read-only health")
    test_require(strings.contains(main[4], "F4 mở tùy chọn") && strings.contains(main[4], "không lưu tiến trình"), "options copy does not imply a progress save")

    g.save_profile = "vuon-nho"
    g.save_locked = true
    named := vi_save_lines(&g)
    test_require(named[0] == "Hồ sơ đang chơi: vuon-nho.", "Vietnamese guide identifies named profile without showing a path")
    test_require(strings.contains(named[1], "F5 đang bị khóa"), "locked profile does not promise a save")
    g.demo_mode = true
    trial := vi_save_lines(&g)
    test_require(trial[0] == "Chế độ chơi thử: không đọc hoặc ghi tiến trình." && strings.contains(trial[3], "không đọc tệp lưu"), "demo copy does not imply progress reads or writes")

    samples := [3][5]string{main, named, trial}
    for sample in samples {
        for line in sample {
            count := 0
            for _ in line { count += 1 }
            test_require(count <= 65, "Vietnamese save hint fits the guide line budget")
        }
    }
    fmt.println("QA_TEST_PASS")
}
