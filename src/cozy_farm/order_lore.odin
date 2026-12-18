
package cozy_farm_runtime

import "core:strings"

Courier_Lore_Entry :: struct {
    recipient, note: cstring,
}

// These are flavor-only Market drop-offs, separate from Mira and Theo's favors.
COURIER_LORE :: [6]Courier_Lore_Entry{
    {"Cora", "Paid bakery order. Bring it to the Market when you can."},
    {"Rowan", "Paid order for my rounds. Drop it off by the Market."},
    {"Nessa", "Paid order for my shop. The Market is the drop-off."},
    {"Bram", "Paid order for the inn. Please deliver by the Market."},
    {"Ivy", "Paid garden order, not a favor. Drop off by the Market."},
    {"Ellis", "Paid stock for my stall. Bring it to the Market."},
}

order_lore :: proc(g: ^Game) -> (recipient, note: cstring) {
    if g.day<2 do return "", "Paid courier orders start on day 2."
    entries:=COURIER_LORE
    row:=entries[(g.day-2)%len(entries)]
    return row.recipient,row.note
}

test_order_lore :: proc() {
    g:=new_game()
    name,note:=order_lore(&g)
    test_require(string(name)=="" && string(note)=="Paid courier orders start on day 2.",
        "courier lore does not advertise a day-one recipient")
    want:=[6]string{"Cora","Rowan","Nessa","Bram","Ivy","Ellis"}
    for recipient,i in want {
        g.day=i+2
        name,note=order_lore(&g)
        test_require(string(name)==recipient && strings.contains(string(note),"Paid") &&
            strings.contains(string(note),"Market") && len(string(note))<=62,
            "courier names rotate and notes distinguish paid Market orders from favors")
    }
    g.day=2
    first_name,first_note:=order_lore(&g)
    g.day+=len(want)*100
    name,note=order_lore(&g)
    test_require(string(name)==string(first_name) && string(note)==string(first_note),
        "courier flavor repeats deterministically from the day alone")
    g.area=.Town;g.player=FOUNTAIN_POS;g.clock=517;g.level=4;g.coins=730;g.inv[.Wheat]=15
    npc_update(&g,0)
    snapshot,stock,day:=g.quests,g.inv,g.day
    name,note=order_lore(&g)
    test_require(string(name)==string(first_name) && string(note)==string(first_note) &&
        g.quests==snapshot && g.inv==stock && g.area==.Town && g.player==FOUNTAIN_POS &&
        g.day==day && g.clock==517 && g.coins==730,
        "courier lore is read-only and independent of location, time, stock and progress")
}

