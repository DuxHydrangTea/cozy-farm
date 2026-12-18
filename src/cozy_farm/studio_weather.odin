package cozy_farm_runtime

import "core:fmt"
import "core:strings"
import rl "vendor:raylib"

Studio_Weather :: enum {Live,Clear,Cloudy,Rain,Flurries}

// Representative dates use the game's existing name and tint rather than
// keeping a second palette. The parity test checks every representative.
@(rodata) STUDIO_WEATHER_REFERENCE := [Weather]int{
    .Clear=1, .Cloudy=2, .Rain=3, .Flurries=3*DAYS_PER_SEASON+3,
}

studio_weather_resolve :: proc(day:int,mode:Studio_Weather)->Weather {
    switch mode {
    case .Live: return weather(day)
    case .Clear: return .Clear
    case .Cloudy: return .Cloudy
    case .Rain: return .Rain
    case .Flurries: return .Flurries
    }
    return weather(day)
}

studio_weather_tint :: proc(day:int,mode:Studio_Weather)->rl.Color {
    if mode<.Clear || mode>.Flurries do return weather_tint(day)
    return weather_tint(STUDIO_WEATHER_REFERENCE[studio_weather_resolve(day,mode)])
}

studio_weather_label :: proc(day:int,mode:Studio_Weather)->cstring {
    if mode<.Clear || mode>.Flurries do return fmt.ctprintf("Live: %s",weather_name(day))
    return weather_name(STUDIO_WEATHER_REFERENCE[studio_weather_resolve(day,mode)])
}

test_studio_weather :: proc() {
    live_match := true
    for day in 1..=(8*DAYS_PER_SEASON) {
        if studio_weather_resolve(day,.Live)!=weather(day) ||
           studio_weather_tint(day,.Live)!=weather_tint(day) ||
           !strings.contains(string(studio_weather_label(day,.Live)),string(weather_name(day))) {
            live_match=false
        }
    }
    test_require(live_match && string(studio_weather_label(3,.Live))=="Live: Rain",
        "studio live weather keeps the calendar and normal tint across two years")

    reference_match:=true
    for day,kind in STUDIO_WEATHER_REFERENCE {
        if weather(day)!=kind do reference_match=false
    }
    test_require(reference_match,"studio tint references name the actual four calendar palettes")

    modes:=[4]Studio_Weather{.Clear,.Cloudy,.Rain,.Flurries}
    kinds:=[4]Weather{.Clear,.Cloudy,.Rain,.Flurries}
    colors:=[4]rl.Color{{255,247,209,0},{76,92,87,18},{72,96,101,35},{199,213,207,31}}
    labels:=[4]cstring{"Clear","Cloudy","Rain","Flurries"}
    exact:=true
    for mode,i in modes {
        for day in 1..=(4*DAYS_PER_SEASON) {
            if studio_weather_resolve(day,mode)!=kinds[i] || studio_weather_tint(day,mode)!=colors[i] ||
               string(studio_weather_label(day,mode))!=string(labels[i]) {
                exact=false
            }
        }
    }
    test_require(exact,"studio explicit overrides stay fixed at the existing RGBA colors and labels")
    invalid:=Studio_Weather(99)
    test_require(studio_weather_resolve(24,invalid)==.Flurries &&
        studio_weather_tint(24,invalid)==weather_tint(24) &&
        string(studio_weather_label(24,invalid))=="Live: Flurries",
        "studio invalid weather mode falls back safely to live")
}

