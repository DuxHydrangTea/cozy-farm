package cozy_farm_runtime

import rl "vendor:raylib"

PLAYER_CHARACTER_SHEET :: "assets/Player/Player_Base/Player_Base_animations.png"
PLAYER_CHARACTER_CELL :: 64
PLAYER_CHARACTER_W :: 576
PLAYER_CHARACTER_H :: 3584
PLAYER_CHARACTER_SCALE :: f32(2)
PLAYER_CHARACTER_ANCHOR :: rl.Vector2{32,41}

@(rodata) PLAYER_CHARACTER_LAYERS := [5]cstring{
    "assets/Player/Legs/Farmer_Pants/Farmer_Pants_1_Blue.png",
    "assets/Player/Feet/Shoes_1_Brown.png",
    "assets/Player/Chest/OG_Shirt/Shirt_1_Green.png",
    "assets/Player/Hands/Hands_1_Bare.png",
    "assets/Player/Head/Hair_1/Hair_1_Brown.png",
}

@(private) player_character_body:Character_Atlas
@(private) player_character_clothes:[len(PLAYER_CHARACTER_LAYERS)]Character_Atlas

player_character_assets_open :: proc()->bool {
    player_character_assets_close()
    if !character_atlas_open(&player_character_body,PLAYER_CHARACTER_SHEET,PLAYER_CHARACTER_W,PLAYER_CHARACTER_H) {return false}
    for path,i in PLAYER_CHARACTER_LAYERS {
        _=character_atlas_open(&player_character_clothes[i],path,PLAYER_CHARACTER_W,PLAYER_CHARACTER_H)
    }
    // Legs and shirt make a usable dressed avatar. If either is absent, retain
    // the existing farmer rather than unexpectedly drawing an undressed template.
    if player_character_clothes[0].texture.id==0 || player_character_clothes[2].texture.id==0 {
        player_character_assets_close()
        return false
    }
    return true
}

player_character_assets_close :: proc() {
    for &atlas in player_character_clothes {character_atlas_close(&atlas)}
    character_atlas_close(&player_character_body)
}

player_character_direction :: proc(dir:Avatar_Dir)->(row:i32,flip:bool) {
    switch dir {
    case .South: return 0,false
    case .East: return 1,false
    case .West: return 1,true
    case .North: return 2,false
    }
    return 0,false
}

player_character_frame :: proc(dir:Avatar_Dir,walking:bool,elapsed:f32)->(r:rl.Rectangle,flip:bool) {
    row:i32
    row,flip=player_character_direction(dir)
    cadence:=f32(3)
    if walking {row+=3;cadence=9}
    column:=i32(0)
    if elapsed>=0 && elapsed<1e6 {column=i32(elapsed*cadence)%6}
    r={f32(column*PLAYER_CHARACTER_CELL),f32(row*PLAYER_CHARACTER_CELL),PLAYER_CHARACTER_CELL,PLAYER_CHARACTER_CELL}
    return
}

player_character_draw :: proc(g:^Game,elapsed:f32)->bool {
    if player_character_body.texture.id==0 {return false}
    source,flip:=player_character_frame(g.avatar_dir,g.is_walking,elapsed)
    art_shadow(g.player.x,g.player.y+1,16)
    if !character_atlas_draw(&player_character_body,source,g.player,PLAYER_CHARACTER_SCALE,flip,PLAYER_CHARACTER_ANCHOR) {return false}
    for &atlas in player_character_clothes {
        _=character_atlas_draw(&atlas,source,g.player,PLAYER_CHARACTER_SCALE,flip,PLAYER_CHARACTER_ANCHOR)
    }
    return true
}
