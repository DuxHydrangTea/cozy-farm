package cozy_farm_runtime

import "core:fmt"

// Present the chosen action only. The existing selector independently checks reach on confirm.
focus_town_action :: proc(g:^Game,t:Target) -> cstring {
    if g==nil || g.area!=.Town { return nil }
    #partial switch t.kind {
    case .Gate:
        if t.index==0 { return "Return to Farm" }
    case .Stall:
        if label:=focus_stall_label(t.index); label!=nil {
            return fmt.ctprintf("Open %s",label)
        }
    case .Festival_Board:
        if t.index==0 {return "Read festival bulletin"}
    case .NPC:
        if t.index>=0 && t.index<len(QUEST_NPCS) {
            people:=QUEST_NPCS
            return fmt.ctprintf("Talk to %s",people[t.index].name)
        }
    }
    return nil
}

focus_town_action_fits :: proc(label:cstring) -> bool {
    if label==nil { return false }
    words:=string(label)
    if len(words)<1 || len(words)>45 { return false }
    for c in words { if c<32 || c>126 { return false } }
    return true
}

test_focus_town_action :: proc() {
    g:=new_game()
    absent:=focus_town_action(&g,{.Stall,3})==nil &&
        focus_town_action(&g,{.Gate,0})==nil && focus_town_action(nil,{.NPC,0})==nil
    g.area=.Town
    g.player=STALL_POS[3]+ROUTE_MARKET_FACE_OFFSET
    before:=g
    actual:=target_at(&g,g.player)
    test_require(absent && actual==Target{.Stall,3} &&
        string(focus_town_action(&g,actual))=="Open Harvest Market" &&
        string(focus_town_action(&g,{.Gate,0}))=="Return to Farm",
        "Town Focus previews the real Market panel and Farm gate, only within the Town area")

    stalls:=[5]string{"Open Seed Shop","Open Livestock","Open Tools & Land","Open Harvest Market","Open Recipe Stall"}
    npcs:=[2]string{"Talk to Mira","Talk to Theo"}
    correct,compact:=true,focus_town_action_fits(focus_town_action(&g,{.Gate,0}))
    for expected,i in stalls {
        label:=focus_town_action(&g,{.Stall,i})
        if label==nil || string(label)!=expected { correct=false }
        if !focus_town_action_fits(label) { compact=false }
    }
    for expected,i in npcs {
        label:=focus_town_action(&g,{.NPC,i})
        if label==nil || string(label)!=expected { correct=false }
        if !focus_town_action_fits(label) { compact=false }
    }
    test_require(correct && compact,"Town Focus action text identifies all exact stalls and NPCs in compact ASCII")
    test_require(focus_town_action(&g,{.None,0})==nil && focus_town_action(&g,{.Bed,0})==nil &&
        focus_town_action(&g,{.Gate,1})==nil && focus_town_action(&g,{.Stall,-1})==nil &&
        focus_town_action(&g,{.Stall,len(STALL_POS)})==nil && focus_town_action(&g,{.NPC,-1})==nil &&
        focus_town_action(&g,{.NPC,len(QUEST_NPCS)})==nil,"Town Focus action refuses invalid or irrelevant target IDs")
    test_require(g.panel==before.panel && g.player==before.player && g.npc_selected==before.npc_selected &&
        g.inv==before.inv && g.stash==before.stash && g.coins==before.coins &&
        g.order_claim_day==before.order_claim_day && g.clock==before.clock && g.save_token==before.save_token,
        "Town Focus action text never opens a panel, moves, trades or claims an order")
}

