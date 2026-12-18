package cozy_farm_runtime

import "core:math"
import rl "vendor:raylib"

Scenery_Phase :: enum {Dawn, Day, Dusk, Night}
scenery_phase :: proc(clock: f32) -> Scenery_Phase {
    if clock<60 { return .Dawn }
    if clock<405 { return .Day }
    if clock<DUSK { return .Dusk }
    return .Night
}
scenery_phase_name :: proc(clock: f32) -> cstring {
    switch scenery_phase(clock) {
    case .Dawn: return "Dawn"
    case .Day: return "Daylight"
    case .Dusk: return "Dusk"
    case .Night: return "Night"
    }
    return ""
}
scenery_ease :: proc(value: f32) -> f32 {
    v:=clamp(value,0,1)
    return v*v*(3-2*v)
}

// Grade the scene, not the HUD. All changes are derived from the clock,
// with no pulsing/noise, independent of the animation and motion setting.
scenery_daylight :: proc(clock: f32, contrast:=false) {
    w,h:=rl.GetScreenWidth(),rl.GetScreenHeight()
    morning:=1-scenery_ease(clock/64)
    twilight:=scenery_ease((clock-405)/(DUSK-405))
    if morning>0 {
        morning_gold := rl.Color{245,194,115,255}
        // Early light falls from the left; the blend dissolves into midday.
        rl.DrawRectangleGradientH(0,0,w,h,rl.Fade(morning_gold,0.29*morning),rl.Fade(morning_gold,0.03*morning))
    }
    if twilight>0 {
        deep:=(0.32 if contrast else 0.51)*twilight
        rl.DrawRectangleGradientV(0,0,w,h,rl.Fade(art_fog,deep+0.06*twilight),rl.Fade(art_fog,deep-0.025*twilight))
    }
    if clock>405 && clock<DUSK+35 {
        afterglow:=twilight*(1-scenery_ease((clock-(DUSK-22))/57))
        rose:=rl.Color{226,121,89,255}
        rl.DrawRectangleGradientH(0,0,w,h,rl.Fade(rose,0.01*afterglow),rl.Fade(rose,0.23*afterglow))
    }
}
scenery_clock_glyph :: proc(x,y,clock:f32) {
    phase:=scenery_phase(clock)
    switch phase {
    case .Night:
        art_dot(x,y,7,art_cream)
        art_dot(x+3,y-3,5,art_deep)
    case .Day:
        art_dot(x,y,4.8,art_gold)
        for i in 0..<6 {
            a:=f32(i)*1.0472
            dx,dy:=math.cos(a),math.sin(a)
            art_line(x+dx*7,y+dy*7,x+dx*9,y+dy*9,1.1,art_gold)
        }
    case .Dawn,.Dusk:
        tint:=art_gold if phase==.Dawn else rl.Color{238,160,121,255}
        center_y:=y+1 if phase==.Dawn else y+4
        art_dot(x,center_y,5.4,tint)
        art_rect(x-7,y+4,14,6,art_deep)
        art_line(x-8,y+4,x+8,y+4,1.3,tint)
        if phase==.Dawn { art_line(x,y-8,x,y-6,1.3,tint) }
    }
}

