package cozy_farm_runtime

import rl "vendor:raylib"
import "core:strings"

test_controller_farm_matrix :: proc() {
    chest := Session{game=new_game(),chest_filter=.Artisan,chest_index=4,chest_qty=2}
    chest.game.player=FARM_CHEST_POS
    chest_before := chest.game
    qa_chord_frame(&chest,.RIGHT_FACE_RIGHT,.LEFT_TRIGGER_1)
    test_require(chest.game.panel==.Chest && chest.chest_filter==.All && chest.chest_deposit &&
        chest.chest_index==0 && chest.chest_qty==0 && chest.game.inv==chest_before.inv &&
        chest.game.stash==chest_before.stash && chest.game.clock==chest_before.clock,
        "pad-matrix/farm/LB+B opens nearby chest instead of Pause without transferring")

    remote := Session{game=new_game(),pause_index=2}
    remote.game.player=FARM_CHEST_POS+rl.Vector2{FARM_CHEST_RADIUS+1,0}
    remote.game.stash[.Wheat_Seed]=3
    remote_before := remote.game
    qa_chord_frame(&remote,.RIGHT_FACE_RIGHT,.LEFT_TRIGGER_1)
    test_require(remote.game.panel==.None && remote.pause_index==2 &&
        strings.contains(remote.game.notice,"beside the farmhouse") &&
        remote.game.player==remote_before.player &&
        remote.game.clock>=remote_before.clock && remote.game.clock<=remote_before.clock+0.02 &&
        remote.game.inv==remote_before.inv && remote.game.stash==remote_before.stash,
        "pad-matrix/farm/remote LB+B opens neither chest nor Pause and leaves stock intact")

    focus := Session{game=practice_farm_setup()}
    focus_before := focus.game
    reachable := focus_farm_candidates(&focus.game)
    qa_chord_frame(&focus,.RIGHT_FACE_DOWN,.LEFT_TRIGGER_1)
    test_require(reachable.count==2 && focus.focus_active && focus.game.panel==.None &&
        focus.focus_last==(Target{.Plot,PRACTICE_FARM_EMPTY}) &&
        focus.game.plots==focus_before.plots && focus.game.inv==focus_before.inv &&
        focus.game.clock==focus_before.clock,
        "pad-matrix/farm/LB+A selects the near plot in Focus without planting either plot")

    ordinary := Session{game=practice_farm_setup()}
    before := ordinary.game
    qa_chord_frame(&ordinary,.RIGHT_FACE_DOWN,.LEFT_TRIGGER_1)
    opened := ordinary.focus_active
    qa_chord_frame(&ordinary,.RIGHT_FACE_RIGHT)
    // The helper's neutral frame can advance growth after a successful cancel.
    clean_cancel := !ordinary.focus_active && ordinary.game.panel==.None &&
        ordinary.game.plots[PRACTICE_FARM_EMPTY].crop==.None &&
        ordinary.game.plots[PRACTICE_FARM_RIPE].crop==.Wheat && ordinary.game.inv==before.inv
    qa_chord_frame(&ordinary,.RIGHT_FACE_DOWN)
    test_require(opened && clean_cancel && !ordinary.focus_active && ordinary.game.panel==.None &&
        ordinary.game.plots[PRACTICE_FARM_EMPTY].crop==.Wheat &&
        ordinary.game.plots[PRACTICE_FARM_RIPE].crop==.Wheat &&
        ordinary.game.inv[.Wheat_Seed]==before.inv[.Wheat_Seed]-1 &&
        ordinary.game.inv[.Wheat]==before.inv[.Wheat],
        "pad-matrix/farm/plain A plants once after B closes Focus")
}

