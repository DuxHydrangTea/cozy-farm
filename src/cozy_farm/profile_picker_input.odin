package cozy_farm_runtime

Profile_Slug_Input :: struct {
    buf: [PROFILE_NAME_LIMIT]u8,
    count: int,
}

profile_slug_append :: proc(f: ^Profile_Slug_Input, code: i32) -> bool {
    if f==nil || f.count<0 || f.count>=len(f.buf) do return false
    c := code
    if c>='A' && c<='Z' do c+='a'-'A'
    if !((c>='a' && c<='z') || (c>='0' && c<='9') || c=='-') do return false
    f.buf[f.count] = u8(c)
    f.count += 1
    return true
}

profile_slug_backspace :: proc(f: ^Profile_Slug_Input) -> bool {
    if f==nil || f.count<=0 || f.count>len(f.buf) do return false
    f.count -= 1
    f.buf[f.count] = 0
    return true
}

// Borrowed from the field, not NUL-terminated. Copy before retaining it after an edit.
profile_slug_value :: proc(f: ^Profile_Slug_Input) -> string {
    if f==nil || f.count<=0 || f.count>len(f.buf) do return ""
    return string(f.buf[:f.count])
}

test_profile_slug_input :: proc() {
    f: Profile_Slug_Input
    test_require(profile_slug_value(&f)=="" && !valid_save_profile(profile_slug_value(&f)) &&
        !profile_slug_backspace(&f), "profile slug starts empty and cannot backspace below zero")
    entered := true
    for r in "Farm-2" {
        if !profile_slug_append(&f,i32(r)) do entered=false
    }
    test_require(entered && profile_slug_value(&f)=="farm-2" &&
        valid_save_profile(profile_slug_value(&f)), "profile slug normalizes uppercase and keeps legal dash/digits")
    old := f
    rejected := [13]i32{'/','\\','.','_',':',' ','\t','\n',0,-1,0x00ea,0x0301,0x1f33b}
    unchanged := true
    for c in rejected {
        if profile_slug_append(&f,c) || f!=old do unchanged=false
    }
    test_require(unchanged && profile_slug_value(&f)=="farm-2",
        "profile slug rejects path separators, punctuation, whitespace and Unicode atomically")

    f={}
    entered=true
    for _ in 0..<PROFILE_NAME_LIMIT {
        if !profile_slug_append(&f,'A') do entered=false
    }
    full:=f
    test_require(entered && f.count==24 && valid_save_profile(profile_slug_value(&f)) &&
        !profile_slug_append(&f,'b') && f==full &&
        !valid_save_profile("aaaaaaaaaaaaaaaaaaaaaaaaa"), "profile slug enforces the actual 24-byte validation limit")
    erased:=profile_slug_backspace(&f)
    test_require(erased && f.count==23 && f.buf[23]==0 && profile_slug_append(&f,'9') &&
        profile_slug_value(&f)=="aaaaaaaaaaaaaaaaaaaaaaa9", "profile slug backspace removes exactly one byte and frees capacity")
    test_profile_slug_ascii_parity()
}

test_profile_slug_ascii_parity :: proc() {
    matches:=true
    for code in 0..=127 {
        f: Profile_Slug_Input
        expected:=code+'a'-'A' if code>='A' && code<='Z' else code
        one:=[1]u8{u8(expected)}
        allowed:=valid_save_profile(string(one[:]))
        accepted:=profile_slug_append(&f,i32(code))
        if accepted!=allowed do matches=false
        if accepted && profile_slug_value(&f)!=string(one[:]) do matches=false
        if !accepted && profile_slug_value(&f)!="" do matches=false
    }
    bad := Profile_Slug_Input{count=25}
    test_require(matches && !profile_slug_append(&bad,'a') && !profile_slug_backspace(&bad) &&
        profile_slug_value(&bad)=="" && valid_save_profile("main"),
        "profile slug matches the canonical validator for all ASCII and handles invalid bounds")
}

