package cozy_farm_runtime

Bag_Search_Input :: struct {
    buf: [32]u8,
    count: int,
}

bag_search_push :: proc(f: ^Bag_Search_Input, code: i32) -> bool {
    if f==nil || f.count<0 || f.count>=len(f.buf) || code<0 || code>0x10ffff do return false
    c: u8
    if code==' ' || code=='-' {
        if f.count==0 || f.buf[f.count-1]==' ' do return false
        c=' '
    } else {
        glyph := vi_decode(rune(code))
        if !glyph.supported do return false
        c=glyph.base
        if c>='A' && c<='Z' do c+='a'-'A'
        if !((c>='a' && c<='z') || (c>='0' && c<='9')) do return false
    }
    f.buf[f.count] = c
    f.count += 1
    return true
}

bag_search_pop :: proc(f: ^Bag_Search_Input) -> bool {
    if f==nil || f.count<=0 || f.count>len(f.buf) do return false
    f.count -= 1
    f.buf[f.count] = 0
    return true
}

// Borrowed and not NUL-terminated. Hide a pending space from the current match.
bag_search_value :: proc(f: ^Bag_Search_Input) -> string {
    if f==nil || f.count<=0 || f.count>len(f.buf) do return ""
    count := f.count
    if f.buf[count-1]==' ' do count-=1
    return string(f.buf[:count])
}

bag_search_normalize :: proc(source: string) -> (f: Bag_Search_Input) {
    for r in source {
        if f.count>=len(f.buf) do break
        _=bag_search_push(&f,i32(r))
    }
    if f.count>0 && f.buf[f.count-1]==' ' do _=bag_search_pop(&f)
    return
}

test_bag_search_text :: proc() {
    name := bag_search_normalize("  ĐẬU--ĐỎ  42  ")
    test_require(name.count==9 && bag_search_value(&name)=="dau do 42",
        "bag search folds Vietnamese tone, vowel shape, Đ and repeated separators")
    ascii := bag_search_normalize("WHEAT---Seed  ")
    compact := bag_search_normalize("lúa mì")
    test_require(ascii.count==10 && bag_search_value(&ascii)=="wheat seed" &&
        compact.count==6 && bag_search_value(&compact)=="lua mi",
        "bag search normalizes ASCII case, hyphens and decomposed Vietnamese marks")

    field: Bag_Search_Input
    empty := !bag_search_push(&field,'-') && !bag_search_pop(&field)
    letter := bag_search_push(&field,0x110)
    gap := bag_search_push(&field,'-') && !bag_search_push(&field,' ') &&
        field.count==2 && bag_search_value(&field)=="d"
    typed := bag_search_push(&field,0x1ecf) && field.count==3 && bag_search_value(&field)=="d o"
    back := bag_search_pop(&field) && field.count==2 && bag_search_value(&field)=="d" &&
        bag_search_pop(&field) && field.count==1 && bag_search_pop(&field) && field.count==0
    test_require(empty && letter && gap && typed && back, "bag search edits one normalized byte per accepted character")

    old := name
    rejected := [12]i32{'/','\\','.','_',':','\t','\n',0,-1,0x1f33b,0x202e,0x110000}
    safe := true
    for code in rejected {
        if bag_search_push(&name,code) || name!=old do safe=false
    }
    test_require(safe, "bag search never stores path characters, controls or unsupported Unicode")

    full := bag_search_normalize("123456789012345678901234567890123456")
    original := full
    cap := full.count==32 && bag_search_value(&full)=="12345678901234567890123456789012" &&
        !bag_search_push(&full,'3') && full==original
    restored := bag_search_pop(&full) && bag_search_push(&full,'z') && full.count==32 &&
        bag_search_value(&full)=="1234567890123456789012345678901z"
    test_require(cap && restored, "bag search enforces the 32-byte cap and edits at the boundary")

    unusable := Bag_Search_Input{count=33}
    blank := bag_search_normalize(" --  ")
    test_require(blank.count==0 && bag_search_value(&blank)=="" && bag_search_value(&unusable)=="" &&
        !bag_search_push(&unusable,'a') && !bag_search_pop(&unusable) &&
        !bag_search_push(nil,'a') && !bag_search_pop(nil) && bag_search_value(nil)=="",
        "bag search handles all-separator and invalid field state safely")
}

