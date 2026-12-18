package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

SEASONAL_FLOWER_SHEET :: 160
@(private) seasonal_flower_atlas:Character_Atlas

seasonal_flowers_assets_open :: proc() {
    _=character_atlas_open(&seasonal_flower_atlas,"assets/Outdoor decoration/Flowers.png",SEASONAL_FLOWER_SHEET,SEASONAL_FLOWER_SHEET)
}

seasonal_flowers_assets_close :: proc() {
    character_atlas_close(&seasonal_flower_atlas)
}

Seasonal_Flower :: struct {foot:rl.Vector2,source:rl.Rectangle,bloom:bool,tint:rl.Color}
SEASONAL_FLOWER_SITES :: 6

seasonal_flower_sample :: proc(area:Area,day,index:int)->Seasonal_Flower {
    farm:=[SEASONAL_FLOWER_SITES]rl.Vector2{{176,440},{208,424},{240,440},{1264,432},{1296,432},{1328,448}}
    town:=[SEASONAL_FLOWER_SITES]rl.Vector2{{400,584},{432,572},{464,584},{1136,656},{1168,656},{1200,672}}
    i:=clamp(index,0,SEASONAL_FLOWER_SITES-1)
    p:=town[i] if area==.Town else farm[i]
    if season(day)==3 {return {foot=p,tint={149,132,110,255}}}
    climates:=[3]rl.Color{{231,165,181,255},{249,205,117,255},{219,146,102,255}}
    rows:=[3]i32{0,2,4}
    col:=[3]i32{1,3,4}
    tag:=season(day)
    rect,ok:=terrain_tile_source_rect({(col[tag]+i32(i%2))%5,rows[tag]},SEASONAL_FLOWER_SHEET,SEASONAL_FLOWER_SHEET)
    return {foot=p,source=rect,bloom=ok,tint=climates[tag]}
}

seasonal_flower_visible :: proc(f:Seasonal_Flower,view:Draw_View)->bool {
    p:=f.foot
    return draw_view_hits(view,p.x-16,p.y-29,p.x+16,p.y+4)
}

seasonal_flowers_draw :: proc(area:Area,day:int,contrast:bool,view:Draw_View) {
    for i in 0..<SEASONAL_FLOWER_SITES {
        flower:=seasonal_flower_sample(area,day,i)
        if !seasonal_flower_visible(flower,view) {continue}
        p:=flower.foot
        if !flower.bloom {
            stem:=flower.tint
            if contrast {stem=SCENERY_HC_WHITE}
            art_line(p.x-1,p.y,p.x-2,p.y-5,1.3,stem)
            art_line(p.x+1,p.y,p.x+4,p.y-4,1.2,stem)
            continue
        }
        if !contrast && character_atlas_draw(&seasonal_flower_atlas,flower.source,p,2,anchor={7.5,14}) {
            continue
        }
        stem:=art_leaf if !contrast else SCENERY_HC_INK
        head:=flower.tint if !contrast else SCENERY_HC_WHITE
        art_line(p.x,p.y,p.x+1,p.y-10,2.5,stem)
        art_line(p.x,p.y-3,p.x-4,p.y-5,2,stem)
        art_dot(p.x+1,p.y-10,4.7,stem)
        art_dot(p.x+1,p.y-10,3.3,head)
        art_dot(p.x+1,p.y-10,1.1,art_gold)
    }
}

test_seasonal_flower_ambience :: proc(t:^testing.T) {
    for area in Area {
        for i in 0..<SEASONAL_FLOWER_SITES {
            a:=seasonal_flower_sample(area,1,i)
            b:=seasonal_flower_sample(area,8,i)
            c:=seasonal_flower_sample(area,15,i)
            d:=seasonal_flower_sample(area,22,i)
            p:=a.foot
            testing.expect(t,a.bloom && b.bloom && c.bloom && !d.bloom &&
                a.source.width==16 && a.source.height==16 && a.source.y<b.source.y && b.source.y<c.source.y)
            testing.expect(t,p==b.foot && p==c.foot && p==d.foot &&
                p.x>36 && p.x<WORLD_W-36 && p.y>36 && p.y<WORLD_H-36)
            g:=new_game()
            g.area=area
            g.player=p
            testing.expect(t,target_at(&g,p).kind==.None && !world_blocks(area,p+{0,-32},p))
            testing.expect(t,seasonal_flower_visible(a,{left=p.x-1,top=p.y-26,right=p.x+2,bottom=p.y-24,valid=true}))
            testing.expect(t,!seasonal_flower_visible(a,{left=p.x+DRAW_VIEW_GUARD+18,top=p.y,right=p.x+95,bottom=p.y+36,valid=true}))
        }
    }
}
