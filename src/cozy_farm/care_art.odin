package cozy_farm_runtime

import rl "vendor:raylib"

// Centered in a size-square. Each state has an independent silhouette;
// palette differences are redundant and disappear in high contrast.
care_status_icon :: proc(x,y,size:f32,state:Care_Icon,contrast:=false) {
    if !(size>=10 && size<=512) {return}
    ink:=art_deep
    skin:=art_cream
    switch state {
    case .Empty: skin={220,211,187,255}
    case .Locked: skin={184,180,161,255}
    case .Hungry: skin={240,186,91,255}
    case .Working: skin={171,198,187,255}
    case .Ready: skin={172,200,134,255}
    }
    if contrast {ink,skin=SCENERY_HC_INK,SCENERY_HC_WHITE}
    half:=size/2
    frame:=max(1.1,size*0.053)
    art_round(x-half,y-half,size,size,0.32,ink)
    art_round(x-half+frame,y-half+frame,size-2*frame,size-2*frame,0.29,skin)
    k:=size
    stroke:=max(1.2,k*0.062)
    switch state {
    case .Empty:
        art_line(x-0.22*k,y,x+0.22*k,y,stroke,ink)
    case .Locked:
        art_round(x-0.16*k,y-0.28*k,0.32*k,0.31*k,0.52,ink)
        art_round(x-0.10*k,y-0.21*k,0.20*k,0.20*k,0.52,skin)
        art_round(x-0.24*k,y-0.065*k,0.48*k,0.33*k,0.34,ink)
        art_dot(x,y+0.060*k,max(0.88,0.037*k),skin)
        art_line(x,y+0.064*k,x,y+0.14*k,max(0.9,0.046*k),skin)
    case .Hungry:
        art_round(x-0.26*k,y-0.01*k,0.52*k,0.08*k,0.60,ink)
        art_round(x-0.20*k,y+0.07*k,0.40*k,0.15*k,0.44,ink)
        for i in -1..=1 {
            px:=x+f32(i)*0.128*k
            py:=y-0.155*k
            if i==0 {py-=0.052*k}
            art_dot(px,py,max(0.9,0.047*k),ink)
        }
    case .Working:
        radius:=0.265*k
        rl.DrawRing({x,y},max(0,radius-stroke),radius,0,360,20,ink)
        art_line(x,y,x,y-0.13*k,stroke,ink)
        art_line(x,y,x+0.11*k,y+0.055*k,stroke,ink)
    case .Ready:
        art_round(x-0.27*k,y-0.20*k,0.54*k,0.41*k,0.20,ink)
        art_line(x-0.18*k,y-0.20*k,x-0.18*k,y+0.21*k,0.035*k,skin)
        art_line(x+0.18*k,y-0.20*k,x+0.18*k,y+0.21*k,0.035*k,skin)
        art_line(x-0.126*k,y+0.005*k,x-0.044*k,y+0.092*k,stroke,skin)
        art_line(x-0.044*k,y+0.092*k,x+0.120*k,y-0.078*k,stroke,skin)
    }
}

