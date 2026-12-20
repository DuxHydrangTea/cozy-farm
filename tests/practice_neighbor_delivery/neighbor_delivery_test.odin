package r23_practice_neighbor_delivery_tests

import "core:fmt"
import "core:strings"
import "core:testing"
import farm "../../src/cozy_farm"

@(test)
sample_stock_and_one_optional_reward :: proc(t:^testing.T) {
    g:=farm.practice_neighbors_setup()
    q:=g.quests.records[0][0]
    testing.expect(t,g.demo_mode && q.status==.Offered && q.qty>0 && g.inv[q.item]==q.qty &&
        g.save_profile=="" && g.save_token=={})
    raw:=farm.new_game()
    snapshot:=g
    s:=farm.Session{game=g,practice_enabled=true,practice={active=true,scene=.Neighbors}}
    farm.npc_open(&s.game,0)
    farm.quest_action(&s.game,0,0)
    testing.expect(t,s.game.quests.records[0][0].status==.Active && s.game.inv==snapshot.inv &&
        s.game.coins==snapshot.coins && !s.practice.neighbor_complete)
    farm.quest_close_panel(&s.game)
    farm.practice_neighbor_finish(&s,.NPC)
    testing.expect(t,s.practice.neighbor_complete && s.game.notice==farm.PRACTICE_NEIGHBOR_COMPLETE_EN &&
        s.game.coins==snapshot.coins && s.game.inv[q.item]==q.qty)
    farm.npc_open(&s.game,0)
    farm.quest_action(&s.game,0,0)
    expected:=snapshot.inv;expected[q.item]-=q.qty
    after:=s.game
    farm.quest_action(&s.game,0,0)
    testing.expect(t,s.game.quests.records[0][0].status==.Complete && s.game.inv==expected &&
        s.game.stash==snapshot.stash && s.game.coins==snapshot.coins+q.reward && s.game==after &&
        s.game.save_profile=="" && s.game.save_token=={} && raw==farm.new_game())
    farm.practice_launch(&s,.Neighbors)
    testing.expect(t,!s.practice.neighbor_complete && s.game.quests==snapshot.quests &&
        s.game.inv==snapshot.inv && s.game.coins==snapshot.coins)
}

@(test)
normal_blockers_and_localized_training_prompts :: proc(t:^testing.T) {
    g:=farm.practice_neighbors_setup()
    q:=g.quests.records[0][0]
    en,vi:=farm.practice_neighbor_panel_copy(&g)
    testing.expect(t,strings.contains(string(en),"stop after accepting") && strings.contains(vi,"có thể dừng"))
    farm.quest_action(&g,0,0)
    check:=proc(g:^farm.Game,en_word,vi_word:string,t:^testing.T) {
        e,v:=farm.practice_neighbor_panel_copy(g)
        testing.expect(t,strings.contains(string(e),en_word) && strings.contains(v,vi_word) &&
            farm.vi_supported(v) && farm.vi_width(v,16)<=690)
    }
    check(&g,"Optional", "Tùy chọn",t)
    g.inv[q.item]-=1
    check(&g,"bring 1 more","thêm 1",t)
    before:=g
    farm.quest_action(&g,0,0)
    testing.expect(t,g.inv==before.inv && g.coins==before.coins && g.quests==before.quests)
    g.inv[q.item]+=1
    g.coins=farm.Q_COINS_MAX-q.reward+1
    check(&g,"room for 1 more","thêm 1 xu",t)
    g.coins-=1
    farm.quest_action(&g,0,0)
    check(&g,fmt.tprintf("%d demo coins",q.reward),fmt.tprintf("%d xu trong Demo",q.reward),t)
    testing.expect(t,g.coins==farm.Q_COINS_MAX && g.inv[q.item]==0)
    fresh:=farm.practice_neighbors_setup();farm.quest_action(&fresh,0,0);fresh.day+=2
    check(&fresh,"expired","quá hạn",t)
}

@(test)
same_visit_receipt_and_live_game_isolation :: proc(t:^testing.T) {
    g:=farm.practice_neighbors_setup();g.vi_ui=true
    s:=farm.Session{game=g,practice_enabled=true,practice={active=true,scene=.Neighbors}}
    q:=g.quests.records[0][0]
    farm.npc_open(&s.game,0)
    farm.quest_action(&s.game,0,0)
    farm.quest_action(&s.game,0,0)
    farm.quest_close_panel(&s.game)
    farm.practice_neighbor_finish(&s,.NPC)
    _,received:=farm.practice_neighbor_panel_copy(&s.game)
    testing.expect(t,s.practice.neighbor_complete && s.game.notice==farm.PRACTICE_NEIGHBOR_DELIVERED_VI &&
        strings.contains(received,fmt.tprintf("%d xu",q.reward)))
    live:=farm.Session{game=farm.new_game(),practice={active=true,scene=.Neighbors},practice_enabled=true}
    live.game.quests.records[0][0]={status=.Complete,item=q.item,qty=q.qty,reward=q.reward,closed_day=live.game.day}
    saved:=live
    farm.practice_neighbor_finish(&live,.NPC)
    farm.practice_launch(&live,.Neighbors)
    testing.expect(t,live==saved && !farm.practice_neighbor_active(&live))
}
