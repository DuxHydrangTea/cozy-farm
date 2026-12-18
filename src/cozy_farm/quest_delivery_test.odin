package cozy_farm_runtime

import rl "vendor:raylib"
import "core:strings"

test_quest_delivery_projection :: proc() {
    g:=new_game()
    g.day=28; g.area=.Town
    npc_update(&g,0)
    preview:=g.quests.records[0][0]
    test_require(quest_offer_deadline(&g,preview)==29 && g.quests.records[0][0]==preview,
        "offered delivery previews the real next-day deadline across a season change")
    test_require(quest_accept(&g,0,0) && g.quests.records[0][0].deadline==29 &&
        quest_accept(&g,0,1),"quest acceptance uses exactly the previewed date once")
    q:=g.quests.records[0][0]
    g.inv[q.item]=q.qty-1
    quest_action(&g,0,0)
    test_require(quest_delivery_status(&g,q)==.Bag_Short && strings.contains(g.notice,"missing goods") &&
        g.inv[q.item]==q.qty-1 && g.quests.records[0][0].status==.Active,
        "delivery UI and action reject insufficient inventory without spending it")
    g.inv[q.item]=q.qty
    g.coins=Q_COINS_MAX-q.reward+1
    quest_action(&g,0,0)
    before:=g
    quest_action(&g,-1,0)
    quest_action(&g,900,0)
    test_require(quest_delivery_status(&g,q)==.Pouch_Full && strings.contains(g.notice,"coin pouch") &&
        !quest_deliver(&g,0,0) && g.inv==before.inv && g.coins==before.coins && g.quests==before.quests &&
        quest_ready_neighbor(&g)==.None,
        "one coin over cap disables UI readiness, never mutates order or inventory, and invalid NPC is safe")
    g.coins-=1
    test_require(quest_delivery_status(&g,q)==.Ready && quest_ready_neighbor(&g)==.Mira &&
        quest_deliver(&g,0,0) && g.coins==Q_COINS_MAX && g.inv[q.item]==0,
        "reward filling the pouch exactly is allowed and points to the proper NPC")
    g.day=30
    quest_action(&g,0,1)
    test_require(quest_delivery_status(&g,g.quests.records[0][1])==.Expired &&
        strings.contains(g.notice,"deadline has passed"),"overdue retained request gives a deadline explanation")
    g.day=29;g.coins=100;g.inv[.Wheat]=9;g.inv[.Pumpkin]=9
    g.quests.records[0][0]={status=.Active,item=.Wheat,qty=2,reward=20,deadline=30}
    g.quests.records[0][1]={status=.Active,item=.Pumpkin,qty=3,reward=20,deadline=29}
    npc_open(&g,0)
    test_require(g.guide.quest_slot==1 && g.guide.keyboard &&
        g.quests.records[0][0].status==.Active && g.inv[.Pumpkin]==9,
        "conversation focuses the most urgent deliverable order without acting on it")
    g.inv[.Pumpkin]=0
    npc_open(&g,0)
    test_require(g.guide.quest_slot==0,"conversation defaults to an actionable order before a blocked earlier deadline")
}

test_quest_conversation_one_frame :: proc() {
    g:=new_game()
    g.area=.Town;g.day=28;g.demo_mode=true;g.inv[.Wheat]=9
    npc_update(&g,0)
    npc_open(&g,0)
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    row:=quest_button_rect(quest_panel_rect(false),0)
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(row.x+12),i32(row.y+12),0,0}})
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.ENTER),0,0,0}})
    rl.PlayAutomationEvent({type=QA_MOUSE_DOWN,params={0,0,0,0}})
    qa_tick(&s,0.017)
    test_require(s.game.quests.records[0][0].status==.Active && s.game.inv==g.inv && s.game.coins==g.coins,
        "NPC Enter and mouse in one real frame accept but cannot immediately deliver")
    rl.PlayAutomationEvent({type=QA_MOUSE_UP,params={0,0,0,0}})
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.ENTER),0,0,0}})
    qa_tick(&s,0.017)

    pad_mock=true;pad_enabled=true
    defer {pad_mock=false;pad_frame={}}
    second:=quest_button_rect(quest_panel_rect(false),1)
    rl.PlayAutomationEvent({type=QA_MOUSE_POS,params={i32(second.x+12),i32(second.y+12),0,0}})
    rl.PlayAutomationEvent({type=QA_MOUSE_DOWN,params={0,0,0,0}})
    pad_frame={connected=true};pad_frame.pressed[.RIGHT_FACE_DOWN]=true
    old:=s.game
    qa_tick(&s,0.017)
    q:=old.quests.records[0][0]
    test_require(s.game.quests.records[0][0].status==.Complete && s.game.quests.records[0][1].status==.Offered &&
        s.game.inv[q.item]==old.inv[q.item]-q.qty && s.game.coins==old.coins+q.reward,
        "NPC pad Confirm and mouse in one real frame deliver one slot only")
    rl.PlayAutomationEvent({type=QA_MOUSE_UP,params={0,0,0,0}})
    pad_frame={}
    qa_tick(&s,0.017)
}

capture_quest_delivery_edges :: proc() {
    g:=new_game();g.area=.Town;g.day=28;g.demo_mode=true;g.player=FOUNTAIN_POS
    npc_update(&g,0)
    _=quest_accept(&g,0,0)
    q:=g.quests.records[0][0]
    g.coins=Q_COINS_MAX-q.reward+1
    g.inv[q.item]=q.qty
    npc_open(&g,0)
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_render_panel(&s,"qa-quest-wallet.png")
    s.game.coins=Q_COINS_MAX-q.reward
    qa_render_panel(&s,"qa-quest-wallet-exact.png")
    s.game.inv[q.item]=q.qty-1
    qa_render_panel(&s,"qa-quest-stock.png")
}
