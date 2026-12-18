package cozy_farm_runtime

import "core:c"
import "core:fmt"
import "core:os"
import "core:strings"
import rl "vendor:raylib"
import rgl "vendor:raylib/rlgl"

PLAYER_PHOTO_DIRECTORY :: "screenshots"

PHOTO_PIXEL_BUDGET :: i64(16*1024*1024) // At most 64 MiB of decoded RGBA.

photo_pixels_ok :: proc(w,h:i32)->bool {
    return w>0 && h>0 && i64(w)*i64(h)<=PHOTO_PIXEL_BUDGET
}

photo_capture_bounds :: proc(v:Capture_Viewport,minimized:bool)->bool {
    return !minimized && photo_pixels_ok(v.w,v.h) && photo_pixels_ok(v.rw,v.rh)
}

Photo_Crop_Plan :: struct {x,y,width,height:i32,valid:bool}
photo_crop_plan :: proc(v:Capture_Viewport,source_w,source_h:i32)->Photo_Crop_Plan {
    if !photo_capture_bounds(v,false) || !photo_pixels_ok(source_w,source_h) {return {}}
    // Raylib reports physical render dimensions at high DPI. Old drivers can
    // expose extra padding in the readback. Keep only the active bottom-aligned
    // content; refuse a buffer that cannot contain that rectangle.
    if source_w<v.rw || source_h<v.rh {return {}}
    return {0,source_h-v.rh,v.rw,v.rh,true}
}

frame_png :: proc(actual_w:^i32=nil,actual_h:^i32=nil) -> (rawptr, c.int) {
    v:=capture_current_viewport()
    if !photo_capture_bounds(v,rl.IsWindowMinimized()) {return nil,0}
    frame := rl.LoadImageFromScreen()
    if frame.data == nil {return nil,0}
    defer rl.UnloadImage(frame)
    crop:=photo_crop_plan(v,frame.width,frame.height)
    if !crop.valid {return nil,0}
    if crop.width!=frame.width || crop.height!=frame.height {
        rl.ImageCrop(&frame,{f32(crop.x),f32(crop.y),f32(crop.width),f32(crop.height)})
    }
    if frame.data==nil || frame.width!=crop.width || frame.height!=crop.height {return nil,0}
    size: c.int
    data := rl.ExportImageToMemory(frame, ".png", &size)
    if actual_w!=nil {actual_w^=frame.width}
    if actual_h!=nil {actual_h^=frame.height}
    return data, size
}

photo_drawable :: proc(w,h,rw,rh:i32,minimized:bool)->bool {
    return !minimized && w>0 && h>0 && rw>0 && rh>0
}

photo_preflight_status :: proc(directory:string)->Save_Status {
    existing:=profile_entry_status(directory,true)
    return .OK if existing==.Missing else existing
}

// Names depend on game state and a boolean only; no user-provided path components.
photo_filename_pattern :: proc(day: int, area: Area, composed := false) -> string {
    location := "farm" if area == .Farm else "town"
    suffix := "studio-" if composed else ""
    return fmt.tprintf("cozy-photo-day%06d-%s-%s*.png", day, location, suffix)
}

// Explicit F2/Studio capture only. No path checks or mkdir happen on entry to Studio.
save_player_photo :: proc(g: ^Game, composed := false) {
    if status:=photo_preflight_status(PLAYER_PHOTO_DIRECTORY);status!=.OK {
        photo_receipt_failure(g,status)
        return
    }
    // Flush current geometry before swap; the other back buffer can still be black.
    rgl.DrawRenderBatchActive()
    data, size := frame_png()
    if data == nil || size <= 0 {
        if data != nil { rl.MemFree(data) }
        photo_receipt_record(g,.Capture_Failed)
        return
    }
    defer rl.MemFree(data)
    payload := cast([^]byte)data
    path, status := write_photo_to_directory(PLAYER_PHOTO_DIRECTORY, g.day, g.area, composed, payload[:int(size)])
    if status!=.OK {photo_receipt_failure(g,status);return}
    fmt.println("Cozy photo saved:",path)
    photo_receipt_record(g,.Saved,path)
    delete(path)
}

