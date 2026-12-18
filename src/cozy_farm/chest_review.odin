package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Chest_Impact :: struct {quest_loss:int,courier_loss:bool,joint_loss:int}
Chest_Review_State :: struct {
    armed:bool,
    item:Item,
    quantity,bag,day:int,
    impact:Chest_Impact,
}

chest_transfer_impact :: proc(g:^Game,item:Item,n:int,deposit:bool)->Chest_Impact {
    if g==nil || !deposit || n<=0 || !has(g,item,n) {return {}}
    impact:=Chest_Impact{quest_loss=chest_quest_loss(g,item,n),courier_loss=chest_courier_loss(g,item,n)}
    // If the regular warning already announces lost readiness, keep its
    // exact explanation. Otherwise warn for losing combined readiness only.
    if impact=={} {
        preview:=g^
        if spend(&preview,item,n) {impact.joint_loss=delivery_change(g,&preview).joint_loss}
    }
    return impact
}
chest_review_matches :: proc(s:^Session,item:Item,n:int,impact:Chest_Impact)->bool {
    armed:=s.chest_review
    return s.game.panel==.Chest && s.chest_deposit && armed.armed && armed.item==item &&
        armed.quantity==n && armed.day==s.game.day && has(&s.game,item,n) &&
        armed.bag==s.game.inv[item] && armed.impact==impact
}
chest_review_request :: proc(s:^Session,item:Item,n:int)->bool {
    g:=&s.game
    if s.game.panel!=.Chest || n<1 || n>storage_transfer_limit(g,item,s.chest_deposit) {
        s.chest_review={}
        return false
    }
    impact:=chest_transfer_impact(g,item,n,s.chest_deposit)
    if impact=={} || chest_review_matches(s,item,n,impact) {
        s.chest_review={}
        return true
    }
    s.chest_review={true,item,n,g.inv[item],g.day,impact}
    return false
}

test_chest_review_ui :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.day=2;g.player=FARM_CHEST_POS
    g.inv[.Wheat_Seed]=0;g.inv[.Wheat]=9
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    qa_press_key(&s,.B)
    s.chest_qty=2
    qa_press_key(&s,.ENTER)
    test_require(s.chest_review.armed && s.chest_review.impact.courier_loss &&
       s.game.inv==g.inv && s.game.stash==g.stash,"risky chest deposit first asks and moves nothing")
    qa_press_key(&s,.Q)
    test_require(!s.chest_review.armed && s.chest_qty==0,"changing amount disarms the exact old intent")
    qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Wheat]==8 && s.game.stash[.Wheat]==1 && !s.chest_review.armed,
        "safe surplus still stores in one action")
    s.chest_qty=2
    qa_press_key(&s,.ENTER)
    test_require(s.chest_review.armed && s.game.inv[.Wheat]==8,"new risky amount requires its own first review")
    qa_press_key(&s,.ENTER)
    test_require(!s.chest_review.armed && s.game.inv[.Wheat]==0 && s.game.stash[.Wheat]==9,
        "deliberate second confirmation stores exact amount")
    qa_press_key(&s,.RIGHT)
    qa_press_key(&s,.ENTER)
    test_require(s.game.inv[.Wheat]==9 && s.game.stash[.Wheat]==0 && profile_entry_status(SAVE_FILE,false)==.Missing,
        "withdrawal remains one action and no save is created")
    test_chest_combined_native()
    fmt.println("QA_TEST_PASS")
}

capture_chest_review :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    g:=new_game();g.demo_mode=true;g.day=2;g.player=FARM_CHEST_POS;g.clock=208
    g.inv[.Wheat_Seed]=0;g.inv[.Wheat]=9
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2.6}
    chest_open(&s);s.chest_qty=2
    qa_render_panel(&s,"qa-chest-warning.png")
    _=chest_review_request(&s,.Wheat,9)
    qa_render_panel(&s,"qa-chest-warning-confirm.png")
    capture_disposition_panels()
}
