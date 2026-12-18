
package cozy_farm_runtime

import "core:strings"

Festival_Lore_Entry :: struct {
    title: cstring,
    lines: [2]cstring,
}

// Shared order with season(): spring, summer, autumn, winter.
// The lines are Mira, then Theo. They are flavor, not offers or transactions.
FESTIVAL_LORE_ENTRIES :: [4]Festival_Lore_Entry{
    {"Creekblossom Fair", {
        "The first strawberries smell sweeter by the creek.",
        "After spring rain, I let the creek provide the music.",
    }},
    {"Sunwheel Social", {
        "The sunflowers make the lane look brighter than the sky.",
        "I cool my hands at the fountain after tending the flock.",
    }},
    {"Copperleaf Gathering", {
        "A good pumpkin makes supper smell like the first cool night.",
        "The sheep track red leaves all the way back to their fold.",
    }},
    {"Frostbell Jubilee", {
        "Snow turnips look quite plain until you slice one open.",
        "On a still morning, even the flock sounds softer in the snow.",
    }},
}

festival_lore_for_day :: proc(day:int)->Festival_Lore_Entry {
    entries:=FESTIVAL_LORE_ENTRIES
    return entries[season(day)]
}
festival_title :: proc(g: ^Game) -> cstring {
    return festival_lore_for_day(g.day).title
}

festival_lore :: proc(g: ^Game) -> [2]cstring {
    return festival_lore_for_day(g.day).lines
}

test_festival_lore :: proc() {
    days := [4]int{7,14,21,28}
    names := [4]string{"Creekblossom Fair","Sunwheel Social","Copperleaf Gathering","Frostbell Jubilee"}
    mira := [4]string{"strawberries","sunflowers","pumpkin","Snow turnips"}
    theo := [4]string{"creek","fountain","red leaves","flock"}
    g := new_game()
    g.area=.Town;g.player=FOUNTAIN_POS;g.clock=120
    g.inv[.Wheat]=3;g.coins=81
    npc_update(&g,0)
    snapshot,stock := g.quests,g.inv
    for day,i in days {
        g.day=day
        text:=festival_lore(&g)
        test_require(string(festival_title(&g))==names[i],"festival title matches the active season")
        test_require(strings.contains(string(text[0]),mira[i]) && strings.contains(string(text[1]),theo[i]) &&
            string(text[0])!=string(text[1]) && len(string(text[0]))<=65 && len(string(text[1]))<=65,
            "festival gives distinct, compact Mira and Theo lines")
        test_require(g.day==day && g.clock==120 && g.quests==snapshot && g.inv==stock && g.coins==81,
            "festival lore leaves time, quests and inventory unchanged")
    }
    g.day=29;g.clock=440
    test_require(string(festival_title(&g))==names[0],
        "festival title rolls into spring; time-window checks belong to the schedule")
}

