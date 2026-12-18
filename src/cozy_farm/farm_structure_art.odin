package cozy_farm_runtime

import "core:fmt"
import "core:os"
import "core:testing"
import rl "vendor:raylib"

Farm_Structure_Art :: enum {House,Workshop,Chest,Coop,Barn,Hive,Sheep_Shelter,Chimney_Smoke,Anvil}
Farm_Structure_Sprite :: struct {
    path:cstring,
    width,height:i32,
    source:rl.Rectangle,
    foot:rl.Vector2,
    scale,y_offset:f32,
}

@(rodata) FARM_STRUCTURE_ART := [Farm_Structure_Art]Farm_Structure_Sprite{
    .House={"assets/Buildings/Buildings/Houses/Wood/House_1_Wood_Base_Red.png",96,128,
        {13,1,70,114},{35,113},1.1,-8},
    .Workshop={"assets/Buildings/Buildings/Unique_Buildings/Blacksmith_House/Blacksmith_House_Red.png",160,128,
        {13,1,137,121},{68.5,120},0.60,-8},
    .Chest={"assets/Buildings/House_Decor/Chest_Anim.png",96,16,
        {0,0,16,16},{8,15},2,7},
    .Coop={"assets/Buildings/Buildings/Unique_Buildings/Coop/Coop_Base_Red.png",240,128,
        {173,9,54,106},{27,106},0.86,-8},
    .Barn={"assets/Buildings/Buildings/Unique_Buildings/Barn/Barn_Base_Blue.png",128,144,
        {13,14,102,117},{51,117},0.78,-8},
    .Hive={"assets/Animals/Bee/Bee_Hive.png",16,16,
        {3,1,11,14},{5.5,14},2.8,-11},
    .Sheep_Shelter={"assets/Buildings/Buildings/Unique_Buildings/Shed/Shed_Green_Blue.png",96,112,
        {13,6,70,93},{35,93},1,-8},
    .Chimney_Smoke={"assets/Buildings/House_Decor/Chimney_smoke_Anim.png",160,32,
        {0,0,32,32},{16,20},0.9,0},
    .Anvil={"assets/Buildings/House_Decor/Anvil_Anim.png",128,16,
        {0,0,16,16},{8,8},1.25,0},
}
@(private) farm_structure_atlases:[Farm_Structure_Art]Character_Atlas

farm_structure_assets_open :: proc()->int {
    count:=0
    for meta,kind in FARM_STRUCTURE_ART {
        if character_atlas_open(&farm_structure_atlases[kind],meta.path,meta.width,meta.height) {count+=1}
    }
    return count
}

farm_structure_assets_qa_open :: proc(requested:bool) {
    if !requested {return}
    count:=farm_structure_assets_open()
    fmt.println(fmt.tprintf("QA_FARM_STRUCTURE_ASSETS=%d/%d",count,len(FARM_STRUCTURE_ART)))
    if count!=len(FARM_STRUCTURE_ART) {os.exit(1)}
}

farm_structure_assets_close :: proc() {
    for &atlas in farm_structure_atlases {character_atlas_close(&atlas)}
}

farm_structure_bounds :: proc(kind:Farm_Structure_Art,p:rl.Vector2)->rl.Rectangle {
    s:=FARM_STRUCTURE_ART[kind]
    return {p.x-s.foot.x*s.scale,p.y+s.y_offset-s.foot.y*s.scale,
            s.source.width*s.scale,s.source.height*s.scale}
}

farm_structure_draw :: proc(kind:Farm_Structure_Art,p:rl.Vector2,contrast:bool,view:Draw_View,frame:=i32(0))->bool {
    atlas:=&farm_structure_atlases[kind]
    if contrast || atlas.texture.id==0 {return false}
    s:=FARM_STRUCTURE_ART[kind]
    r:=farm_structure_bounds(kind,p)
    if !draw_view_hits(view,r.x,r.y,r.x+r.width,r.y+r.height) {return true}
    frame_source:=s.source
    if kind==.Chimney_Smoke {frame_source.x+=f32(clamp(frame,0,4))*frame_source.width}
    return character_atlas_draw(atlas,frame_source,p+{0,s.y_offset},s.scale,anchor=s.foot)
}

farm_structure_frame_valid :: proc(s:Farm_Structure_Sprite)->bool {
    r:=s.source
    return r.x>=0 && r.y>=0 && r.width>0 && r.height>0 && s.scale>0 &&
        r.x+r.width<=f32(s.width) && r.y+r.height<=f32(s.height) &&
        s.foot.x>=0 && s.foot.x<=r.width && s.foot.y>=0 && s.foot.y<=r.height
}

