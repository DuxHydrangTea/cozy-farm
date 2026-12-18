package cozy_farm_runtime

import "core:unicode/utf8"

Vi_Wrap_Lines :: struct {
    lines:      [8]string,
    count:      int,
    truncated:  bool,
}

vi_wrap_horizontal :: proc(c: u8) -> bool {
    return c==' ' || c=='\t'
}

vi_wrap_newline :: proc(c: u8) -> bool {
    return c=='\r' || c=='\n'
}

// Consume CRLF together; LF and standalone CR each form one explicit break.
vi_wrap_after_newline :: proc(source:string, at:int) -> int {
    if source[at]=='\r' && at+1<len(source) && source[at+1]=='\n' {
        return at+2
    }
    return at+1
}

vi_wrap_add :: proc(out:^Vi_Wrap_Lines, line:string) -> bool {
    if out.count>=len(out.lines) {
        out.truncated=true
        return false
    }
    out.lines[out.count]=line
    out.count+=1
    return true
}

// Borrow the original UTF-8 bytes. Horizontal whitespace is kept inside a
// line, but trimmed at its edges; only a word too long for an empty line is
// split within the word. A final newline is a separator, not an extra row.
vi_wrap :: proc(source:string, width,size:i32) -> Vi_Wrap_Lines {
    out:Vi_Wrap_Lines
    if len(source)==0 {return out}
    // vi_width uses i32 font advances. Reject nonsensical sizes before using it.
    if width<=0 || size<=0 || size>10_000_000 {
        out.truncated=true
        return out
    }

    cursor:=0
    for cursor<len(source) {
        for cursor<len(source) && vi_wrap_horizontal(source[cursor]) {cursor+=1}
        if cursor==len(source) {break}
        if vi_wrap_newline(source[cursor]) {
            if !vi_wrap_add(&out, source[cursor:cursor]) {break}
            cursor=vi_wrap_after_newline(source,cursor)
            continue
        }

        scan,last_text,last_break:=cursor,cursor,cursor
        pixels:=i64(0)
        invalid:=false
        for scan<len(source) && !vi_wrap_newline(source[scan]) {
            r,n:=utf8.decode_rune(source[scan:])
            if n<=0 || (r==utf8.RUNE_ERROR && n==1) {
                invalid=true
                break
            }
            advance:=i64(vi_width(source[scan:scan+n],size))
            if vi_wrap_horizontal(source[scan]) {
                // Don't decide on whitespace width alone: trailing spaces may
                // be followed by a forced break or the end of the text.
                last_break=last_text
            } else if pixels+advance>i64(width) {
                break
            } else {
                last_text=scan+n
            }
            pixels+=advance
            scan+=n
        }

        if invalid || last_text<=cursor {
            if last_text>cursor {
                _=vi_wrap_add(&out,source[cursor:last_text])
            }
            out.truncated=true
            break
        }

        if scan==len(source) || vi_wrap_newline(source[scan]) {
            if !vi_wrap_add(&out,source[cursor:last_text]) {break}
            if scan==len(source) {break}
            cursor=vi_wrap_after_newline(source,scan)
        } else {
            cut:=last_text
            if last_break>cursor {cut=last_break}
            if !vi_wrap_add(&out,source[cursor:cut]) {break}
            cursor=cut
        }
    }
    return out
}

test_vi_wrap :: proc() {
    size:=i32(18)
    words:=vi_wrap("Trồng lúa hái quả",vi_width("Trồng lúa",size),size)
    test_require(words.count==2 && !words.truncated &&
        words.lines[0]=="Trồng lúa" && words.lines[1]=="hái quả",
        "vi wrap prefers NFC Vietnamese word boundaries")

    token:=vi_wrap("ưởưởưở",vi_width("ưở",size),size)
    test_require(token.count==3 && !token.truncated &&
        token.lines[0]=="ưở" && token.lines[1]=="ưở" && token.lines[2]=="ưở",
        "vi wrap losslessly splits an oversized token on UTF-8 rune boundaries")

    narrow:=vi_wrap("ẫ",vi_width("ẫ",size)-1,size)
    zero:=vi_wrap("trồng",0,size)
    test_require(narrow.count==0 && narrow.truncated && zero.count==0 && zero.truncated,
        "vi wrap rejects widths that cannot fit even the first rune")

    full:=vi_wrap("ạ ạ ạ ạ ạ ạ ạ ạ",vi_width("ạ",size),size)
    overflow:=vi_wrap("ạ ạ ạ ạ ạ ạ ạ ạ ạ",vi_width("ạ",size),size)
    test_require(full.count==8 && !full.truncated && overflow.count==8 &&
        overflow.truncated && overflow.lines[7]=="ạ",
        "vi wrap distinguishes exactly eight lines from additional text")

    forced:=vi_wrap("\tMột  \r\n\r\n  Hai\t\n",90,size)
    test_require(forced.count==3 && !forced.truncated &&
        forced.lines[0]=="Một" && forced.lines[1]=="" && forced.lines[2]=="Hai",
        "vi wrap preserves explicit blank lines and trims only edge whitespace")

    empty:=vi_wrap(" \t ",90,size)
    spacing:=vi_wrap("a  b",90,size)
    test_require(empty.count==0 && !empty.truncated && spacing.count==1 &&
        spacing.lines[0]=="a  b" && !spacing.truncated,
        "vi wrap skips blank copy but preserves internal horizontal spacing")
}

