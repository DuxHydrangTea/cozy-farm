package cozy_farm_runtime

import rl "vendor:raylib"

// Reviewed Cute Fantasy local outline sheet. Never embed or ship the image.
ITEM_ICON_SHEET :: "assets/Icons/Outline/Food_Icons_Outline.png"
ITEM_ICON_SIDE :: f32(16)
ITEM_ICON_TEXT_GAP :: f32(22)
@(private) item_icon_atlas:Character_Atlas

item_icon_assets_open :: proc()->bool {
    return character_atlas_open(&item_icon_atlas,ITEM_ICON_SHEET,128,192)
}

item_icon_assets_close :: proc() {
    character_atlas_close(&item_icon_atlas)
}

item_icon_rect :: proc(item:Item)->(rl.Rectangle,bool) {
    x,y:f32
    #partial switch item {
    case .Wheat:          x,y=0,48
    case .Wheat_Seed:     x,y=16,48
    case .Berry:          x,y=0,176
    case .Berry_Seed:     x,y=16,176
    case .Melon:          x,y=96,112 // seed-studded watermelon slice, never a seed packet
    case .Pumpkin:        x,y=0,96
    case .Pumpkin_Seed:   x,y=16,96
    case .Sunflower:      x,y=0,128
    case .Sunflower_Seed: x,y=16,128
    case .Egg:            x,y=96,16
    case .Milk:           x,y=112,144
    case .Cheese:         x,y=96,128
    case: return {},false
    }
    return {x,y,ITEM_ICON_SIDE,ITEM_ICON_SIDE},true
}

// Integer placement and one source texel per screen pixel, without tint.
item_icon_draw :: proc(item:Item,x,y:f32)->bool {
    source,ok:=item_icon_rect(item)
    if !ok || !draw_view_finite(x) || !draw_view_finite(y) {return false}
    return character_atlas_draw(&item_icon_atlas,source,{f32(i32(x)),f32(i32(y))},1,false,{0,0})
}

// Text retains its current rail unless both its full label and the icon fit.
item_icon_caption_offset :: proc(item:Item,x,y:f32,width,available:i32)->f32 {
    if width<0 || available-width<i32(ITEM_ICON_TEXT_GAP) {return 0}
    return ITEM_ICON_TEXT_GAP if item_icon_draw(item,x,y) else 0
}
