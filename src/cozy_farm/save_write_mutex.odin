package cozy_farm_runtime

import win32 "core:sys/windows"

SAVE_WRITE_MUTEX_NAME :: "Local\\CozyHollowFarm"
SAVE_WRITE_FIXTURE_MUTEX_NAME :: "Local\\CozyHollowFarm.QA.WriteLease"

@(private)
save_write_fixture_enabled := false

// Dedicated QA entrypoints only, once before starting any leases in this process.
// There is no user argument/interface to choose arbitrary mutex names.
save_write_fixture_scope :: proc() { save_write_fixture_enabled = true }

Save_Write_Lease :: struct {
    handle: win32.HANDLE,
    owner_thread: win32.DWORD,
    abandoned: bool,
}

when ODIN_OS == .Windows {
    foreign import save_write_kernel32 "system:Kernel32.lib"
    @(default_calling_convention="system")
    foreign save_write_kernel32 {
        @(link_name="CreateMutexW")
        save_write_create_mutex :: proc(attributes: ^win32.SECURITY_ATTRIBUTES,
                                        initial_owner: win32.BOOL,
                                        name: win32.LPCWSTR) -> win32.HANDLE ---
        @(link_name="ReleaseMutex")
        save_write_release_mutex :: proc(handle: win32.HANDLE) -> win32.BOOL ---
    }
}

// Only cooperating upgraded Windows processes in the current session are serialized.
// Never wait: a busy operation may be retried explicitly once the other writer finishes.
// Each .OK (including abandoned) owns the mutex and requires validating the actual
// on-disk state again, while holding it, before making any change.
save_write_enter :: proc() -> (Save_Write_Lease, Save_Status) {
    when ODIN_OS == .Windows {
        name := cstring16(win32.L(SAVE_WRITE_MUTEX_NAME))
        if save_write_fixture_enabled { name = cstring16(win32.L(SAVE_WRITE_FIXTURE_MUTEX_NAME)) }
        handle := save_write_create_mutex(nil, false, name)
        if handle == nil { return {}, .IO_Error }
        wait := win32.WaitForSingleObject(handle, 0)
        // WAIT_ABANDONED_0 for a single mutex; Win32 grants ownership to this caller.
        abandoned := wait == win32.DWORD(0x80)
        if wait == win32.WAIT_OBJECT_0 || abandoned {
            return {handle, win32.GetCurrentThreadId(), abandoned}, .OK
        }
        win32.CloseHandle(handle)
        if wait == win32.WAIT_TIMEOUT { return {}, .Busy }
        return {}, .IO_Error
    } else {
        // No silent unlocked writer on unsupported targets.
        return {}, .IO_Error
    }
}

// Release once per successful enter, even when the operation failed, on its acquiring
// OS thread. Win32 recursion is allowed, but every successful reentry adds one release.
save_write_leave :: proc(lease: Save_Write_Lease) {
    when ODIN_OS == .Windows {
        if lease.handle == nil { return }
        assert(lease.owner_thread == win32.GetCurrentThreadId(),
               "save write lease must be released on the acquiring thread")
        save_write_release_mutex(lease.handle)
        win32.CloseHandle(lease.handle)
    }
}
