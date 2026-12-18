package cozy_farm

import "core:c"
import "core:fmt"
import "core:os"
import "core:strings"
import rl "vendor:raylib"
import rgl "vendor:raylib/rlgl"

PLAYER_PHOTO_DIRECTORY :: "screenshots"

frame_png :: proc() -> (rawptr, c.int) {
    if !photo_drawable(rl.GetScreenWidth(),rl.GetScreenHeight(),rl.GetRenderWidth(),rl.GetRenderHeight(),rl.IsWindowMinimized()) {return nil,0}
    frame := rl.LoadImageFromScreen()
    defer rl.UnloadImage(frame)
    width, height := rl.GetScreenWidth(), rl.GetScreenHeight()
    // Keep the logical scene instead of including unused Windows DPI backbuffer edges.
    if rl.GetRenderWidth() == width && rl.GetRenderHeight() == height &&
       (frame.width > width || frame.height > height) &&
       frame.width >= width && frame.height >= height {
        rl.ImageCrop(&frame, {0, f32(frame.height-height), f32(width), f32(height)})
    }
    if frame.data == nil || frame.width <= 0 || frame.height <= 0 { return nil, 0 }
    size: c.int
    data := rl.ExportImageToMemory(frame, ".png", &size)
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
        if status==.Protected {tell(g,"Screenshots folder is linked or is not a directory.")}
        else {tell(g,"Could not write to the screenshots folder.")}
        return
    }
    // Flush current geometry before swap; the other back buffer can still be black.
    rgl.DrawRenderBatchActive()
    data, size := frame_png()
    if data == nil || size <= 0 {
        if data != nil { rl.MemFree(data) }
        tell(g, "Photo capture failed.")
        return
    }
    defer rl.MemFree(data)
    payload := cast([^]byte)data
    path, status := write_photo_to_directory(PLAYER_PHOTO_DIRECTORY, g.day, g.area, composed, payload[:int(size)])
    if status == .Protected { tell(g, "Screenshots folder is linked or is not a directory."); return }
    if status != .OK { tell(g, "Could not write to the screenshots folder."); return }
    fmt.println("Cozy photo saved:", path)
    delete(path)
    tell(g, "Photo saved to the screenshots folder.")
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
    return save_stage(anchor, photo_filename_pattern(day, area, composed), payload)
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
