package cozy_farm_runtime
import rl "vendor:raylib"

WORLD_W :: f32(1600)
WORLD_H :: f32(1000)
DAY_LENGTH :: f32(600)
DUSK :: f32(480)
DAYS_PER_SEASON :: 7
INV_LIMIT :: 999
PRICE_SCALE :: f32(1)
FARM_START :: rl.Vector2{285, 420}
TOWN_START :: rl.Vector2{225, 510}
GATE_FARM :: rl.Vector2{1450, 510}
GATE_TOWN :: rl.Vector2{145, 510}
BED_POS :: rl.Vector2{250, 300}
PROCESS_POS :: rl.Vector2{1100, 760}
APIARY_POS :: rl.Vector2{1270, 760}
STALL_POS :: [5]rl.Vector2{{420,300},{780,300},{1140,300},{570,700},{1010,700}}
SAVE_FILE :: "cozy-save.json"

night :: proc(clock: f32) -> bool { return clock >= DUSK }
season :: proc(day: int) -> int { return (max(day, 1)-1)/DAYS_PER_SEASON%4 }
plot_capacity :: proc(level: int) -> int { values:=[5]int{6,12,20,28,36}; return values[clamp(level,0,4)] }
PLOT_COLUMNS :: 9
plot_pos :: proc(i: int) -> rl.Vector2 { return {365+f32(i%PLOT_COLUMNS)*67,448+f32(i/PLOT_COLUMNS)*64} }
pen_pos :: proc(beast: Beast) -> rl.Vector2 {
    if beast == .Bee { return APIARY_POS }
    return {485+f32(max(0,int(beast)-1)%4)*210,170}
}


FOUNTAIN_POS :: rl.Vector2{809,417}
GAME_VERSION :: "0.50.0"




WALKING_SPEED :: f32(230)









