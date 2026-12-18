package cozy_farm_runtime
import "core:fmt"

test_progress_conflict :: proc() {
    path:="qa-sequential-conflict.json"
    game_a,game_b:=new_game(),new_game()
    stamp_a,stamp_b: Progress_Stamp
    test_require(load_progress_guarded(&game_a,path,&stamp_a)==.Missing,"conflict test requires empty isolated fixture path")
    test_require(load_progress_guarded(&game_b,path,&stamp_b)==.Missing,"both sessions see missing save")
    game_a.coins=103
    game_b.coins=304
    test_require(save_progress_guarded(&game_a,path,&stamp_a)==.OK,"first session writes the initial save")
    test_require(save_progress_guarded(&game_b,path,&stamp_b)==.Protected,"second session cannot overwrite newly created primary")
    test_require(load_progress_guarded(&game_b,path,&stamp_b)==.OK && game_b.coins==103,"reload gets exact first session state")
    game_b.coins=212
    test_require(save_progress_guarded(&game_b,path,&stamp_b)==.OK,"updated second session creates next revision")
    test_require(save_progress_guarded(&game_a,path,&stamp_a)==.Protected,"stale loaded session cannot overwrite newer revision")
    test_require(load_progress_guarded(&game_a,path,&stamp_a)==.OK && game_a.coins==212,"newer save survived both conflicts")
    test_require(save_progress_guarded(&game_a,path,&stamp_a)==.OK,"byte-identical save is safe and leaves revision intact")
    test_require(load_backup(&game_a,path)==.OK && game_a.coins==103,"older valid backup is still readable")
    fmt.println("QA_TEST_PASS")
}
