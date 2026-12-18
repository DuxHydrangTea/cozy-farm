package cozy_farm_runtime

import "core:math"
import "core:testing"
import rl "vendor:raylib"

AUTUMN_WIND_FRAMES :: 14
AUTUMN_WIND_SITES :: 3
Autumn_Wind_Gust :: struct {source:rl.Rectangle,point:rl.Vector2,opacity:f32,active:bool}

autumn_wind_sample :: proc(area:Area,day:int,sky:Weather,elapsed:f32,index:int)->Autumn_Wind_Gust {
    // Runtime/Studio already pass 0 for reduced motion: no gust is shown.
    if season(day)!=2 || sky!=.Cloudy || !(elapsed>0) || math.is_inf(elapsed) ||
       index<0 || index>=AUTUMN_WIND_SITES {return {}}
    farm:=[AUTUMN_WIND_SITES]rl.Vector2{{320,368},{905,395},{1330,454}}
    village:=[AUTUMN_WIND_SITES]rl.Vector2{{465,484},{780,542},{1115,481}}
    base:=village[index] if area==.Town else farm[index]
    t:=min(elapsed,1.0e6)
    phase:=t*0.38+f32(index)*0.29
    phase-=math.floor(phase)
    if phase>=0.58 {return {}}
    unit:=phase/0.58
    frame:=min(i32(unit*AUTUMN_WIND_FRAMES),AUTUMN_WIND_FRAMES-1)
    rect,ok:=terrain_tile_source_rect({frame,0},224,16)
    return {source=rect,point=base+{unit*32,-unit*4},opacity=0.42+0.32*math.sin(unit*3.14159),active=ok}
}

autumn_wind_in_view :: proc(gust:Autumn_Wind_Gust,view:Draw_View)->bool {
    p:=gust.point
    return gust.active && draw_view_hits(view,p.x-24,p.y-24,p.x+24,p.y+24)
}

world_autumn_wind_draw :: proc(area:Area,day:int,sky:Weather,elapsed:f32,contrast:bool,view:Draw_View) {
    if season(day)!=2 || sky!=.Cloudy || !(elapsed>0) {return}
    texture:=terrain_ground_texture(.Autumn_Wind)
    for i in 0..<AUTUMN_WIND_SITES {
        gust:=autumn_wind_sample(area,day,sky,elapsed,i)
        if !autumn_wind_in_view(gust,view) {continue}
        p:=gust.point
        if texture.id!=0 && !contrast {
            rl.DrawTexturePro(texture,gust.source,{p.x,p.y,48,48},{24,24},0,rl.Fade(rl.WHITE,gust.opacity))
            continue
        }
        ink:=rl.Fade(SCENERY_HC_WHITE if contrast else art_cream,gust.opacity)
        if contrast {
            art_line(p.x-12,p.y+1,p.x+5,p.y-2,3,SCENERY_HC_INK)
            art_line(p.x+5,p.y-2,p.x+12,p.y-2,3,SCENERY_HC_INK)
        }
        art_line(p.x-12,p.y+1,p.x+5,p.y-2,1.6,ink)
        art_line(p.x+5,p.y-2,p.x+12,p.y-2,1.6,ink)
        art_line(p.x-6,p.y+6,p.x+1,p.y+5,1.2,ink)
    }
}

test_world_autumn_wind :: proc(t:^testing.T) {
    for day in 1..=(4*DAYS_PER_SEASON) {
        for sky in Weather {
            a:=autumn_wind_sample(.Farm,day,sky,0.5,0)
            testing.expect(t,a.active==(season(day)==2 && sky==.Cloudy))
            testing.expect(t,!autumn_wind_sample(.Farm,day,sky,0,0).active)
        }
    }
    a:=autumn_wind_sample(.Farm,16,.Cloudy,0.5,0)
    b:=autumn_wind_sample(.Farm,16,.Cloudy,1.05,0)
    c:=autumn_wind_sample(.Town,16,.Cloudy,0.5,0)
    testing.expect(t,a.active && b.active && c.active &&
        a.source!=b.source && a.point!=b.point && a.point!=c.point)
    testing.expect(t,a.source.width==16 && a.source.height==16 && a.opacity<=0.74 &&
        a.source.x>=0 && a.source.x<224 && b.source.x<224)
    p:=a.point
    testing.expect(t,autumn_wind_in_view(a,{left=p.x-26,top=p.y-6,right=p.x-18,bottom=p.y+4,valid=true}))
    y:=p.y+24+DRAW_VIEW_GUARD+1
    testing.expect(t,!autumn_wind_in_view(a,{left=p.x,top=y,right=p.x+30,bottom=y+10,valid=true}))
    testing.expect(t,!rain_impact_sample(.Cloudy,0.5,false,0).active &&
        !pond_fireflies_active(.Farm,16,DUSK,.Cloudy))
}

// Native QA samples a controlled gust directly, so a frame at the end of
// its normal fade does not produce a false negative in a panorama.
autumn_wind_qa_pixels :: proc(target:rl.RenderTexture2D,sky:Weather,elapsed:f32,view:Draw_View)->int {
    rl.BeginTextureMode(target)
    rl.ClearBackground(rl.BLACK)
    rl.BeginMode2D({offset={48,48},target={330,367},zoom=1})
    world_autumn_wind_draw(.Farm,16,sky,elapsed,false,view)
    rl.EndMode2D()
    rl.EndTextureMode()
    frame:=rl.LoadImageFromTexture(target.texture)
    if frame.data==nil {return -1}
    defer rl.UnloadImage(frame)
    count:=0
    for y in i32(0)..<96 {
        for x in i32(0)..<96 {
            if rl.GetImageColor(frame,x,y).r>0 {count+=1}
        }
    }
    return count
}

test_autumn_wind_draw_pixels :: proc() {
    texture:=rl.LoadRenderTexture(96,96)
    test_require(texture.id!=0,"wind QA gets an isolated render target")
    defer rl.UnloadRenderTexture(texture)
    view:=Draw_View{left=282,top=319,right=378,bottom=415,valid=true}
    active:=autumn_wind_qa_pixels(texture,.Cloudy,0.75,view)
    test_require(active>0 && active==autumn_wind_qa_pixels(texture,.Cloudy,0.75,{}),
        "an autumn gust visibly renders with and without viewport culling")
    test_require(autumn_wind_qa_pixels(texture,.Cloudy,0,view)==0 &&
        autumn_wind_qa_pixels(texture,.Rain,0.75,view)==0,
        "reduced motion and rain suppress autumn gust pixels")
}