scenery_chimney :: proc(x,y,w,h:f32) {
    art_round(x-1,y-2,w+2,h+1,0.22,art_ink)
    art_rect(x,y,w,h,art_clay)
    art_line(x+1,y+5,x+w-2,y+5,1.2,art_umber)
    art_line(x+1,y+10,x+w-2,y+10,1.2,art_umber)
    art_round(x-2,y-3,w+4,4,0.37,art_umber)
}
scenery_farmhouse :: proc(p:rl.Vector2) {
    scenery_chimney(p.x+22,p.y-82,10,19)
    art_round(p.x-14,p.y-11,28,5,0.45,art_path)
    art_round(p.x-11,p.y-6,22,4,0.45,art_dark_path)
    art_dot(p.x-32,p.y-12,3,art_leaf)
    art_dot(p.x+31,p.y-12,3,art_leaf)
}
scenery_workshop :: proc(p:rl.Vector2) {
    scenery_chimney(p.x-31,p.y-91,11,29)
    x,y:=p.x+32,p.y-27
    art_dot(x,y,12,art_ink)
    rl.DrawRing({x,y},7.6,10.2,0,360,22,art_path)
    for i in 0..<4 {
        a:=f32(i)*1.5708+0.22
        art_line(x,y,x+8*math.cos(a),y+8*math.sin(a),2.0,art_path)
    }
    art_dot(x,y,2.9,art_gold)
}
scenery_pen_mark :: proc(x,y:f32,kind:Beast) {
    switch kind {
    case .Chicken:
        art_line(x,y-92,x,y-109,1.8,art_ink)
        art_line(x-7,y-104,x+9,y-104,1.8,art_ink)
        rl.DrawTriangle({x+9,y-108},{x+9,y-100},{x+2,y-104},art_gold)
        art_dot(x-7,y-104,2.1,art_clay)
    case .Duck:
        for side in -1..=1 {
            if side==0 { continue }
            px:=x+f32(side)*50
            for i in 0..<3 {
                sx:=px+f32(i-1)*4
                sy:=y-5+f32(i%2)*4
                art_line(sx,sy+13,sx-1,sy,1.6,art_leaf)
                art_dot(sx-1,sy,2,art_umber)
            }
        }
    case .Cow:
        art_round(x-9,y-71,18,11,0.27,art_ink)
        art_round(x-7,y-69,14,7,0.27,art_gold)
        art_line(x,y-69,x,y-62,1.4,art_umber)
        art_line(x-7,y-65.5,x+7,y-65.5,1.3,art_umber)
    case .Sheep:
        art_round(x-13,y-73,26,15,0.54,art_ink)
        art_dot(x-3,y-66,4.0,art_cream)
        art_dot(x+2,y-67,4.2,art_cream)
        art_dot(x+5,y-64,2.6,art_cream)
        art_dot(x+8,y-65,2.0,art_path)
    case .None,.Bee:
    }
}
scenery_shop_badge :: proc(p:rl.Vector2, index:int) {
    x,y:=p.x,p.y-34
    art_round(x-15,y-11,30,22,0.36,art_deep)
    ink:=art_cream
    switch index {
    case 0:
        art_line(x,y+7,x,y-4,1.7,ink)
        art_dot(x-4,y-2,3.5,ink)
        art_dot(x+4,y-5,3.5,ink)
    case 1:
        art_round(x-7,y-5,14,11,0.55,ink)
        art_dot(x-7,y-6,3,ink)
        art_dot(x+7,y-6,3,ink)
        art_dot(x-2,y+1,1.2,art_deep)
        art_dot(x+2,y+1,1.2,art_deep)
    case 2:
        art_line(x-4,y+7,x+3,y-5,3.4,ink)
        art_round(x-6,y-7,15,5,0.33,ink)
    case 3:
        art_round(x-8,y-1,16,8,0.34,ink)
        art_line(x-6,y-1,x-2,y-7,1.6,ink)
        art_line(x+6,y-1,x+2,y-7,1.6,ink)
        art_line(x,y+1,x,y+6,1.4,art_deep)
    case 4:
        art_round(x-9,y-6,17,13,0.23,ink)
        art_line(x,y-6,x,y+7,1.5,art_deep)
        art_line(x+2,y-2,x+6,y-2,1.1,art_umber)
        art_line(x+2,y+1,x+6,y+1,1.1,art_umber)
    }
}



// High-contrast tokens are opt-in at the call site. Light on ink also
// survives the reduced night grade, and carries meaning without hue.
SCENERY_HC_INK :: rl.Color{14,19,15,255}
SCENERY_HC_WHITE :: rl.Color{255,250,230,255}

scenery_hc_ready :: proc(x,y:f32, ready:bool) {
    if ready {
        art_dot(x,y,7,SCENERY_HC_INK)
        art_line(x-3.5,y,x+3.5,y,2.5,SCENERY_HC_WHITE)
        art_line(x,y-3.5,x,y+3.5,2.5,SCENERY_HC_WHITE)
    } else {
        art_round(x-5,y-5,10,10,0.16,SCENERY_HC_INK)
        art_round(x-2.7,y-2.7,5.4,5.4,0.12,SCENERY_HC_WHITE)
    }
}
scenery_hc_corner :: proc(x,y,dx,dy,size:f32) {
    art_line(x,y,x+dx*size,y,6,SCENERY_HC_INK)
    art_line(x,y,x,y+dy*size,6,SCENERY_HC_INK)
    art_line(x,y,x+dx*size,y,2.7,SCENERY_HC_WHITE)
    art_line(x,y,x,y+dy*size,2.7,SCENERY_HC_WHITE)
}
scenery_hc_target :: proc(p:rl.Vector2,radius:f32,reachable:bool) {
    if reachable {
        for x in -1..=1 {
            if x==0 { continue }
            for y in -1..=1 {
                if y==0 { continue }
                dx,dy:=f32(x),f32(y)
                scenery_hc_corner(p.x+dx*radius,p.y+dy*radius,-dx,-dy,max(6,radius*0.43))
            }
        }
        return
    }
    for i in 0..<4 {
        start:=13+f32(i)*90
        rl.DrawRing(p,radius-4,radius+2,start,start+47,11,SCENERY_HC_INK)
        rl.DrawRing(p,radius-2,radius,start,start+47,11,SCENERY_HC_WHITE)
    }
    x,y:=p.x+radius*0.72,p.y-radius*0.72
    art_dot(x,y,8,SCENERY_HC_INK)
    art_line(x-3.8,y-3.8,x+3.8,y+3.8,2.2,SCENERY_HC_WHITE)
    art_line(x-3.8,y+3.8,x+3.8,y-3.8,2.2,SCENERY_HC_WHITE)
}
scenery_hc_card :: proc(x,y,w,h,roundness:f32) {
    art_round(x,y,w,h,roundness,SCENERY_HC_WHITE)
    art_round(x+2,y+2,w-4,h-4,roundness,SCENERY_HC_INK)
}
