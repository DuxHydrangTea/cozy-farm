package cozy_farm

Care_Summary :: struct {
    kind: Beast,
    housed, capacity, ready, hungry, working, unlock_level: int,
    // -1: no paid unfinished ration. 0: legacy paid residue settles next tick.
    next_ready_work: f32,
    can_work_today: bool,
}

care_summary :: proc(g: ^Game, b: Beast) -> (s: Care_Summary) {
    s.next_ready_work = -1
    if b==.None || int(b)<0 || int(b)>=len(BEAST_RULES) do return
    s.kind = b
    s.unlock_level = beast_unlock(b)
    if g.level>=s.unlock_level do s.capacity=beast_capacity(g.level)

    for a in g.animals {
        if a.kind!=b do continue
        s.housed += 1
        if a.progress>=1 {
            s.ready += 1
            continue
        }
        work := a.feed
        if work<=0 {
            // Match update_animals: only a previously paid rounding residue
            // settles without food, on the first positive daylight step.
            if animal_paid_residue(a) {
                work=0
            } else {
                s.hungry += 1
                continue
            }
        }
        s.working += 1
        if s.next_ready_work<0 || work<s.next_ready_work do s.next_ready_work=work
    }
    daylight := DUSK-g.clock
    s.can_work_today = daylight>0 && s.next_ready_work>=0 && s.next_ready_work<=daylight
    return
}

test_animal_care :: proc() {
    g := new_game()
    absent := care_summary(&g,.None)
    invalid := care_summary(&g,Beast(99))
    test_require(absent.kind==.None && absent.housed==0 && absent.capacity==0 &&
        absent.next_ready_work==-1 && !absent.can_work_today &&
        invalid.kind==.None && invalid.next_ready_work==-1,
        "animal care never counts empty or invalid species slots")
    starter, locked := care_summary(&g,.Chicken),care_summary(&g,.Cow)
    test_require(starter.capacity==2 && starter.unlock_level==0 && starter.housed==0 &&
        locked.capacity==0 && locked.unlock_level==2 && locked.housed==0,
        "animal care reports current pen capacity and its unlock requirement")
    g.level=2; g.clock=DUSK-6.75
    g.animals[0]={kind=.Chicken,progress=1}
    g.animals[1]={kind=.Chicken,progress=0.3}
    g.animals[2]={kind=.Chicken,feed=40,progress=0.375}
    g.animals[3]={kind=.Chicken,feed=6.75,progress=0.89}
    g.animals[4]={kind=.Cow,feed=1,progress=0.98}
    g.inv[.Wheat]=3
    keep := g.animals
    s := care_summary(&g,.Chicken)
    test_require(s.housed==4 && s.capacity==4 && s.ready==1 && s.hungry==1 && s.working==2 &&
        s.next_ready_work==6.75 && s.can_work_today,
        "animal care finds earliest real ration for the requested species at inclusive dusk finish")
    g.clock+=0.25
    s=care_summary(&g,.Chicken)
    test_require(!s.can_work_today && s.next_ready_work==6.75 &&
        g.animals==keep && g.inv[.Wheat]==3 && g.clock==DUSK-6.5,
        "animal care forecast carries unfinished work to dawn without spending or advancing")
    g.clock=DUSK
    test_require(!care_summary(&g,.Cow).can_work_today,
        "animal care never forecasts a night completion")
    test_animal_care_residue()
    test_paid_pen_actions()
}

test_paid_pen_actions :: proc() {
    g:=new_game()
    g.level=2; g.clock=DUSK; g.inv[.Wheat]=3
    g.animals[0]={kind=.Cow,progress=0.9999}
    farm_animals(&g,.Cow)
    test_require(g.inv[.Wheat]==3 && g.animals[0].feed==0 && g.animals[0].progress==0.9999,
        "E at night never feeds a cow that already paid for its ration")
    g.animals[1]={kind=.Cow,progress=0.999};g.animals[2]={kind=.Cow}
    plan:=pen_batch_plan(&g,.Cow,.None)
    test_require(plan.action==.Feed && plan.count==2 && plan.costs[.Wheat]==2,
        "batch feeding counts truly hungry cows without charging for legacy paid residue")
    farm_animals(&g,.Cow,.None,true)
    test_require(g.inv[.Wheat]==1 && g.animals[0].feed==0 && g.animals[1].feed>0 && g.animals[2].feed>0,
        "Shift+E spends exactly two rations in a mixed pen")
    advance_day(&g)
    update_animals(&g,0.001)
    test_require(g.animals[0].progress==1 && g.animals[1].progress<1 && g.animals[2].progress<1,
        "legacy paid residue settles in daylight while still-working animals keep progressing")
}

test_animal_care_residue :: proc() {
    g := Game{day=1,level=4,clock=DUSK}
    g.animals[0]={kind=.Bee,progress=0.999}
    g.animals[1]={kind=.Bee,progress=0.9999}
    s := care_summary(&g,.Bee)
    test_require(s.housed==2 && s.hungry==1 && s.working==1 && s.ready==0 &&
        s.next_ready_work==0 && !s.can_work_today,
        "animal care separates a fully paid legacy residue from genuinely hungry stock")
    g.clock=0
    s=care_summary(&g,.Bee)
    test_require(s.can_work_today && s.next_ready_work==0,"animal care legacy ration settles on daylight tick")
    update_animals(&g,0.001)
    s=care_summary(&g,.Bee)
    test_require(s.ready==1 && s.hungry==1 && s.working==0 &&
        s.next_ready_work==-1 && !s.can_work_today,
        "animal care matches actual update and never gives hungry animal a free ration")
}

