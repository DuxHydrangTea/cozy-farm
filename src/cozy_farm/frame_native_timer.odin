package cozy_farm_runtime

import win32 "core:sys/windows"

FRAME_WAIT_MAX_SECONDS :: 0.1
FRAME_WAIT_TICKS_PER_SECOND :: 10_000_000
FRAME_WAIT_TICKS_PER_MILLISECOND :: 10_000
FRAME_WAIT_TIMEOUT_SLACK_MS :: 20

// The rendering thread owns one timer. Pass copies only to read/wait; close the
// original once on that thread, never concurrently with a wait. No global
// resolution change, periodic timer, wake request, or callback is used.
when ODIN_OS == .Windows {
    Frame_Wait_Timer :: struct {handle: win32.HANDLE}

    // Odin already binds CreateWaitableTimerExW and WaitForSingleObject.
    // SetWaitableTimer uses a relative LARGE_INTEGER and fResume=false.
    foreign import frame_wait_kernel32 "system:Kernel32.lib"
    @(default_calling_convention="system")
    foreign frame_wait_kernel32 {
        @(link_name="SetWaitableTimer")
        frame_wait_set_once :: proc(
            handle: win32.HANDLE,
            due_time: ^win32.LARGE_INTEGER,
            period: win32.LONG,
            completion: win32.PTIMERAPCROUTINE,
            context_data: win32.LPVOID,
            resume: win32.BOOL,
        ) -> win32.BOOL ---

        @(link_name="CancelWaitableTimer")
        frame_wait_cancel :: proc(handle: win32.HANDLE) -> win32.BOOL ---
    }
} else {
    Frame_Wait_Timer :: struct {handle: rawptr}
}

// Windows versions that do not honor CREATE_WAITABLE_TIMER_HIGH_RESOLUTION
// can refuse this request. In that case callers keep their existing frame cap.
frame_wait_open :: proc() -> Frame_Wait_Timer {
    when ODIN_OS == .Windows {
        access := win32.SYNCHRONIZE | win32.DWORD(win32.TIMER_MODIFY_STATE)
        handle := win32.CreateWaitableTimerExW(nil, nil, win32.CREATE_WAITABLE_TIMER_HIGH_RESOLUTION, access)
        return {handle = handle}
    } else {
        return {}
    }
}

frame_wait_ready :: proc(t: Frame_Wait_Timer) -> bool {
    when ODIN_OS == .Windows {
        return t.handle != nil && t.handle != win32.INVALID_HANDLE_VALUE
    } else {
        return false
    }
}

// True only after the timer signaled. Reject invalid/nonfinite durations before
// converting; round up to a nonzero relative 100-ns interval. Request a finite
// OS timeout (at most 120 ms), not a promise about scheduling delay.
frame_wait_for :: proc(t: Frame_Wait_Timer, seconds: f64) -> bool {
    if !frame_wait_ready(t) || !(seconds > 0 && seconds <= FRAME_WAIT_MAX_SECONDS) { return false }
    when ODIN_OS == .Windows {
        exact_ticks := seconds * FRAME_WAIT_TICKS_PER_SECOND
        ticks := i64(exact_ticks)
        if f64(ticks) < exact_ticks { ticks += 1 }
        ticks = max(i64(1), ticks)

        due := win32.LARGE_INTEGER(-ticks)
        if !frame_wait_set_once(t.handle, &due, 0, nil, nil, false) { return false }

        wait_ms := (ticks + FRAME_WAIT_TICKS_PER_MILLISECOND - 1) / FRAME_WAIT_TICKS_PER_MILLISECOND
        timeout := win32.DWORD(wait_ms + FRAME_WAIT_TIMEOUT_SLACK_MS)
        if win32.WaitForSingleObject(t.handle, timeout) == win32.WAIT_OBJECT_0 { return true }
        _ = frame_wait_cancel(t.handle)
    }
    return false
}

frame_wait_close :: proc(t: ^Frame_Wait_Timer) {
    if t == nil { return }
    old := t^
    t^ = {}
    when ODIN_OS == .Windows {
        if frame_wait_ready(old) { _ = win32.CloseHandle(old.handle) }
    }
}
