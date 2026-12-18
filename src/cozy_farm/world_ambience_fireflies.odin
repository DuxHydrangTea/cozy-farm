package cozy_farm_runtime

import "core:math"
import "core:testing"
import rl "vendor:raylib"

FIRE_FLY_COUNT :: 5
Firefly_Glow :: struct {point:rl.Vector2,alpha:f32}

pond_fireflies_active :: proc(area:Area,day:int,light:f32,sky:Weather)->bool {
    return area==.Farm && season(day)==1 && night(light) && sky==.Clear
}

pond_firefly :: proc(index:int,elapsed:f32)->Firefly_Glow {
    bank:=[FIRE_FLY_COUNT]rl.Vector2{{-76,15},{-53,41},{30,36},{58,14},{72,-18}}
    i:=clamp(index,0,FIRE_FLY_COUNT-1)
    t:=max(0,elapsed)
    s:=f32(i)*1.72
    wiggle:=rl.Vector2{math.sin(t*0.58+s)*4,math.cos(t*0.49+s)*3}
    // Kept continuously visible at low amplitude instead of blinking.
    alpha:=0.68+math.sin(t*0.83+s)*0.13
    return {pen_pos(.Duck)+bank[i]+wiggle,alpha}
}

pond_firefly_visible :: proc(q:Firefly_Glow,view:Draw_View)->bool {
    p:=q.point
    return draw_view_hits(view,p.x-7,p.y-7,p.x+7,p.y+7)
}

pond_firefly_draw :: proc(area:Area,day:int,light:f32,sky:Weather,elapsed:f32,contrast:bool,view:Draw_View) {
    if !pond_fireflies_active(area,day,light,sky) {return}
    for i in 0..<FIRE_FLY_COUNT {
        q:=pond_firefly(i,elapsed)
        if !pond_firefly_visible(q,view) {continue}
        p:=q.point
        if contrast {
            art_dot(p.x,p.y,4,SCENERY_HC_INK)
            art_dot(p.x,p.y,2.2,SCENERY_HC_WHITE)
        } else {
            rl.DrawCircleGradient(i32(p.x),i32(p.y),6,rl.Fade(art_gold,q.alpha*0.66),rl.Fade(art_gold,0))
            art_dot(p.x,p.y,1.55,rl.Fade(art_cream,q.alpha))
        }
    }
}

test_pond_firefly_ambience :: proc(t:^testing.T) {
    for area in Area {
        for day in 1..=(4*DAYS_PER_SEASON) {
            for sky in Weather {
                testing.expect(t,!pond_fireflies_active(area,day,DUSK-0.01,sky))
                testing.expect(t,pond_fireflies_active(area,day,DUSK,sky)==
                    (area==.Farm && day>DAYS_PER_SEASON && day<=2*DAYS_PER_SEASON && sky==.Clear))
            }
        }
    }
    for i in 0..<FIRE_FLY_COUNT {
        a:=pond_firefly(i,0)
        unchanged:=pond_firefly(i,0)
        animated:=pond_firefly(i,1.25)
        p:=a.point
        testing.expect(t,a==unchanged && a!=animated)
        testing.expect(t,a.alpha>0.50 && a.alpha<0.85 &&
            distance_sq(p,pen_pos(.Duck))<90*90)
        testing.expect(t,pond_firefly_visible(a,{left=p.x+5,top=p.y-1,right=p.x+6,bottom=p.y+1,valid=true}))
        testing.expect(t,!pond_firefly_visible(a,{left=p.x+DRAW_VIEW_GUARD+8,top=p.y+8,right=p.x+DRAW_VIEW_GUARD+32,bottom=p.y+36,valid=true}))
    }
}
