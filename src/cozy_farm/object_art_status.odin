package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import "core:testing"
import rl "vendor:raylib"

LOCAL_OBJECT_ART_TOTAL :: len(SCENERY_TREES)+2
Object_Art_Group :: enum {Structures,Crop_Sheets,Item_Icons,Town_Sheets,Other_Livestock}
LOCAL_EXTRA_ART_TOTAL :: [Object_Art_Group]int{
    .Structures=len(FARM_STRUCTURE_ART),.Crop_Sheets=2,.Item_Icons=1,.Town_Sheets=5,.Other_Livestock=3,
}
Local_Object_Art :: struct {
    checked,extended_checked:bool,
    loaded:int,
    extra:[Object_Art_Group]int,
}
OBJECT_ART_ROWS :: 5 // original row, two paired rows, livestock, optional contrast note

local_object_art_extend :: proc(state:^Local_Object_Art,structures,crops,icons,town,livestock:int) {
    state.extended_checked=true
    got:= [Object_Art_Group]int{.Structures=structures,.Crop_Sheets=crops,
        .Item_Icons=icons,.Town_Sheets=town,.Other_Livestock=livestock}
    for maximum,kind in LOCAL_EXTRA_ART_TOTAL {state.extra[kind]=clamp(got[kind],0,maximum)}
}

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

local_object_group_label :: proc(scratch:[]u8,state:Local_Object_Art,kind:Object_Art_Group,vi:bool)->string {
    names_en:=[Object_Art_Group]string{.Structures="Buildings & props",.Crop_Sheets="Crop sheets",.Item_Icons="Icons",.Town_Sheets="Town object sheets",.Other_Livestock="Duck, cow & sheep"}
    names_vi:=[Object_Art_Group]string{.Structures="Nhà và đồ vật",.Crop_Sheets="Ảnh cây trồng",.Item_Icons="Biểu tượng",.Town_Sheets="Ảnh đồ vật phố",.Other_Livestock="Vịt, bò và cừu"}
    total:=LOCAL_EXTRA_ART_TOTAL
    count:=state.extra[kind]
    name:=names_vi[kind] if vi else names_en[kind]
    if count==0 {return fmt.bprintf(scratch,"%s: mặc định" if vi else "%s: default",name)}
    if count==total[kind] {return fmt.bprintf(scratch,"%s: %d/%d",name,count,total[kind])}
    return fmt.bprintf(scratch,"%s: một phần %d/%d" if vi else "%s: partial %d/%d",name,count,total[kind])
}

local_object_art_rows :: proc(buf:^[OBJECT_ART_ROWS][160]u8,state:Local_Object_Art,vi,contrast:bool)->[OBJECT_ART_ROWS]string {
    rows:=[OBJECT_ART_ROWS]string{}
    if !state.checked {return rows}
    rows[0]=local_object_art_label(buf[0][:],state,vi)
    if !state.extended_checked {return rows}
    text:[Object_Art_Group][70]u8
    labels:[Object_Art_Group]string
    for kind in Object_Art_Group {labels[kind]=local_object_group_label(text[kind][:],state,kind,vi)}
    rows[1]=fmt.bprintf(buf[1][:],"%s  |  %s",labels[.Structures],labels[.Crop_Sheets])
    rows[2]=fmt.bprintf(buf[2][:],"%s  |  %s",labels[.Item_Icons],labels[.Town_Sheets])
    rows[3]=fmt.bprintf(buf[3][:],"%s",labels[.Other_Livestock])
    if contrast {rows[4]="Tương phản cao: một số vật dùng hình mặc định." if vi else "High contrast uses default art for some objects."}
    return rows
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
    extended:=partial
    local_object_art_extend(&extended,6,1,1,3,0)
    testing.expect(t,extended.extra=={.Structures=6,.Crop_Sheets=1,.Item_Icons=1,.Town_Sheets=3,.Other_Livestock=0} && extended.extended_checked,
        "extended status counts only loaded runtime sheets, including one shared town sign")
    rows_buf:[OBJECT_ART_ROWS][160]u8
    rows:=local_object_art_rows(&rows_buf,extended,true,true)
    testing.expect(t,strings.contains(rows[1],"6/6") && strings.contains(rows[1],"một phần 1/2") &&
        strings.contains(rows[2],"1/1") && strings.contains(rows[2],"một phần 3/5") &&
        strings.contains(rows[3],"mặc định") && strings.contains(rows[4],"Tương phản cao"),
        "rows show fully loaded, partial, fallback and intentional contrast independently")
    for row in rows {testing.expect(t,vi_supported(row) && vi_width(row,15)<=490,"rows fit the HUD at 960px")}
    rows=local_object_art_rows(&rows_buf,extended,false,false)
    for row in rows {testing.expect(t,len(row)<96,"English rows fit the draw scratch without trimming")}
    testing.expect(t,rows[4]=="" && strings.contains(rows[2],"partial 3/5"),"standard contrast does not claim intentional fallback")
    s:=Session{game=new_game(),diagnostics=true,practice_enabled=true,local_object_art=extended}
    s.game.demo_mode=true
    practice_launch(&s,.Field)
    testing.expect(t,s.diagnostics && s.local_object_art==extended,"Practice retains the read-only startup art snapshot")
    base:=Session{}
    testing.expect(t,!base.diagnostics,"fresh sessions do not turn on F3")
}
