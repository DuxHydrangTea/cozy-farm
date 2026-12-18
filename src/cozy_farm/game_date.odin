package cozy_farm_runtime

// Inclusive day limit already used by the save schema. These helpers do not
// change serialized fields or the historical validation of accepted orders.
LAST_PLAYABLE_DAY :: 1_000_000

playable_day :: proc(day:int)->bool {
    return day>=1 && day<=LAST_PLAYABLE_DAY
}

playable_day_after :: proc(day,offset:int)->int {
    if !playable_day(day) || offset<0 || offset>LAST_PLAYABLE_DAY-day {return -1}
    return day+offset
}
