package cozy_farm_runtime

import "core:strings"

// Reference copy only. Showing a search match returns focus to its Bag row.
bag_search_help :: proc(vi:bool)->(first,second:string) {
    if vi {
        return "Gõ tên Anh/Việt, có thể bỏ dấu. Chỉ tìm trong túi, không tìm rương.",
            "Enter/A hoặc Hiện trong túi: tới dòng, không trang bị. Esc/B: trở về."
    }
    return "Type English or Vietnamese; accents ignored. Bag only, not chest.",
        "Enter/A or click Show in Bag: focus row, no equip. Esc/B: back."
}

test_bag_search_help :: proc() {
    en_first,en_second:=bag_search_help(false)
    vi_first,vi_second:=bag_search_help(true)
    test_require(strings.contains(en_first,"English or Vietnamese; accents ignored") &&
        strings.contains(en_first,"Bag only, not chest") &&
        strings.contains(vi_first,"có thể bỏ dấu") && strings.contains(vi_first,"không tìm rương"),
        "Bag search explains bilingual accent-insensitive names and excludes chest stock")

    test_require(strings.contains(en_second,"Enter/A or click Show in Bag") &&
        strings.contains(en_second,"focus row, no equip") && strings.contains(en_second,"Esc/B: back") &&
        strings.contains(vi_second,"Hiện trong túi: tới dòng, không trang bị") && strings.contains(vi_second,"Esc/B: trở về"),
        "Bag search confirm and mouse action show the row without equipping; back returns")

    copy:=[4]string{en_first,en_second,vi_first,vi_second}
    fits:=true
    for line in copy {
        fits=fits && vi_supported(line) && vi_width(line,16)<=730
    }
    test_require(fits,"Bag search copy fits two bounded lines at the shared 16-pixel size")
}
