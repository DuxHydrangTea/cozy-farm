package cozy_farm_runtime

import "core:strings"

pantry_shared_feed_fixture :: proc()->(g:Game) {
    g=new_game();g.day=2;g.level=2;g.inv={};g.stash={}
    g.animals[0]={kind=.Chicken};g.animals[1]={kind=.Cow}
    g.inv[.Wheat]=1
    return
}

pantry_late_amend_fixture :: proc()->(g:Game) {
    g=new_game();g.day=LAST_PLAYABLE_DAY;g.level=3;g.clock=DUSK-70
    g.inv={};g.stash={}
    g.inv[.Wheat_Seed]=1;g.inv[.Sunflower_Seed]=1;g.inv[.Egg]=1;g.inv[.Fertilizer]=1
    return
}

test_pantry_shared_inputs :: proc() {
    g:=pantry_shared_feed_fixture()
    before:=g
    p:=pantry_plan(&g,.Cheese)
    test_require(p.capacity.feed.need==2 && p.capacity.feed.fit==1 &&
        p.ingredients[0].feed_fit+p.ingredients[1].feed_fit==1 &&
        g==before,"One Wheat cannot feed both needed Cheese species and no ration is spent")
    g.inv[.Berry]=1;before=g;p=pantry_plan(&g,.Cheese)
    test_require(p.capacity.feed.fit==2 && p.ingredients[0].feed_example==.Wheat &&
        p.ingredients[1].feed_example==.Berry && g==before,
        "Exact feed matching reuses alternatives while preserving the Cow's only viable ration")
    flipped:=[3]Pantry_Ingredient{p.ingredients[1],p.ingredients[0],{}}
    reversed:=pantry_feed_budget(&g,&flipped)
    test_require(reversed.fit==2 && flipped[0].feed_example==.Berry && flipped[1].feed_example==.Wheat,
        "Hen-first tentative Wheat is moved to Berry so the Cow gets Wheat")
    g.inv[.Berry]=0
    g.quests.records[0][0]=chest_quest_loss_fixture(.Wheat,2,g.day)
    before=g;p=pantry_plan(&g,.Cheese)
    test_require(p.capacity.feed.fit==0 && p.capacity.feed.held_for_orders==1 &&
        p.capacity.feed.held_for_recipe==0 && g==before,
        "A partial accepted Wheat order due today still protects its only ration")
    g.quests.records[0][0]=chest_quest_loss_fixture(.Wheat,2,g.day+1)
    test_require(pantry_plan(&g,.Cheese).capacity.feed.fit==1,
        "The planner does not label stock held for a future-order deadline")
    g.quests={};g.inv[.Wheat]=2;before=g;p=pantry_plan(&g,.Bread)
    test_require(p.capacity.feed.fit==0 && p.capacity.feed.held_for_recipe==2 &&
        p.capacity.feed.held_for_orders==0 && p.ingredients[0].held==2 && g==before,
        "Bread's two Wheat stay reserved for Bread without reducing the visible bag amount")
    g.inv[.Wheat]=3;g.quests.records[0][0]=chest_quest_loss_fixture(.Wheat,1,g.day)
    p=pantry_plan(&g,.Bread)
    test_require(p.capacity.feed.held_for_orders==1 && p.capacity.feed.held_for_recipe==2 &&
        p.capacity.feed.fit==0,"Order/recipe budgets neither overlap nor release a reserved unit")
    g.inv[.Wheat]=4
    test_require(pantry_plan(&g,.Bread).capacity.feed.fit==1,
        "Adding a genuinely surplus ration restores the forecast")

    g=pantry_late_amend_fixture();before=g
    p=pantry_plan(&g,.Sunflower_Crunch)
    test_require(p.capacity.amend_need==2 && p.capacity.amend_fit==1 &&
        p.ingredients[0].source==.Sow_With_Fertilizer && p.ingredients[2].source==.Sow_With_Fertilizer &&
        p.capacity.plot_free>=2 && g==before,
        "Two fertilizer-only harvests share one input sack near the final dusk")
    last_copy:=pantry_ingredient_copy(p.ingredients[0],true)
    test_require(last_copy.eta_day!=nil && last_copy.eta!=nil &&
        strings.contains(string(last_copy.eta_day),"1000000") &&
        vi_width(string(last_copy.eta_day),12)<=148 && vi_width(string(last_copy.eta),12)<=148,
        "The final date and forecast farm clock stay within their separate compact rails")
    g.inv[.Fertilizer]=2
    test_require(pantry_plan(&g,.Sunflower_Crunch).capacity.amend_fit==2,
        "Two fertilizer sacks permit both late amendment candidates")
    g.inv[.Fertilizer]=0
    p=pantry_plan(&g,.Sunflower_Crunch)
    test_require(p.capacity.amend_need==2 && p.capacity.amend_fit==0 && p.ingredients[0].source==.Too_Late &&
        strings.contains(pantry_shared_inputs_copy(p.capacity,false),"0/2"),
        "With no fertilizer the planner can still explain why both late harvests are unavailable")

    g=pantry_shared_feed_fixture();g.day=LAST_PLAYABLE_DAY;g.clock=DUSK-40
    g.animals[0].progress=0.5;g.inv[.Wheat]=3
    before=g;p=pantry_plan(&g,.Bread)
    expected:=g.animals[0];reserve_ration(&expected)
    test_require(expected.feed==32 && p.ingredients[1].source==.Feed &&
        p.capacity.feed.fit==1 && g==before,
        "A real 32-second half ration can complete before final dusk, without promised future time")
    g.animals[0].progress=0
    p=pantry_plan(&g,.Bread)
    test_require(p.ingredients[1].source==.Too_Late && p.capacity.feed.need==0,
        "Unstarted final-day animal cannot finish when full ration exceeds daylight")

    g.animals[1]={kind=.Chicken,progress=0.5}
    _,first,_:=animal_activity(&g,.Chicken)
    before=g
    p=pantry_plan(&g,.Bread)
    test_require(first==&g.animals[0] && p.capacity.feed.need==1 && p.capacity.feed.fit==0 &&
        p.ingredients[1].source==.Find_Feed && g==before,
        "One spare Wheat cannot reach a half-progress Hen behind an unstarted hungry Hen")
    g.inv[.Wheat]=4
    before=g
    p=pantry_plan(&g,.Bread)
    test_require(p.capacity.feed.fit==1 && p.capacity.feed.earlier_rations==1 &&
        p.ingredients[1].feed_fit==1 && p.ingredients[1].source==.Feed && g==before,
        "Two spare Wheat fund the leading ration and the reachable Hen with no stock or animal change")
}

