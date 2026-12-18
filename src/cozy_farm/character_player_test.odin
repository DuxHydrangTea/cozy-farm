package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

// Explicit QA only: optional private atlases are opened and closed on a mounted
// render context. Run the same case with an empty working directory for fallback.
test_player_character :: proc(o:Options) {
    south,flip_s:=player_character_frame(.South,false,0)
    east,flip_e:=player_character_frame(.East,false,0)
    west,flip_w:=player_character_frame(.West,false,0)
    north,flip_n:=player_character_frame(.North,false,0)
    step_a,_:=player_character_frame(.South,true,0)
    step_b,_:=player_character_frame(.South,true,0.16)
    test_require(south.y==0 && east.y==64 && east==west && north.y==128 &&
        !flip_s && !flip_e && flip_w && !flip_n,"character direction matches local atlas and only West is mirrored")
    test_require(step_a.y==192 && step_b.y==step_a.y && step_b.x==64 && step_a.x==0,
        "character walk has distinct frames and stable directional rows")

    init_screen(o,true)
    defer rl.CloseWindow()
    available:=player_character_assets_open()
    defer player_character_assets_close()
    bad:Character_Atlas
    test_require(!character_atlas_open(&bad,PLAYER_CHARACTER_SHEET,1,1) && bad.texture.id==0,
        "missing or wrong-size character atlas fails closed without retaining a texture")
    g:=new_game()
    g.demo_mode=true
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1)}
    before:=s.game.player
    rl.PlayAutomationEvent({type=QA_KEY_DOWN,params={i32(rl.KeyboardKey.RIGHT),0,0,0}})
    qa_tick(&s,0.033)
    test_require(s.game.is_walking && s.game.avatar_dir==.East && s.game.player.x>before.x,
        "the existing real movement input drives the player atlas state")
    rl.PlayAutomationEvent({type=QA_KEY_UP,params={i32(rl.KeyboardKey.RIGHT),0,0,0}})
    s.game.player=before
    s.camera=fit_camera(before,before,1)
    s.game.avatar_dir=.East
    s.game.is_walking=false
    s.elapsed=0
    qa_render_panel(&s,"qa-player-character-idle.png")
    s.game.is_walking=true
    s.elapsed=0.22
    qa_render_panel(&s,"qa-player-character-walk.png")
    s.game.avatar_dir=.West
    qa_render_panel(&s,"qa-player-character-west.png")
    if available {fmt.println("PLAYER_CHARACTER_ASSETS=local")}
    else {fmt.println("PLAYER_CHARACTER_ASSETS=fallback")}
    player_character_assets_close()
    test_require(player_character_body.texture.id==0,"character atlases can be released before the window closes")
    fmt.println("QA_TEST_PASS")
}
