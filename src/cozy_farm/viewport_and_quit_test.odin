package cozy_farm_runtime

import "core:os"
import "core:fmt"
import rl "vendor:raylib"

@(private) r17_quit_write_calls:int
r17_exit_write_probe :: proc(g:^Game)->Save_Status {
    r17_quit_write_calls+=1
    return .OK
}
r17_quit_busy_probe :: proc(g:^Game)->Save_UI_Notice {
    r17_quit_write_calls+=1
    return .Save_Busy
}
r17_quit_success_probe :: proc(g:^Game)->Save_UI_Notice {
    r17_quit_write_calls+=1
    return .Save_Succeeded
}

test_frame_viewport_and_quit_policy :: proc() {
    a:=Capture_Viewport{960,600,960,600}
    b:=Capture_Viewport{1280,720,1280,720}
    physical_only:=Capture_Viewport{1280,720,1920,1080}
    drawn:=Frame_Viewport_Stamp{a,true}
    zero:=Capture_Viewport{960,600,0,0}
    test_require(frame_pointer_layout_changed(&drawn,b) && !frame_pointer_layout_changed(&drawn,a) &&
        !frame_viewport_drawable(zero,false) && !frame_viewport_drawable(a,true) &&
        !frame_viewport_drawable({max(i32),600,960,600},false),
        "frame-admission/unknown or invalid drawable rejects old coordinates and unsafe dimensions")
    drawn={b,true}
    test_require(!frame_pointer_layout_changed(&drawn,b) && frame_pointer_layout_changed(&drawn,physical_only),
        "frame-admission/first click after actual new paint has fresh geometry; physical-only resize is visible")
    valid:=fit_camera_in_view({800,500},{820,510},0.05,960,600)
    empty:=fit_camera_in_view({800,500},{820,510},0.05,0,0)
    one_axis:=fit_camera_in_view({800,500},{820,510},0.05,0,600)
    test_require(valid.zoom>0 && empty=={} && one_axis=={},
        "frame-admission/camera never divides by zero on an empty native viewport")
    g:=new_game()
    s:=Session{game=g,camera=valid,photo_requested=true,order_armed=true,backup_review={valid=true},
        backup_until=12,studio={shot=true},commit_ui={pointer=2,quit_open=true}}
    frame_invalidate_drawable(&s,&drawn)
    test_require(s.game==g && s.camera==valid && !drawn.known && !s.photo_requested && !s.studio.shot &&
        !s.order_armed && !s.backup_review.valid && s.commit_ui.pointer==0 && !s.commit_ui.quit_open,
        "frame-admission/lost framebuffer preserves data and last usable camera but cancels pending input")
    test_require(!launch_wait_drawable(),"frame-admission/headless process never admits startup persistence")
    test_require(borderless_layout_allowed(false,960,600) && !borderless_layout_allowed(false,959,600) &&
        !borderless_layout_allowed(false,960,599) && borderless_layout_allowed(true,0,0),
        "frame-admission/borderless rejects undersized entry but always permits leaving it")
    test_require(native_fractional_framebuffer(physical_only) && !native_fractional_framebuffer(a) &&
        !native_fractional_framebuffer({960,600,1920,1200}) && !native_fractional_framebuffer({960,600,0,0}),
        "frame-admission/only distinct noninteger real framebuffer scaling can qualify for DPI evidence")
    header:=[24]u8{137,80,78,71,13,10,26,10,0,0,0,13,73,72,68,82,0,0,5,160,0,0,3,132}
    test_require(probe_png_size(header[:])=={1440,900} && probe_png_size(header[:19])=={},
        "frame-admission/DPI diagnostic checks the PNG's encoded dimensions, not just capture metadata")

    s={game=g};s.game.panel=.Pause
    r17_quit_write_calls=0
    pause_try_save_and_quit(&s,r17_quit_busy_probe)
    test_require(r17_quit_write_calls==1 && !s.quit_requested && s.commit_ui.quit_open &&
        s.commit_ui.quit_failed && s.commit_ui.quit_choice==0 && s.commit_ui.receipt==.Save_Busy,
        "quit/admitted guarded attempt stays in Pause when save is busy; default is Stay")
    pause_quit_failure_action(&s,3)
    test_require(!s.quit_requested && s.commit_ui.quit_discard_armed && r17_quit_write_calls==1,
        "quit/without-saving choice takes a second deliberate confirmation")
    pause_quit_failure_action(&s,3)
    test_require(s.quit_requested && s.quit_handled==.Without_Saving &&
        finish_game_exit(&s,r17_exit_write_probe)==.Protected && r17_quit_write_calls==1,
        "quit/confirmed discard never calls a second primary or exit-snapshot writer")
    s={game=g};s.game.panel=.Pause
    r17_quit_write_calls=0
    pause_try_save_and_quit(&s,r17_quit_success_probe)
    pause_try_save_and_quit(&s,r17_quit_success_probe)
    test_require(s.quit_requested && s.quit_handled==.Save_Complete &&
        finish_game_exit(&s,r17_exit_write_probe)==.OK && r17_quit_write_calls==1,
        "quit/successful explicit save is executed exactly once across close")
    s.quit_handled=.OS_Close
    test_require(finish_game_exit(&s,r17_exit_write_probe)==.OK && r17_quit_write_calls==2,
        "quit/OS close retains the existing independent exit-save workflow")
}

