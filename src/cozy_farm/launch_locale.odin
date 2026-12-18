package cozy_farm_runtime

import "core:strings"
import "core:testing"

Launch_Language :: enum {Stored, English, Vietnamese}
Launch_Arg_Error :: enum {None, Unknown, Profile, Width, Height, Language, Choose_Conflict, Practice_Conflict, Diagnostic_Conflict}

launch_language_parse :: proc(label:string)->(Launch_Language,bool) {
    if label=="en" {return .English,true}
    if label=="vi" {return .Vietnamese,true}
    return .Stored,false
}

launch_language_vietnamese :: proc(language:Launch_Language,saved_vi:bool)->bool {
    switch language {
    case .Stored: return saved_vi
    case .English: return false
    case .Vietnamese: return true
    }
    return saved_vi
}

launch_information_mode :: proc(mode:Run_Mode)->bool {return mode==.Help || mode==.Version}

launch_information_conflict :: proc(old,new:Run_Mode)->bool {
    return old!=.Play && new!=.Play && launch_information_mode(old)!=launch_information_mode(new)
}

launch_invalid :: proc(o:^Options,kind:Launch_Arg_Error) {
    if o.launch_error==.None {o.launch_error=kind}
}

launch_error_copy :: proc(kind:Launch_Arg_Error,vi:bool)->string {
    switch kind {
    case .None: return ""
    case .Unknown:
        return "Không nhận ra tùy chọn. Dùng --help để xem cú pháp." if vi else
            "Unknown option. Run --help for the supported launch options."
    case .Profile:
        return "--profile cần 1-24 ký tự: a-z, 0-9 hoặc dấu gạch nối." if vi else
            "--profile expects 1-24 characters: a-z, 0-9 or hyphen."
    case .Width:
        return "--width cần một số pixel dương, ví dụ --width=1280." if vi else
            "--width expects a positive pixel count, for example --width=1280."
    case .Height:
        return "--height cần một số pixel dương, ví dụ --height=720." if vi else
            "--height expects a positive pixel count, for example --height=720."
    case .Language:
        return "Language / Ngôn ngữ: use --lang=en or --lang=vi."
    case .Choose_Conflict:
        return "--choose-farm không dùng cùng --profile, --demo hoặc --practice." if vi else
            "--choose-farm cannot combine with --profile, --demo or --practice."
    case .Practice_Conflict:
        return "--practice không dùng cùng --profile." if vi else "--practice cannot use --profile."
    case .Diagnostic_Conflict:
        return "--help và --version không dùng cùng chế độ kiểm thử." if vi else
            "--help and --version cannot be combined with a test or diagnostic mode."
    }
    return ""
}

// root-odin-test: launch_localized_args_test
launch_localized_args_test :: proc(t:^testing.T) {
    o:=parse_launch_options({"--lang=vi","--width=640","--height=480","--demo"})
    testing.expect(t,o.launch_error==.None && o.language==.Vietnamese && o.demo_mode && o.w==960 && o.h==600)
    o=parse_launch_options({"--choose-farm","--lang=en"})
    testing.expect(t,o.launch_error==.None && o.language==.English && o.choose_farm &&
        !launch_language_vietnamese(o.language,true))
    testing.expect(t,launch_language_vietnamese(.Stored,true) && !launch_language_vietnamese(.Stored,false))
    o=parse_launch_options({"--width=nope","--profile=../private","--lang=vi","--practice"})
    testing.expect(t,o.launch_error==.Width && o.language==.Vietnamese &&
        strings.contains(launch_error_copy(o.launch_error,true),"pixel") &&
        !strings.contains(launch_error_copy(o.launch_error,true),"private"))
    o=parse_launch_options({"--choose-farm","--demo"})
    testing.expect(t,o.launch_error==.Choose_Conflict)
    o=parse_launch_options({"--lang=xx"})
    testing.expect(t,o.launch_error==.Language && strings.contains(launch_error_copy(.Language,false),"Ngôn ngữ"))
    collision_cases:=[4][2]string{{"--help","--test-save-write"},{"--test-save-write","--help"},
                                  {"--version","--test-localized-ui"},{"--test-photo","-h"}}
    for pair in collision_cases {
        args:=pair
        o=parse_launch_options(args[:])
        testing.expect(t,o.launch_error==.Diagnostic_Conflict)
    }
    o=parse_launch_options({"--help","--version","--lang=vi"})
    testing.expect(t,o.launch_error==.None && o.mode==.Version && o.language==.Vietnamese)
    o=parse_launch_options({"--test-profile-close","--profile=alpha","--width=960"})
    testing.expect(t,o.launch_error==.None && o.mode==.Profile_Close_Test && o.profile_name=="alpha" && o.w==960)
    o=parse_launch_options({"--test-photo-studio","--lang=en","--height=600"})
    testing.expect(t,o.launch_error==.None && o.mode==.Studio_Test && o.h==600)
}