prepare_photo_directory :: proc(directory: string) -> Save_Status {
    status := profile_entry_status(directory, true)
    if status != .Missing { return status }
    err := os.make_directory(directory)
    if err != nil && err != .Exist { return .IO_Error }
    return profile_entry_status(directory, true)
}

// The production directory is fixed; a different directory is passed only by owned
// QA fixtures. Reusing the profile classifier catches Windows name-surrogate links
// without misclassifying OneDrive's ordinary cloud metadata as redirection.
write_photo_to_directory :: proc(directory: string, day: int, area: Area, composed: bool, payload: []byte) -> (string, Save_Status) {
    if len(payload) == 0 { return "", .Invalid }
    status := prepare_photo_directory(directory)
    if status != .OK { return "", status }
    anchor := fmt.tprintf("%s/cozy.png", directory)
    return publish_companion(anchor, photo_filename_pattern(day, area, composed), payload)
}

// No graphics, personal screenshot root or gameplay save access in this fixture.
test_photo_storage :: proc() {
    directory :: "qa-photo-storage-dir"
    blocked :: "qa-photo-storage-file"
    sentinel :: "test file, do not replace"
    test_require(profile_entry_status(directory, true) == .Missing && profile_entry_status(blocked, false) == .Missing, "photo storage fixtures start empty")
    test_require(PLAYER_PHOTO_DIRECTORY == "screenshots", "photo output root is fixed")
    test_require(photo_filename_pattern(43, .Farm) == "cozy-photo-day000043-farm-*.png", "default F2 keeps exact farm filename pattern")
    test_require(photo_filename_pattern(43, .Town) == "cozy-photo-day000043-town-*.png", "default F2 keeps exact town filename pattern")
    test_require(photo_filename_pattern(43, .Farm, true) == "cozy-photo-day000043-farm-studio-*.png", "composed photo adds the studio filename marker")
    test_require(profile_entry_status(directory, true) == .Missing, "generating display names does not create a directory")
    _, empty := write_photo_to_directory(directory, 43, .Farm, false, nil)
    test_require(empty == .Invalid && profile_entry_status(directory, true) == .Missing, "failed capture does not create a directory")

    data := [8]byte{137, 80, 78, 71, 13, 10, 26, 10}
    a, a_status := write_photo_to_directory(directory, 43, .Farm, false, data[:])
    defer delete(a)
    b, b_status := write_photo_to_directory(directory, 43, .Farm, false, data[:])
    defer delete(b)
    c, c_status := write_photo_to_directory(directory, 43, .Farm, true, data[:])
    defer delete(c)
    test_require(a_status == .OK && b_status == .OK && c_status == .OK && a != b && b != c && a != c, "repeated F2 and distinct Studio captures never clobber each other")
    test_require(strings.has_prefix(os.base(a), "cozy-photo-day000043-farm-") && strings.has_suffix(a, ".png"), "default capture stores an exclusive PNG filename")
    test_require(strings.has_prefix(os.base(c), "cozy-photo-day000043-farm-studio-") && strings.has_suffix(c, ".png"), "Studio capture stores a visibly distinct PNG filename")
    raw, read_status := save_read(c)
    defer delete(raw)
    test_require(read_status == .OK && string(raw) == string(data[:]), "composed capture bytes are stored unchanged")
    test_photo_store_collisions(blocked, sentinel, data[:])
    fmt.println("QA_TEST_PASS")
}

test_photo_store_collisions :: proc(blocked, sentinel: string, data: []byte) {
    test_require(os.write_entire_file(blocked, sentinel) == nil, "create isolated screenshot path collision")
    _, denied := write_photo_to_directory(blocked, 43, .Farm, true, data)
    raw, status := save_read(blocked)
    defer delete(raw)
    test_require(denied == .Protected && status == .OK && string(raw) == sentinel, "photo refuses a non-directory and preserves it intact")

    // Host QA may provide a junction to an empty, owned, sibling fixture directory.
    link :: "qa-photo-dir-link"
    if profile_entry_status(link, true) != .Missing {
        _, linked := write_photo_to_directory(link, 43, .Farm, true, data)
        test_require(linked == .Protected, "photo refuses an isolated Windows directory junction")
    }
}