// root-odin-test: farm_structure_art_headless_test
farm_structure_art_headless_test :: proc(t:^testing.T) {
    for meta in FARM_STRUCTURE_ART {testing.expect(t,farm_structure_frame_valid(meta))}
    test_farm_workshop_sprite_access(t)
    test_farm_chest_sprite_access(t)
    test_farm_coop_sprite_access(t)
    test_farm_barn_sprite_access(t)
    test_farm_hive_sprite_access(t)
    test_sheep_shelter_access(t)
    test_farmhouse_chimney_smoke(t)
    test_workshop_anvil(t)
    p:=BED_POS
    r:=farm_structure_bounds(.House,p)
    testing.expect(t,r.x>=p.x-40 && r.x+r.width<=p.x+40 &&
        abs(r.y+r.height-(p.y-8+1.1))<0.001)
    testing.expect(t,!farm_structure_draw(.House,p,true,{}) &&
        !farm_structure_draw(.House,p,false,{}))
    g:=new_game()
    g.demo_mode=true
    g.player=p+{0,35}
    testing.expect(t,target_at(&g,g.player).kind==.Bed)
    testing.expect(t,world_blocks(.Farm,g.player,p+{0,-29}) && !world_blocks(.Farm,g.player,p+{0,12}))
    g.clock=DUSK-1
    _=interact(&g,{kind=.Bed})
    testing.expect(t,g.panel==.None && g.day==1)
    g.clock=DUSK
    _=interact(&g,{kind=.Bed})
    testing.expect(t,g.panel==.Sleep_Check || g.day==2)
}

test_farm_workshop_sprite_access :: proc(t:^testing.T) {
    p:=PROCESS_POS
    rect:=farm_structure_bounds(.Workshop,p)
    testing.expect(t,rect.x>=p.x-42 && rect.x+rect.width<=p.x+42 &&
        rect.y+rect.height<p.y && !farm_structure_draw(.Workshop,p,true,{}))
    g:=new_game()
    g.demo_mode=true
    g.player=p+{0,36}
    route:=walk_route_find(.Farm,FARM_START,p)
    testing.expect(t,route.found && target_at(&g,g.player).kind==.Process &&
        world_blocks(.Farm,g.player,p+{0,-25}))
    _=interact(&g,{kind=.Process})
    testing.expect(t,g.panel==.Processor && g.player==p+{0,36})
}

test_farm_chest_sprite_access :: proc(t:^testing.T) {
    p:=FARM_CHEST_POS
    rect:=farm_structure_bounds(.Chest,p)
    testing.expect(t,FARM_STRUCTURE_ART[.Chest].source=={0,0,16,16} &&
        rect=={p.x-16,p.y-23,32,32} && !farm_structure_draw(.Chest,p,true,{}))
    g:=new_game()
    g.player=p+{FARM_CHEST_RADIUS,0}
    testing.expect(t,farm_chest_near(&g))
    g.player.x+=0.1
    testing.expect(t,!farm_chest_near(&g))
    g.player=p
    g.stash[.Wheat]=2
    before:=g
    testing.expect(t,farm_chest_near(&g) && walk_route_open(.Farm,p) &&
        walk_route_segment_clear(.Farm,BED_POS+{0,12},p) && g==before)
    g.area=.Town
    testing.expect(t,!farm_chest_near(&g))
}

farm_pen_structure_draw :: proc(kind:Beast,p:rl.Vector2,contrast:bool,view:Draw_View)->bool {
    if kind==.Chicken {return farm_structure_draw(.Coop,p,contrast,view)}
    if kind==.Cow {return farm_structure_draw(.Barn,p,contrast,view)}
    if kind==.Sheep {return farm_structure_draw(.Sheep_Shelter,p,contrast,view)}
    return false
}

test_farm_coop_sprite_access :: proc(t:^testing.T) {
    p:=pen_pos(.Chicken)
    r:=farm_structure_bounds(.Coop,p)
    testing.expect(t,FARM_STRUCTURE_ART[.Coop].source=={173,9,54,106} &&
        r.x>=p.x-40 && r.x+r.width<=p.x+40 && abs(r.y+r.height-p.y+8)<0.001)
    g:=new_game()
    g.demo_mode=true
    g.player=p+{0,66}
    target:=target_at(&g,g.player)
    testing.expect(t,beast_unlock(.Chicken)==0 && g.level==0 && target=={.Pen,int(Beast.Chicken)})
    testing.expect(t,!world_blocks(.Farm,p+{0,71},p+{0,35}) && !farm_pen_structure_draw(.Chicken,p,true,{}))
    farm_animals(&g,.Chicken,.None)
    testing.expect(t,beast_count(&g,.Chicken)==0 && g.inv[.Egg]==0)
    g.animals[0]={kind=.Chicken,progress=1}
    testing.expect(t,farm_world_pen_readiness(&g)[.Chicken].cue==.Ready)
    farm_animals(&g,.Chicken,.None)
    testing.expect(t,g.inv[.Egg]==1 && g.animals[0].progress==0 && g.player==p+{0,66})
    g.inv[.Wheat]=1
    farm_animals(&g,.Chicken,.Wheat)
    testing.expect(t,g.inv[.Wheat]==0 && g.animals[0].feed>0)
}

