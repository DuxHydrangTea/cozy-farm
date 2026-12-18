package cozy_farm_runtime
import rl "vendor:raylib"

// Calendar weather is derived from the day. Rendering, forecasts and rainy
// road traction need no new save fields; Studio preview never changes it.
Weather :: enum {Clear,Cloudy,Rain,Flurries}
weather :: proc(day:int) -> Weather {
    weekday:=(max(day,1)-1)%DAYS_PER_SEASON
    tag:=season(day)
    switch weekday {
    case 1,5: return .Cloudy
    case 2,4:
        if tag==3 {return .Flurries}
        if tag==1 && weekday==4 {return .Clear}
        return .Rain
    }
    return .Clear
}
weather_name :: proc(day:int) -> cstring {
    switch weather(day) {
    case .Clear: return "Clear"
    case .Cloudy: return "Cloudy"
    case .Rain: return "Rain"
    case .Flurries: return "Flurries"
    }
    return "Clear"
}
weather_tint :: proc(day:int) -> rl.Color {
    switch weather(day) {
    case .Clear: return {255,247,209,0}
    case .Cloudy: return {76,92,87,18}
    case .Rain: return {72,96,101,35}
    case .Flurries: return {199,213,207,31}
    }
    return {}
}
test_weather :: proc() {
    test_require(weather(1)==.Clear && weather(3)==.Rain,"spring forecast is clear then rainy")
    test_require(weather(10)==.Rain && weather(12)==.Clear,"summer alternates rain and clear")
    test_require(weather(24)==.Flurries && weather(26)==.Flurries,"winter uses geometry-only flurries")
    test_require(weather(31)==weather(3),"deterministic weather repeats next farming year")
}

