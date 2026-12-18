package cozy_farm_runtime
import rl "vendor:raylib"
import "core:fmt"
import "core:math"

walkthrough_to :: proc(s:^Session,p:rl.Vector2) -> bool {
    for _ in 0..<220 {
        delta:=p-s.game.player
        d:=math.sqrt(delta.x*delta.x+delta.y*delta.y)
        if d<7 {
            pad_frame={connected=true}
            return true
        }
        // Drive the normal game input path, slowing as we approach the marker.
        pad_frame={connected=true,stick=delta/d*min(1,max(0.35,d/22))}
        qa_tick(s,0.075)
    }
    pad_frame={connected=true}
    return false
}
walkthrough_fade :: proc(s:^Session) {
    pad_frame={connected=true}
    for _ in 0..<12 {qa_tick(s,0.055)}
}
walkthrough_trade_batch :: proc(s:^Session) {
    pad_frame={connected=true}
    pad_frame.down[.RIGHT_TRIGGER_2]=true
    qa_tick(s,0.02) // The batch quote must be presented before A.
    pad_frame.pressed[.RIGHT_FACE_DOWN]=true
    pad_frame.down[.RIGHT_FACE_DOWN]=true
    qa_tick(s,0.02)
    pad_frame.pressed[.RIGHT_FACE_DOWN]=false
    for _ in 0..<3 {qa_tick(s,0.02)}
    pad_frame={connected=true}
    qa_tick(s,0.02)
}
test_starter_walkthrough :: proc(o:Options) {
    init_screen(o,true)
    defer rl.CloseWindow()
    pad_enabled=true
    pad_mock=true
    defer {pad_mock=false;pad_frame={}}
    g:=new_game()
    g.demo_mode=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=2}
    pad_frame={connected=true}
    qa_tick(&s,0.017)
    test_require(s.game.player==FARM_START && s.game.coins==24,"walkthrough starts at the ordinary farm spawn and budget")
    mock_button(&s,.RIGHT_TRIGGER_1)
    test_require(selected_item(&s.game)==.Wheat_Seed,"walkthrough equips wheat at the start")
    test_require(walkthrough_to(&s,plot_pos(0)),"move from farmhouse path into starter field without teleporting")
    mock_button(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.plots[0].crop==.Wheat && s.game.inv[.Wheat_Seed]==5,"first sow consumes exactly one starter seed")
    for i in 1..<6 {
        test_require(walkthrough_to(&s,plot_pos(i)),"walk to each starter plot")
        mock_button(&s,.RIGHT_FACE_DOWN)
    }
    test_require(s.game.inv[.Wheat_Seed]==0,"all six starter plots were sown using normal input")
    // Skip only the waiting time; planting, harvesting and movement still use native input.
    world_step(&s.game,86)
    for i in 0..<6 {
        test_require(walkthrough_to(&s,plot_pos(i)),"walk back through the ripe starter row")
        mock_button(&s,.RIGHT_FACE_DOWN)
    }
    test_require(s.game.inv[.Wheat]==6 && s.game.plots[0].crop==.None,"six plants harvest into six wheat")
    test_require(walkthrough_to(&s,GATE_FARM),"walk across Farm to the visible town gate")
    mock_button(&s,.RIGHT_FACE_DOWN)
    test_require(s.fade>0,"farm gate uses a real fade transition")
    walkthrough_fade(&s)
    test_require(s.game.area==.Town,"gate moves the session to Shop Town")
    market:=STALL_POS[3]
    test_require(walkthrough_to(&s,market+rl.Vector2{-70,34}),"navigate around the real back and side of the market stall")
    test_require(walkthrough_to(&s,market+rl.Vector2{0,28}),"walk from town arrival to the accessible front of the counter")
    mock_button(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.panel==.Market,"ordinary confirm opens the market")
    quote:=sell_price(&s.game,.Wheat);before:=s.game.coins
    mock_button(&s,.LEFT_FACE_DOWN)
    walkthrough_trade_batch(&s)
    test_require(s.game.inv[.Wheat]==1 && s.game.coins==before+5*quote,"market sells one batch of five, preserving feed")
    qa_write_png("qa-walkthrough-market.png")
    mock_button(&s,.RIGHT_FACE_RIGHT)
    test_require(s.game.panel==.None,"B closes the market to resume town walking")
    test_require(walkthrough_to(&s,STALL_POS[0]+rl.Vector2{0,30}),"cross the plaza to the accessible front of the seed stand")
    mock_button(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.panel==.Seeds,"normal input opens seed stand after selling")
    before=s.game.coins
    mock_button(&s,.LEFT_FACE_DOWN)
    walkthrough_trade_batch(&s)
    test_require(s.game.inv[.Wheat_Seed]==5 && s.game.coins==before-5*seed_price(.Wheat_Seed),"reinvest harvest income in one exact seed batch")
    mock_button(&s,.RIGHT_FACE_RIGHT)
    test_require(walkthrough_to(&s,GATE_TOWN),"walk through town to the return gate")
    mock_button(&s,.RIGHT_FACE_DOWN)
    walkthrough_fade(&s)
    test_require(s.game.area==.Farm && s.game.inv[.Wheat]==1,"return to farm with feed and newly purchased seeds")
    test_require(walkthrough_to(&s,BED_POS),"walk back across the farm to bed")
    world_step(&s.game,max(0,DUSK-s.game.clock)+1)
    mock_button(&s,.RIGHT_FACE_DOWN)
    test_require(s.game.day==2 && s.game.panel==.None,"first quiet night rests into the next game day")
    qa_write_png("qa-walkthrough-dawn.png")
    fmt.println("QA_TEST_PASS")
}

