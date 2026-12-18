package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

practice_icon_valid :: proc(size:f32,index:int) -> bool {
    return size>=12 && size<=512 && index>=0 && index<PRACTICE_ROWS
}

practice_art_seedling :: proc(x,y,s:f32,ink,fill,accent:rl.Color) {
    stroke:=max(1.3,s*0.064)
    art_round(x-0.23*s,y+0.075*s,0.46*s,0.18*s,0.3,ink)
    art_round(x-0.19*s,y+0.113*s,0.38*s,0.116*s,0.29,accent)
    art_line(x,y+0.11*s,x,y-0.235*s,stroke,ink)
    art_round(x-0.24*s,y-0.17*s,0.22*s,0.13*s,0.78,ink)
    art_round(x-0.211*s,y-0.145*s,0.16*s,0.079*s,0.8,fill)
    art_round(x+0.014*s,y-0.251*s,0.235*s,0.137*s,0.78,ink)
    art_round(x+0.050*s,y-0.219*s,0.162*s,0.078*s,0.8,fill)
}

practice_art_basket :: proc(x,y,s:f32,ink,accent:rl.Color) {
    radius:=s*0.209
    stroke:=max(1.25,s*0.058)
    rl.DrawRing({x,y-0.043*s},max(0,radius-stroke),radius,180,360,24,ink)
    art_round(x-0.300*s,y-0.081*s,0.600*s,0.338*s,0.22,ink)
    art_round(x-0.258*s,y-0.031*s,0.516*s,0.23*s,0.20,accent)
    for n in -1..=1 {
        bx:=x+f32(n)*0.132*s
        art_line(bx,y-0.015*s,bx,y+0.196*s,max(1.06,s*0.033),ink)
    }
    art_line(x-0.242*s,y+0.094*s,x+0.242*s,y+0.094*s,max(1.06,s*0.033),ink)
}

practice_art_night :: proc(x,y,s:f32,ink,paper,accent:rl.Color) {
    // Crescent plus a low headboard makes the rest practice distinct from time.
    art_dot(x+0.174*s,y-0.180*s,0.146*s,ink)
    art_dot(x+0.223*s,y-0.217*s,0.107*s,paper)
    art_round(x-0.30*s,y-0.052*s,0.075*s,0.31*s,0.25,ink)
    art_round(x-0.258*s,y+0.038*s,0.546*s,0.176*s,0.22,ink)
    art_round(x-0.21*s,y+0.076*s,0.144*s,0.08*s,0.44,paper)
    art_round(x-0.034*s,y+0.075*s,0.268*s,0.083*s,0.3,accent)
    art_round(x+0.225*s,y+0.13*s,0.063*s,0.128*s,0.22,ink)
}

practice_art_hen :: proc(x,y,s:f32,ink,fill,accent:rl.Color) {
    art_dot(x-0.122*s,y+0.085*s,0.195*s,ink)
    art_dot(x-0.118*s,y+0.081*s,0.150*s,fill)
    art_dot(x+0.090*s,y-0.086*s,0.140*s,ink)
    art_dot(x+0.093*s,y-0.086*s,0.096*s,fill)
    art_dot(x+0.055*s,y-0.221*s,0.041*s,ink)
    art_dot(x+0.111*s,y-0.221*s,0.045*s,ink)
    art_dot(x+0.118*s,y-0.102*s,max(0.9,s*0.025),ink)
    rl.DrawTriangle({x+0.188*s,y-0.115*s},{x+0.185*s,y-0.010*s},{x+0.307*s,y-0.062*s},ink)
    art_dot(x+0.223*s,y+0.167*s,max(0.9,s*0.026),accent)
    art_dot(x+0.304*s,y+0.220*s,max(0.9,s*0.030),ink)
    art_dot(x+0.174*s,y+0.263*s,max(0.9,s*0.026),ink)
}

practice_icon :: proc(x,y,size:f32,index:int,contrast:=false) {
    if !practice_icon_valid(size,index) {return}
    ink,paper:=art_deep,art_cream
    fill,accent:=art_leaf,art_gold
    if contrast {
        ink,paper=SCENERY_HC_INK,SCENERY_HC_WHITE
        fill,accent=SCENERY_HC_WHITE,SCENERY_HC_WHITE
    }
    half:=size/2
    edge:=max(1.1,size*0.044)
    art_round(x-half,y-half,size,size,0.39,ink)
    art_round(x-half+edge,y-half+edge,size-2*edge,size-2*edge,0.36,paper)
    switch index {
    case 0: practice_art_seedling(x,y,size,ink,fill,accent)
    case 1: practice_art_basket(x,y,size,ink,accent)
    case 2: practice_art_night(x,y,size,ink,paper,accent)
    case 3: practice_art_hen(x,y,size,ink,fill,accent)
    case 4: practice_art_chat(x,y,size,ink,accent)
    }
}

// root-odin-test: practice_icon_headless_test
practice_icon_headless_test :: proc(t:^testing.T) {
    for i in 0..<PRACTICE_ROWS {testing.expect(t,practice_icon_valid(44,i),"all practice icons accept the board slot")}
    testing.expect(t,!practice_icon_valid(44,-1) && !practice_icon_valid(44,PRACTICE_ROWS) &&
                     !practice_icon_valid(0,0) && !practice_icon_valid(transmute(f32)u32(0x7fc00000),0),
                     "unknown icon and invalid sizes draw nothing")
}

