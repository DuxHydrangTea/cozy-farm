package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import "core:testing"
import rl "vendor:raylib"

LOCAL_OBJECT_ART_TOTAL :: len(SCENERY_TREES)+2
Local_Object_Art :: struct {checked:bool,loaded:int}

// Record only adapters checked at startup. There is no disk probe or reload
// from F3, and this coverage is not a claim about other object art or terrain.
local_object_art_snapshot :: proc(trees:int,chicken,bench:bool)->Local_Object_Art {
    return {checked=true,loaded=clamp(trees,0,len(SCENERY_TREES))+int(chicken)+int(bench)}
}

local_object_art_label :: proc(scratch:[]u8,state:Local_Object_Art,vi:bool)->string {
    if !state.checked {return ""}
    if state.loaded<=0 {return "Cây, gà và ghế: hình mặc định" if vi else "Trees, chicken & bench: default art"}
    total:=LOCAL_OBJECT_ART_TOTAL
    if state.loaded>=total {
        return fmt.bprintf(scratch,"Cây, gà và ghế: hình cục bộ (%d/%d)" if vi else "Trees, chicken & bench: local art (%d/%d)",total,total)
    }
    return fmt.bprintf(scratch,"Cây, gà và ghế: hình cục bộ một phần (%d/%d)" if vi else "Trees, chicken & bench: partial local art (%d/%d)",state.loaded,total)
}

local_object_art_status_draw :: proc(label:string,vi:bool,x,y:i32) {
    if vi {vi_draw(label,x,y,15,{244,235,211,255})}
    else {
        bytes:[96]u8
        copy(bytes[:len(bytes)-1],label)
        rl.DrawText(cstring(&bytes[0]),x,y,15,{244,235,211,255})
    }
}

local_object_art_status_width :: proc(label:string,vi:bool)->i32 {
    if vi {return vi_width(label,15)}
    bytes:[96]u8
    copy(bytes[:len(bytes)-1],label)
    return rl.MeasureText(cstring(&bytes[0]),15)
}

// root-odin-test: local_object_art_status_test
local_object_art_status_test :: proc(t:^testing.T) {
    scratch:[96]u8
    empty:=local_object_art_snapshot(0,false,false)
    partial:=local_object_art_snapshot(1,true,false)
    full:=local_object_art_snapshot(len(SCENERY_TREES),true,true)
    testing.expect(t,LOCAL_OBJECT_ART_TOTAL==6 && empty.checked && empty.loaded==0 && partial.loaded==2 && full.loaded==6,
        "object art status counts only four trees, chicken, bench")
    testing.expect(t,local_object_art_label(scratch[:],{},false)=="" &&
        local_object_art_label(scratch[:],empty,false)=="Trees, chicken & bench: default art",
        "skipped probes are different from an allowed geometric fallback")
    english:=local_object_art_label(scratch[:],partial,false)
    testing.expect(t,strings.has_suffix(english,"partial local art (2/6)") && len(english)<70,
        "partial English status names its exact scope and coverage")
    local:=local_object_art_label(scratch[:],partial,true)
    testing.expect(t,strings.has_suffix(local,"một phần (2/6)") && vi_supported(local) && vi_width(local,15)<450,
        "Vietnamese partial status fits as a second F3 row at minimum desktop width")
    testing.expect(t,strings.has_suffix(local_object_art_label(scratch[:],full,true),"(6/6)") &&
        local_object_art_snapshot(-9,false,false)==empty &&
        local_object_art_snapshot(99,true,true)==full,"complete status and invalid totals have bounded counts")
    s:=Session{game=new_game(),diagnostics=true,practice_enabled=true,local_object_art=partial}
    s.game.demo_mode=true
    practice_launch(&s,.Field)
    testing.expect(t,s.diagnostics && s.local_object_art==partial,"Practice retains the read-only startup art snapshot")
    base:=Session{}
    testing.expect(t,!base.diagnostics,"fresh sessions do not turn on F3")
}