test_farm_barn_sprite_access :: proc(t:^testing.T) {
    p:=pen_pos(.Cow)
    r:=farm_structure_bounds(.Barn,p)
    testing.expect(t,FARM_STRUCTURE_ART[.Barn].source=={13,14,102,117} &&
        r.x>=p.x-40 && r.x+r.width<=p.x+40 && abs(r.y+r.height-p.y+8)<0.001)
    g:=new_game()
    g.demo_mode=true
    g.level=beast_unlock(.Cow)-1
    g.player=p+{0,66}
    testing.expect(t,target_at(&g,g.player)=={.Pen,int(Beast.Cow)} &&
        !farm_pen_structure_draw(.Cow,p,true,{}) && walk_route_find(.Farm,FARM_START,p).found)
    farm_animals(&g,.Cow,.None)
    testing.expect(t,g.inv[.Milk]==0 && beast_count(&g,.Cow)==0)
    g.level=beast_unlock(.Cow)
    g.animals[0]={kind=.Cow,progress=1}
    testing.expect(t,farm_world_pen_readiness(&g)[.Cow].cue==.Ready)
    farm_animals(&g,.Cow,.None)
    testing.expect(t,g.inv[.Milk]==1 && g.animals[0].progress==0 && g.player==p+{0,66})
}

test_farm_hive_sprite_access :: proc(t:^testing.T) {
    p:=APIARY_POS
    r:=farm_structure_bounds(.Hive,p)
    testing.expect(t,FARM_STRUCTURE_ART[.Hive].source=={3,1,11,14} &&
        r.x>=p.x-23 && r.x+r.width<=p.x+23 && abs(r.y+r.height-p.y+11)<0.001)
    g:=new_game()
    g.demo_mode=true
    g.level=beast_unlock(.Bee)-1
    g.player=p+{0,35}
    testing.expect(t,pen_pos(.Bee)==p && target_at(&g,g.player)=={.Pen,int(Beast.Bee)} &&
        !farm_structure_draw(.Hive,p,true,{}) && walk_route_find(.Farm,FARM_START,p).found)
    farm_animals(&g,.Bee,.None)
    testing.expect(t,g.inv[.Honey]==0 && beast_count(&g,.Bee)==0)
    g.level=beast_unlock(.Bee)
    g.animals[0]={kind=.Bee,progress=1}
    testing.expect(t,farm_world_pen_readiness(&g)[.Bee].cue==.Ready)
    farm_animals(&g,.Bee,.None)
    testing.expect(t,g.inv[.Honey]==1 && g.animals[0].progress==0 && g.player==p+{0,35})
}

test_sheep_shelter_access :: proc(t:^testing.T) {
    p:=pen_pos(.Sheep)
    testing.expect(t,FARM_STRUCTURE_ART[.Sheep_Shelter].source=={13,6,70,93} &&
        farm_structure_bounds(.Sheep_Shelter,p)=={p.x-35,p.y-101,70,93})
    testing.expect(t,!farm_pen_structure_draw(.Sheep,p,true,{}) &&
        !farm_pen_structure_draw(.Sheep,p,false,{}) &&
        walk_route_find(.Farm,FARM_START,p).found)
    g:=new_game()
    g.demo_mode=true
    g.player=p+{0,66}
    g.level=beast_unlock(.Sheep)-1
    testing.expect(t,g.level==2 && target_at(&g,g.player)=={.Pen,int(Beast.Sheep)})
    farm_animals(&g,.Sheep,.None)
    testing.expect(t,g.inv[.Wool]==0)
    g.level=beast_unlock(.Sheep)
    g.animals[0]={kind=.Sheep,progress=1}
    farm_animals(&g,.Sheep,.None)
    testing.expect(t,g.level==3 && g.inv[.Wool]==1 && g.animals[0].progress==0 &&
        g.player==p+{0,66})
}
