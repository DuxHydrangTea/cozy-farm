package cozy_farm_runtime

import "core:math"
import "core:testing"
import rl "vendor:raylib"

RAIN_IMPACT_LIMIT :: 6
RAIN_IMPACT_FRAMES :: 7
@(private) rain_impact_atlas:Character_Atlas

rain_impact_assets_open :: proc() {
    _=character_atlas_open(&rain_impact_atlas,"assets/Weather effects/Rain_Drop_Impact.png",112,16)
}

rain_impact_assets_close :: proc() {
    character_atlas_close(&rain_impact_atlas)
}

Rain_Impact :: struct {foot:rl.Vector2,frame:int,alpha:f32,active:bool}

rain_impact_sample :: proc(sky:Weather,elapsed:f32,town:bool,index:int)->Rain_Impact {
    if sky!=.Rain || index<0 || index>=RAIN_IMPACT_LIMIT {return {}}
    // Small fixed clusters on visible ground; all animation is rendering-only.
    farm:=[RAIN_IMPACT_LIMIT]rl.Vector2{{710,542},{746,584},{797,620},{861,535},{900,618},{972,570}}
    village:=[RAIN_IMPACT_LIMIT]rl.Vector2{{663,482},{708,509},{748,551},{848,478},{912,555},{975,523}}
    foot:=village[index] if town else farm[index]
    phase:=f32(index)*0.139+max(0,elapsed)*(0.84+0.05*f32(index))
    phase-=math.floor(phase)
    if phase>=0.68 {return {foot=foot}}
    f:=phase/0.68
    return {foot=foot,frame=min(int(f*RAIN_IMPACT_FRAMES),RAIN_IMPACT_FRAMES-1),alpha=1-0.65*f,active=true}
}

rain_impact_draw :: proc(sky:Weather,elapsed:f32,town,contrast:bool,view:Draw_View) {
    if sky!=.Rain {return}
    for i in 0..<RAIN_IMPACT_LIMIT {
        impact:=rain_impact_sample(sky,elapsed,town,i)
        p:=impact.foot
        if !impact.active || !draw_view_hits(view,p.x-13,p.y-13,p.x+13,p.y+5) {continue}
        if rain_impact_atlas.texture.id!=0 && !contrast {
            rl.DrawTexturePro(rain_impact_atlas.texture,{f32(impact.frame*16),0,16,16},
                {p.x,p.y,24,24},{12,19},0,rl.Fade(rl.WHITE,impact.alpha))
            continue
        }
        wide:=5+f32(impact.frame)
        if contrast {
            rl.DrawEllipse(i32(p.x),i32(p.y),wide+2,4,rl.Fade(SCENERY_HC_INK,impact.alpha))
        }
        ink:=rl.Fade(SCENERY_HC_WHITE if contrast else rl.Color{203,232,225,255},impact.alpha)
        rl.DrawEllipseLines(i32(p.x),i32(p.y),wide,2.5,ink)
        if impact.frame<3 {rl.DrawLineEx({p.x,p.y-2},{p.x-1,p.y-5},1.5,ink)}
    }
}

// root-odin-test: world_ambience_headless_test
world_ambience_headless_test :: proc(t:^testing.T) {
    test_terrain_pond_shore(t)
    test_terrain_pond_ripple(t)
    test_terrain_gate_pavement(t)
    test_terrain_pond_deck(t)
    test_terrain_fountain_art(t)
    test_world_cloud_shadow(t)
    test_world_autumn_wind(t)
    test_farm_gate_forecast_ambience(t)
    test_farm_gate_festival(t)
    test_pond_firefly_ambience(t)
    test_seasonal_flower_ambience(t)
    test_studio_scenic_tip(t)
    for weather_kind in Weather {
        for index in 0..<RAIN_IMPACT_LIMIT {
            a:=rain_impact_sample(weather_kind,0,false,index)
            b:=rain_impact_sample(weather_kind,0,false,index)
            testing.expect(t,a==b)
            if weather_kind!=.Rain {testing.expect(t,!a.active)}
            if a.active {testing.expect(t,a.frame>=0 && a.frame<RAIN_IMPACT_FRAMES)}
        }
    }
    a:=rain_impact_sample(.Rain,0,false,0)
    b:=rain_impact_sample(.Rain,0.37,false,0)
    c:=rain_impact_sample(.Rain,0,true,0)
    testing.expect(t,a.active && b.active && a.frame!=b.frame)
    testing.expect(t,c.active && a.foot!=c.foot)
    testing.expect(t,!rain_impact_sample(.Rain,0,false,RAIN_IMPACT_LIMIT).active)
    testing.expect(t,studio_weather_resolve(1,.Rain)==.Rain && studio_weather_resolve(3,.Clear)==.Clear)
}