field_prep_mark_fixture :: proc()->(g:Game,d:Field_Draft,p:Field_Prep) {
    g=new_game();g.inv={};g.stash={};g.coins=20;g.demo_mode=true
    g.inv[.Wheat_Seed]=2;g.inv[.Fertilizer]=1
    for i in 0..<plot_capacity(g.level)-2 {g.plots[i]={crop=.Wheat,growth=0.2}}
    d={focus=.Wheat};d.plots[.Wheat]=2;d.fertilized[.Wheat]=1
    _=field_prep_keep(&g,&d,&p)
    return
}

test_field_prep_progress :: proc() {
    g,d,p:=field_prep_mark_fixture()
    g.plots[plot_capacity(g.level)-2]={crop=.Wheat,growth=0.2};g.inv[.Wheat_Seed]=1
    before:=g
    original:=p.plan
    unmarked:=field_prep_copy_view(&g,&p)
    test_require(unmarked.done==0 && unmarked.over==1 && unmarked.rows[.Wheat].buy==1 && g==before,
        "Existing and newly planted crops are never guessed to be completed plan items")
    test_require(field_prep_mark(&g,&p,.Wheat,false,1) && !field_prep_mark(&g,&p,.Wheat,false,1),
        "One explicit plain mark accounts for at most the planned plain row")
    marked:=field_prep_copy_view(&g,&p)
    test_require(!marked.blocked && marked.done==1 && marked.rows[.Wheat].left==1 &&
        marked.rows[.Wheat].buy==0 && marked.fertilizer==1 && p.plan==original && g==before && d.plots[.Wheat]==2,
        "Only the unmarked plot draws from the current bag and free tiles without losing fertilizer")
    test_require(field_prep_mark(&g,&p,.Wheat,true,1) && field_prep_copy_view(&g,&p).fertilizer==0 &&
        field_prep_mark(&g,&p,.Wheat,true,-1) && p.done_amended[.Wheat]==0 && g==before,
        "Amended progress and undo are separately bounded and never consume fertilizer")
    g.day+=1;before=g
    expired:=p
    test_require(!field_prep_mark(&g,&p,.Wheat,false,-1) && field_prep_copy_view(&g,&p).phase==.Past && p==expired,
        "An expired list can't be marked and never silently rolls its date")
    d={focus=.Berry};d.plots[.Berry]=1
    old:=field_draft_snapshot(d)
    copy_ok:=field_prep_new_draft(&g,&p,&d)
    current:=field_draft_view(&g,&d)
    test_require(copy_ok && d.plots[.Wheat]==2 && d.fertilized[.Wheat]==1 && current.day==g.day &&
        current.legal_over==1 && !d.tomorrow && p==expired && before==g,
        "Expired template copies original counts into a fresh, revalidated draft only")
    field_draft_undo(&d)
    test_require(field_draft_snapshot(d)==old && p==expired && before==g,
        "New scratch draft retains Undo without modifying the archived list")

    g=new_game();g.inv={};g.stash={};g.coins=0;g.plots={}
    d={focus=.Wheat};d.plots[.Wheat]=2
    _=field_prep_keep(&g,&d,&p)
    before=g
    rescue:=field_prep_copy_view(&g,&p)
    test_require(rescue.recovery==1 && rescue.rows[.Wheat].recovery==1 &&
        rescue.rows[.Wheat].buy==1 && rescue.today_cost==seed_price(.Wheat_Seed) &&
        rescue.basket_units==0 && g==before,"Community Wheat replaces exactly one paid quote, and is never granted here")
    g.plots[0]={crop=.Wheat,growth=0.25}
    test_require(field_prep_copy_view(&g,&p).recovery==0,"A planted plot removes ordinary recovery eligibility")
    g.plots={};g.day=LAST_PLAYABLE_DAY;g.clock=DUSK
    _=field_prep_keep(&g,&d,&p)
    test_require(field_prep_copy_view(&g,&p).recovery==0,
        "Recovery is not offered when the Wheat could not mature on any playable day")
}
