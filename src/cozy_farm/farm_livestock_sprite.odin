package cozy_farm_runtime

import "core:math"
import rl "vendor:raylib"

Livestock_Art :: struct {
    path:cstring,
    w,h:i32,
    foot:rl.Vector2,
    scale:f32,
    walk_row,walk_count:int,
    swims:bool,
}
LIVESTOCK_FRAME :: 32
@(rodata) LIVESTOCK_ART := [Beast]Livestock_Art{
    .None={},
    .Chicken={},
    .Duck={"assets/Animals/Duck/Duck_01.png",256,640,{16,24},1.75,1,6,true},
    .Cow={"assets/Animals/Cow/Cow_01.png",256,480,{16,27},1.25,3,8,false},
    .Sheep={"assets/Animals/Sheep/Sheep_01.png",256,480,{16,24},1.5,3,8,false},
    .Bee={},
}
@(private) livestock_atlases:[Beast]Character_Atlas

farm_livestock_assets_open :: proc()->int {
    result:=0
    for art,b in LIVESTOCK_ART {
        if art.path!=nil && character_atlas_open(&livestock_atlases[b],art.path,art.w,art.h) {
            result+=1
        }
    }
    return result
}

farm_livestock_assets_close :: proc() {
    for &atlas in livestock_atlases {character_atlas_close(&atlas)}
}

farm_livestock_asset_ready :: proc(b:Beast)->bool {
    return care_beast_valid(b) && livestock_atlases[b].texture.id!=0
}

farm_livestock_frame :: proc(b:Beast,t:f32,index:int,daylight:bool,shelter:f32)->(src:rl.Rectangle, flip:bool) {
    art:=LIVESTOCK_ART[b]
    swim:=art.swims && shelter<0.55
    moving:=daylight && t>0 && t<1e7 && index>=0 && art.walk_count>0
    row,count:=0,1
    if swim {row=7}
    if moving {
        row,count=art.walk_row,art.walk_count
        if swim {row,count=8,4}
        flip=math.cos(t*0.48+f32(index)*2.39996)>0
    }
    col:=0
    if moving {col=int(t*5+f32(index)*0.65)%count}
    src={f32(col*LIVESTOCK_FRAME),f32(row*LIVESTOCK_FRAME),LIVESTOCK_FRAME,LIVESTOCK_FRAME}
    return
}

art_farm_livestock_sprite :: proc(b:Beast,p:rl.Vector2,t:f32,index:int,daylight:bool,shelter:f32,ready:bool)->bool {
    if !farm_livestock_asset_ready(b) {return false}
    art:=LIVESTOCK_ART[b]
    src,flip:=farm_livestock_frame(b,t,index,daylight,shelter)
    art_shadow(p.x,p.y+3,15)
    if !character_atlas_draw(&livestock_atlases[b],src,p,art.scale,flip,art.foot) {return false}
    if ready {
        art_dot(p.x,p.y-28,4.2,art_deep)
        art_dot(p.x,p.y-28,2.6,art_gold)
    }
    return true
}

test_farm_livestock_duck :: proc() {
    land,_:=farm_livestock_frame(.Duck,0.28,0,true,0.6)
    swim,_:=farm_livestock_frame(.Duck,0.28,0,true,0.1)
    calm,calm_flip:=farm_livestock_frame(.Duck,0,3,true,0)
    night_pose,night_flip:=farm_livestock_frame(.Duck,0.28,0,false,1)
    test_require(land=={32,32,32,32} && swim=={32,256,32,32} &&
        calm=={0,224,32,32} && night_pose=={0,0,32,32} && !night_flip && !calm_flip,
        "Farm R4 duck uses authored walk, swim, reduced-motion and shore poses")
    art:=LIVESTOCK_ART[.Duck]
    test_require(art.w==256 && art.h==640 &&
        max(art.foot.x-8,23-art.foot.x)*art.scale<=18 &&
        (art.foot.y-8)*art.scale<=36 && (24-art.foot.y)*art.scale<=20 &&
        !art_farm_livestock_sprite(.Duck,{},1,0,true,0,false),
        "Farm R4 duck sprite keeps the existing feet and cull bounds and fails cleanly without its private sheet")
}
test_farm_livestock_cow :: proc() {
    pose,_:=farm_livestock_frame(.Cow,0.28,0,true,0)
    still,flip:=farm_livestock_frame(.Cow,0,0,true,0)
    night_pose,_:=farm_livestock_frame(.Cow,0.28,0,false,1)
    art:=LIVESTOCK_ART[.Cow]
    test_require(pose=={32,96,32,32} && still=={0,0,32,32} && night_pose==still && !flip,
        "Farm R4 cow samples its own side walk row and keeps a still idle silhouette")
    test_require(art.w==256 && art.h==480 && !art.swims &&
        max(art.foot.x-4,29-art.foot.x)*art.scale<=18 &&
        (art.foot.y-5)*art.scale<=36 && (27-art.foot.y)*art.scale<=20 &&
        !art_farm_livestock_sprite(.Cow,{},1,0,true,0,false),
        "Farm R4 cow stays in the established art bounds and has an isolated missing-sheet fallback")
}
test_farm_livestock_sheep :: proc() {
    pose,_:=farm_livestock_frame(.Sheep,0.28,0,true,0)
    still,flip:=farm_livestock_frame(.Sheep,0,0,true,0)
    night_pose,_:=farm_livestock_frame(.Sheep,0.28,0,false,1)
    art:=LIVESTOCK_ART[.Sheep]
    test_require(pose=={32,96,32,32} && still=={0,0,32,32} && night_pose==still && !flip,
        "Farm R4 sheep uses its own walk and still rows without importing a cow or duck pose")
    test_require(art.w==256 && art.h==480 && !art.swims &&
        max(art.foot.x-5,25-art.foot.x)*art.scale<=18 &&
        (art.foot.y-7)*art.scale<=36 && (24-art.foot.y)*art.scale<=20 &&
        !art_farm_livestock_sprite(.Sheep,{},1,0,true,0,false) &&
        !farm_livestock_asset_ready(.Chicken),
        "Farm R4 sheep stays inside existing culling and leaves unrelated chicken art and fallback untouched")
}
