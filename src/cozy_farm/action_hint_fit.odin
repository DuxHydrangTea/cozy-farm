package cozy_farm_runtime

import "core:strings"
import "core:testing"
import "core:unicode/utf8"
import rl "vendor:raylib"

Action_Hint_Measure :: proc(value:cstring)->f32
action_hint_raylib_width :: proc(value:cstring)->f32 {return f32(rl.MeasureText(value,17))}

action_hint_boundary :: proc(text:string,budget:int)->int {
    n:=clamp(budget,0,len(text))
    if n<len(text) {for n>0 && text[n]&0xc0==0x80 {n-=1}}
    return n
}

action_hint_fit_utf8 :: proc(dst:[]u8,hint:cstring,use_click:bool,available:f32,use_pad:bool,
    measure:Action_Hint_Measure=action_hint_raylib_width)->cstring {
    if len(dst)==0 {return ""}
    dst[0]=0
    shown:=cstring(&dst[0])
    if hint==nil || !(available>0) {return shown}
    body:=string(hint)
    prefix:=""
    if len(body)>2 && body[0]=='E' && body[1]==' ' {
        if use_click {prefix="Click ";body=body[1:]}
        else if use_pad {prefix="A / E ";body=body[2:]}
    }
    max_bytes:=len(dst)-1
    lead:=action_hint_boundary(prefix,max_bytes)
    _=copy(dst[:lead],transmute([]u8)prefix[:lead])
    body_bytes:=0
    if lead==len(prefix) {
        body_bytes=action_hint_boundary(body,max_bytes-lead)
        _=copy(dst[lead:lead+body_bytes],transmute([]u8)body[:body_bytes])
    }
    n:=lead+body_bytes
    dst[n]=0
    if lead==len(prefix) && body_bytes==len(body) && measure(shown)<=available {return shown}
    if max_bytes<3 || measure("...")>available {dst[0]=0;return shown}
    // Each iteration writes only after the retained prefix, leaving every
    // earlier UTF-8 rune intact for the next measurement.
    end:=action_hint_boundary(string(dst[:n]),min(n,max_bytes-3))
    for {
        dst[end],dst[end+1],dst[end+2],dst[end+3]='.','.','.',0
        if measure(shown)<=available || end==0 {return shown}
        end=action_hint_boundary(string(dst[:end]),end-1)
    }
}

action_hint_fixture_width :: proc(value:cstring)->f32 {
    return f32(vi_width(string(value),16))
}

// root-odin-test: action_hint_utf8_fit_test
action_hint_utf8_fit_test :: proc(t:^testing.T) {
    line:[72]u8
    accented:=action_hint_fit_utf8(line[:],"E: Thu hoạch một mùa nông sản",false,110,false,action_hint_fixture_width)
    testing.expect(t,utf8.valid_string(string(accented)) && strings.has_suffix(string(accented),"...") &&
        action_hint_fixture_width(accented)<=110,"accented text trims on a valid character boundary")
    click:=action_hint_fit_utf8(line[:],"E Talk to a neighbor",true,102,false,action_hint_fixture_width)
    testing.expect(t,strings.has_prefix(string(click),"Click ") && strings.has_suffix(string(click),"..."),
        "a pointer action keeps its leading binding while trimming its label")
    pad:=action_hint_fit_utf8(line[:],"E Open",false,300,true,action_hint_fixture_width)
    testing.expect(t,string(pad)=="A / E Open","short untrimmed hint preserves the existing controller prefix")
    bulk:=action_hint_fit_utf8(line[:],"Shift+E Harvest repeated crops",false,144,false,action_hint_fixture_width)
    testing.expect(t,strings.has_prefix(string(bulk),"Shift+E") && strings.has_suffix(string(bulk),"..."),
        "bulk modifier remains visible in a shortened hint")
    tiny:[3]u8
    result:=action_hint_fit_utf8(tiny[:],"ậậậ",false,100,false,action_hint_fixture_width)
    testing.expect(t,utf8.valid_string(string(result)) && string(result)=="",
        "a buffer too small for an ellipsis stays empty and terminated")
    small:[7]u8
    result=action_hint_fit_utf8(small[:],"aaậậậ",false,130,false,action_hint_fixture_width)
    testing.expect(t,string(result)=="aa..." && utf8.valid_string(string(result)),
        "byte capacity cannot split a three-byte accent before the ellipsis")
}
