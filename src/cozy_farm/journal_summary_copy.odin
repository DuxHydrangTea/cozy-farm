package cozy_farm_runtime

import "core:fmt"
import "core:strings"

// These captions describe a single requested date in the retained session log.
// An empty view is not evidence that the player did nothing on that date.
journal_summary_caption :: proc(view:^Journal_Day_Summary,vi:bool)->(first,second:string) {
    limited:=view!=nil && view.limited
    if vi {
        second="Chỉ phiên này, không phải toàn bộ lịch sử nông trại."
        if limited do second="Chỉ phiên này; có thể thiếu các mục đã ghi trước đó."
        if view==nil || view.day<1 || view.events<0 do return "Chưa có tóm tắt theo ngày.",second
        if view.events==0 do return fmt.tprintf("Ngày %d: không có mục ghi nhận trong sổ.",view.day),second
        return fmt.tprintf("Ngày %d: có %d mục ghi nhận.",view.day,view.events),second
    }

    second="This session only, not the full farm history."
    if limited do second="This session only; may omit earlier entries."
    if view==nil || view.day<1 || view.events<0 do return "No day summary available.",second
    if view.events==0 do return fmt.tprintf("Day %d: no entries recorded here.",view.day),second
    noun:="entries" if view.events!=1 else "entry"
    return fmt.tprintf("Day %d: %d %s recorded.",view.day,view.events,noun),second
}

test_journal_summary_copy :: proc() {
    day:=Journal_Day_Summary{day=14,events=3,coin_in=21}
    en,scope:=journal_summary_caption(&day,false)
    vi,local_scope:=journal_summary_caption(&day,true)
    test_require(en=="Day 14: 3 entries recorded." && vi=="Ngày 14: có 3 mục ghi nhận." &&
        strings.contains(scope,"not the full farm history") &&
        strings.contains(local_scope,"không phải toàn bộ lịch sử"),
        "Daybook summary captions describe the requested day rather than full-session totals")

    day.events=0;day.limited=true
    empty,limited:=journal_summary_caption(&day,false)
    local_empty,local_limited:=journal_summary_caption(&day,true)
    missing,_:=journal_summary_caption(nil,false)
    test_require(strings.contains(empty,"no entries recorded here") &&
        strings.contains(local_empty,"không có mục ghi nhận trong sổ") &&
        strings.contains(limited,"may omit earlier entries") &&
        strings.contains(local_limited,"có thể thiếu các mục đã ghi trước đó") &&
        missing=="No day summary available.",
        "empty and wrapped Daybook captions avoid claiming there was no activity")

    lines:=[8]string{en,scope,vi,local_scope,empty,limited,local_empty,local_limited}
    fits:=true
    for line in lines {
        fits=fits && vi_supported(line) && vi_width(line,16)<=760
    }
    test_require(fits,"Daybook summary captions fit the 760 px line at 16 in both languages")
}