@(private) r17_stage_seen:bool
r17_fail_publication :: proc(staged,target:string)->bool {
    data,error:=os.read_entire_file(staged,context.allocator)
    defer delete(data)
    a,b:=os.dir(staged),os.dir(target)
    from,dest_error:=os.get_absolute_path(a if a!="" else ".",context.allocator)
    to,source_error:=os.get_absolute_path(b if b!="" else ".",context.allocator)
    defer {delete(from);delete(to)}
    r17_stage_seen=error==nil && string(data)==r17_companion_payload &&
        profile_entry_status(target,false)==.Missing && source_error==nil && dest_error==nil && from==to
    test_require(r17_stage_seen,"companion/injected failure observes a fully closed same-dir staged file")
    return false
}

r17_companion_payload :: "{synthetic-complete-companion}"

test_companion_publication_runtime :: proc() {
    old,cwd_error:=os.get_working_directory(context.allocator)
    folder,create_error:=os.make_directory_temp(old,"cozy-companion-proof-*",context.allocator)
    test_require(cwd_error==nil && create_error==nil && os.set_working_directory(folder)==nil,
        "companion/prepare explicitly owned native QA directory")
    defer {
        _=os.remove("occupied.snapshot.json")
        _=os.remove("owned-stage.tmp")
        _=os.set_working_directory(old)
        _=os.remove(folder)
        delete(old);delete(folder)
    }
    payload:=transmute([]byte)string(r17_companion_payload)
    // Failure injection occurs only after the real staging file was closed.
    path,status:=publish_companion("farm.json","farm.snapshot-*.json",payload,r17_fail_publication)
    visible,visible_err:=os.glob("farm.snapshot-*.json")
    defer round5_drop_archive_names(visible)
    staging,staging_err:=os.glob(COMPANION_STAGE_PATTERN)
    defer round5_drop_archive_names(staging)
    test_require(path=="" && status==.IO_Error && r17_stage_seen && visible_err==nil &&
        staging_err==nil && len(visible)==0 && len(staging)==0,
        "companion/publish failure sees complete same-dir staging, leaves no final basename or loose stage")
    test_require(os.write_entire_file("occupied.snapshot.json","existing complete bytes")==nil &&
        os.write_entire_file("owned-stage.tmp",payload)==nil,
        "companion/create explicit collision fixture")
    test_require(!companion_move_no_replace("owned-stage.tmp","occupied.snapshot.json") &&
        read_same_save_health("occupied.snapshot.json",transmute([]byte)string("existing complete bytes")) &&
        read_same_save_health("owned-stage.tmp",payload),
        "companion/nonreplace never erases an occupied final name or changes staged content")
    path,status=publish_companion("farm.json","farm.snapshot-*.json",payload)
    defer {if path!="" {_=os.remove(path);delete(path)}}
    test_require(status==.OK && read_same_save_health(path,payload) &&
        profile_entry_status("farm.json",false)==.Missing,
        "companion/publishes only complete bytes and never changes the primary file")
    final_stages,final_err:=os.glob(COMPANION_STAGE_PATTERN)
    defer round5_drop_archive_names(final_stages)
    test_require(final_err==nil && len(final_stages)==0 &&
        companion_leaf(".cozy-publish-proof42.tmp","farm.snapshot-*.json")=="farm.snapshot-proof42.json" &&
        companion_leaf(".cozy-publish-proof42.tmp","../*.json")=="",
        "companion/safe basename and clean successful staging lifecycle")
}

