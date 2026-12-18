package cozy_farm_runtime

Neighbor_Daypart :: enum {Morning, Afternoon, Evening}

neighbor_daypart :: proc(clock:f32)->Neighbor_Daypart {
    if clock>=DUSK {return .Evening}
    if clock>=DUSK/2 {return .Afternoon}
    return .Morning
}

Neighbor_Greeting :: struct {en:cstring, vi:string}

// Stable at a given clock time, even if the player closes and reopens the panel.
@(rodata) NEIGHBOR_GREETING := [2][Neighbor_Daypart]Neighbor_Greeting{
    {
        .Morning={"The garden is still cool. It's a lovely time to grow something.","Vườn còn mát. Giờ này trồng cây thích lắm."},
        .Afternoon={"Fresh things always taste better from a neighbor.","Rau quả của hàng xóm lúc nào cũng thấy ngon hơn."},
        .Evening={"The pots are quiet now. I hope you had a good day.","Bếp đã yên rồi. Mong bạn có một ngày vui."},
    },
    {
        .Morning={"The animals are up before I am, every single day.","Ngày nào đàn vật nuôi cũng thức trước mình."},
        .Afternoon={"I bring supplies to neighbors across the hollow.","Mình mang đồ tiếp tế cho hàng xóm khắp thung lũng."},
        .Evening={"The pens have settled down. Time to take the long way home.","Đàn vật đã yên. Tối nay mình đi đường vòng về nhà."},
    },
}

neighbor_greeting :: proc(npc:int,clock:f32)->Neighbor_Greeting {
    if npc<0 || npc>=len(NEIGHBOR_GREETING) {return {}}
    return NEIGHBOR_GREETING[npc][neighbor_daypart(clock)]
}

test_neighbor_daypart_greetings :: proc() {
    phases:= [Neighbor_Daypart]f32{.Morning=0,.Afternoon=DUSK/2,.Evening=DUSK}
    for _,npc in QUEST_NPCS {
        for phase in Neighbor_Daypart {
            first:=neighbor_greeting(npc,phases[phase])
            second:=neighbor_greeting(npc,phases[phase]+1)
            test_require(first.en!=nil && len(first.vi)>0 && first==second,
                "both neighbors have stable localized lines in all three dayparts")
        }
    }
    test_require(neighbor_daypart(DUSK/2-0.25)==.Morning &&
        neighbor_daypart(DUSK/2)==.Afternoon &&
        neighbor_daypart(DUSK-0.25)==.Afternoon && neighbor_daypart(DUSK)==.Evening,
        "greetings change at midday and dusk, not early")
    test_require(neighbor_greeting(0,0)!=neighbor_greeting(1,0) &&
        neighbor_greeting(0,0)!=neighbor_greeting(0,DUSK) &&
        neighbor_greeting(-1,0)=={} && neighbor_greeting(2,0)=={},
        "dialogue keeps voices distinct and guards invalid neighbor indices")
    g:=new_game()
    g.area=.Town
    g.clock=DUSK
    npc_open(&g,1)
    before:=g
    _=neighbor_greeting(g.npc_selected,g.clock)
    test_require(g==before && g.guide.quest_slot==quest_default_slot(&g,1),
        "changing greeting leaves quest rows and initial focus untouched")
}
