package cozy_farm_runtime

import "core:strings"

profile_picker_intro :: proc() -> cstring {
    return "Main is the default. Each named farm keeps its own progress and backup."
}

profile_picker_demo_note :: proc() -> cstring {
    return "Demo is separate: it never loads or saves farm progress."
}

// No save contents, paths, or typed name are needed to choose this copy.
profile_picker_status :: proc(c:^Profile_Catalog,typing:bool,valid:bool)->cstring {
    if c!=nil {
        if c.status==.Protected do return "Profiles folder protected. Named farms cannot be loaded or saved."
        if c.status!=.OK && c.status!=.Missing do return "Named farm list unavailable. Main can still be selected."
    }
    if typing {
        if !valid do return "Use 1-24 lowercase letters, digits or hyphens. 'main' selects Main."
        return "Valid name. Enter to continue; 'main' is the default profile."
    }
    if c!=nil && c.status==.Missing do return "No named folder yet. You can type a farm name or choose Main."
    if c!=nil && c.limited do return "Named farm list may be incomplete. Type a known name to select it."
    if c!=nil && c.count==0 do return "No named farms listed. Type a farm name or choose Main."
    return "Names only. Farm progress is not read while displaying this list."
}

test_profile_picker_copy :: proc() {
    listed:=Profile_Catalog{status=.OK,count=2}
    empty:=Profile_Catalog{status=.OK}
    limited:=Profile_Catalog{status=.OK,count=8,limited=true}
    missing:=Profile_Catalog{status=.Missing}
    locked:=Profile_Catalog{status=.Protected}
    unreadable:=Profile_Catalog{status=.IO_Error}
    list:=string(profile_picker_status(&listed,false,false))
    partial:=string(profile_picker_status(&limited,false,false))
    none:=string(profile_picker_status(&empty,false,false))
    absent:=string(profile_picker_status(&missing,false,false))
    protected:=string(profile_picker_status(&locked,true,true))
    unavailable:=string(profile_picker_status(&unreadable,false,false))
    invalid:=string(profile_picker_status(&listed,true,valid_save_profile("UPPER/path")))
    valid:=string(profile_picker_status(&listed,true,valid_save_profile("garden-1")))
    main:=string(profile_picker_status(&listed,true,valid_save_profile("main")))
    intro:=string(profile_picker_intro())
    demo:=string(profile_picker_demo_note())
    test_require(strings.contains(list,"Names only") && strings.contains(list,"not read") &&
        strings.contains(absent,"type a farm name") && strings.contains(none,"No named farms listed") &&
        strings.contains(partial,"list may be incomplete") && strings.contains(intro,"Main is the default") &&
        strings.contains(intro,"own progress and backup") &&
        strings.contains(demo,"never loads or saves"),
        "picker copy distinguishes preview, Main, independent named saves, and Demo")
    test_require(strings.contains(protected,"cannot be loaded or saved") &&
        protected==string(profile_picker_status(&locked,false,false)) &&
        strings.contains(unavailable,"list unavailable"),
        "picker copy does not offer unsafe names when named storage is protected")
    test_require(strings.contains(invalid,"1-24 lowercase letters, digits or hyphens") &&
        strings.contains(valid,"Enter to continue") && valid==main && !strings.contains(valid,"new"),
        "picker copy describes exact slug syntax without assuming a valid name is new")

    lines:=[10]cstring{
        profile_picker_intro(),profile_picker_demo_note(),profile_picker_status(&listed,false,false),
        profile_picker_status(&empty,false,false),profile_picker_status(&limited,false,false),
        profile_picker_status(&missing,false,false),profile_picker_status(&locked,false,false),
        profile_picker_status(&unreadable,false,false),profile_picker_status(&listed,true,false),
        profile_picker_status(&listed,true,true),
    }
    for line in lines {
        test_require(controls_nav_ascii(line,85),"picker navigation status fits the compact ASCII line")
    }
}
