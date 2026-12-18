package cozy_farm_runtime

import "core:fmt"
import "core:os"
import "core:strings"
import win "core:sys/windows"

COMPANION_STAGE_PREFIX :: ".cozy-publish-"
COMPANION_STAGE_SUFFIX :: ".tmp"
COMPANION_STAGE_PATTERN :: COMPANION_STAGE_PREFIX + "*" + COMPANION_STAGE_SUFFIX

Companion_Publish :: proc(source,target:string)->bool

companion_leaf :: proc(stage,pattern:string)->string {
    name:=os.base(stage)
    if !strings.has_prefix(name,COMPANION_STAGE_PREFIX) || !strings.has_suffix(name,COMPANION_STAGE_SUFFIX) {
        return ""
    }
    salt:=name[len(COMPANION_STAGE_PREFIX):len(name)-len(COMPANION_STAGE_SUFFIX)]
    if len(salt)==0 {return ""}
    for c in salt {
        if !((c>='a' && c<='z') || (c>='A' && c<='Z') || (c>='0' && c<='9') || c=='-' || c=='_') {return ""}
    }
    star:=-1
    for ch,i in pattern {
        if ch=='*' {
            if star>=0 {return ""}
            star=i
        } else if ch=='/' || ch=='\\' || ch==':' {return ""}
    }
    if star<1 || star>=len(pattern)-1 {return ""}
    return fmt.tprintf("%s%s%s",pattern[:star],salt,pattern[star+1:])
}

companion_move_no_replace :: proc(source,target:string)->bool {
    when ODIN_OS==.Windows {
        a:=win.utf8_to_wstring(source)
        b:=win.utf8_to_wstring(target)
        if a==nil || b==nil {return false}
        // Deliberately omit REPLACE_EXISTING and COPY_ALLOWED. Both names
        // are siblings; the synced stage is renamed on the same volume.
        return bool(win.MoveFileExW(a,b,win.MOVEFILE_WRITE_THROUGH))
    } else {
        // An exclusive link publishes the completed inode atomically.
        // The caller unlinks only its own temporary name afterward.
        return os.link(source,target)==nil
    }
}

// Only newly named photos, copies and corrupt archives use this helper.
// Primary and rolling backup replacements retain their original writer.
publish_companion :: proc(anchor,pattern:string,payload:[]byte,commit:Companion_Publish=companion_move_no_replace)->(string,Save_Status) {
    staged,status:=save_stage(anchor,COMPANION_STAGE_PATTERN,payload)
    if status!=.OK {return "",status}
    consumed:=false
    defer {
        // Do not touch the old name again after an exclusive Windows rename.
        if !consumed {_=os.remove(staged)}
        delete(staged)
    }
    leaf:=companion_leaf(staged,pattern)
    if leaf=="" {return "",.Invalid}
    dir:=os.dir(staged)
    if dir=="" {dir="."}
    target,err:=os.join_path({dir,leaf},context.allocator)
    if err!=nil {return "",.IO_Error}
    if !commit(staged,target) {
        delete(target)
        return "",.IO_Error
    }
    when ODIN_OS==.Windows {consumed=true}
    return target,.OK
}