test_guarded_quit_runtime :: proc() {
    old,cwd_error:=os.get_working_directory(context.allocator)
    folder,create_error:=os.make_directory_temp(old,"cozy-quit-proof-*",context.allocator)
    test_require(cwd_error==nil && create_error==nil && os.set_working_directory(folder)==nil,
        "quit/create separate real guarded-writer test folder")
    defer {
        _=os.remove(SAVE_FILE);_=os.remove(ROUND5_BACKUP)
        _=os.set_working_directory(old);_=os.remove(folder)
        delete(old);delete(folder)
    }
    save_write_fixture_enabled=true
    defer {save_write_fixture_enabled=false}
    s:=runtime_probe_session();s.game.demo_mode=false
    _=reload_progress(&s.game)
    s.game.panel=.Pause;s.game.coins=321
    pause_action(&s,.Quit)
    qa_press_key(&s,.RIGHT);qa_press_key(&s,.ENTER)
    saved:=new_game()
    test_require(s.quit_requested && s.quit_handled==.Save_Complete && load_game(&saved,SAVE_FILE)==.OK && saved.coins==321,
        "quit/real guarded Save and Quit writes the exact reviewed progress before closing")
    r17_quit_write_calls=0
    test_require(finish_game_exit(&s,r17_exit_write_probe)==.OK && r17_quit_write_calls==0 &&
        profile_entry_status(ROUND5_BACKUP,false)==.Missing,
        "quit/real successful explicit close does not rotate or rewrite the primary on teardown")

    conflict:=runtime_probe_session();conflict.game.demo_mode=false
    _=reload_progress(&conflict.game)
    conflict.game.panel=.Pause;conflict.game.coins=322
    round5_write_game(SAVE_FILE,999)
    pause_action(&conflict,.Quit)
    qa_press_key(&conflict,.RIGHT);qa_press_key(&conflict,.ENTER)
    test_require(!conflict.quit_requested && conflict.commit_ui.quit_failed && conflict.game.save_locked &&
        conflict.commit_ui.receipt==.Save_Conflict && round5_read_game(SAVE_FILE,999),
        "quit/real fingerprint conflict keeps the window open and preserves the newer file")
    draw_frame(&conflict)
    qa_write_png(fmt.ctprintf("%s/qa-quit-conflict-en.png",old))
    conflict.game.vi_ui=true;conflict.game.high_contrast=true
    label:="Thoát không lưu"
    rail:=i32(pause_quit_failure_button(pause_rect(),2).width)-34
    tested_size:=pause_failed_quit_size(true,label,rail)
    compact:=pause_receipt_copy(.Save_Conflict,true)
    test_require(tested_size>=13 && vi_width(label,tested_size)<=rail &&
        vi_supported(compact) && vi_width(compact,16)<=565,
        "quit/compact Vietnamese save conflict and discard caption fit their native bounds")
    draw_frame(&conflict)
    qa_write_png(fmt.ctprintf("%s/qa-quit-conflict-vi.png",old))
    qa_press_key(&conflict,.RIGHT);qa_press_key(&conflict,.RIGHT)
    qa_press_key(&conflict,.ENTER)
    test_require(!conflict.quit_requested && conflict.commit_ui.quit_discard_armed,
        "quit/native first discard confirm never exits")
    qa_press_key(&conflict,.ENTER)
    test_require(conflict.quit_requested && conflict.quit_handled==.Without_Saving &&
        finish_game_exit(&conflict,r17_exit_write_probe)==.Protected && r17_quit_write_calls==0 &&
        round5_read_game(SAVE_FILE,999),
        "quit/native deliberate discard leaves newer files unchanged, without any second save call")
}
