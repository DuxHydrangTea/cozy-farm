package cozy_farm_runtime
import rl "vendor:raylib"
import "core:math"

Fx_Kind :: enum {None,Planted,Harvested,Fertilized}
Plot_Fx :: struct {kind:Fx_Kind,position:rl.Vector2,life:f32}
fx_collect :: proc(s:^Session, before:[36]Plot) {
    for after,i in s.game.plots {
        type:Fx_Kind=.None
        if before[i].crop==.None && after.crop!=.None {type=.Planted}
        if before[i].crop!=.None && after.crop==.None {type=.Harvested}
        if !before[i].fertilized && after.fertilized {type=.Fertilized}
        if type!=.None {
            s.fx[s.fx_head]={type,plot_pos(i),1.1}
            s.fx_head=(s.fx_head+1)%len(s.fx)
        }
    }
}
fx_reset :: proc(s:^Session) {s.fx={};s.fx_head=0;s.pen_fx={}}

fx_projected_visible :: proc(origin:rl.Vector2,w,h,half_label:f32)->bool {
    if !draw_view_finite(origin.x) || !draw_view_finite(origin.y) {return false}
    horiz:=max(57,half_label+9)
    return origin.x+horiz>=0 && origin.x-horiz<w && origin.y+39>=0 && origin.y-66<h
}

fx_step :: proc(s:^Session,dt:f32) {
    for &f in s.fx {
        f.life=max(0,f.life-dt)
    }
    for &f in s.pen_fx {
        if f.life>0 {
            f.life=max(0,f.life-dt)
            if f.life<=0 {f={}}
        }
    }
}
fx_caption :: proc(kind:Fx_Kind)->(cstring,string) {
    switch kind {
    case .None: return nil,""
    case .Planted: return "Planted","Đã gieo"
    case .Harvested: return "Harvest","Đã thu"
    case .Fertilized: return "Fertilized","Đã bón phân"
    }
    return nil,""
}

fx_draw :: proc(s:^Session) {
    if s.game.area!=.Farm {return}
    for f in s.fx {
        if f.life<=0 || f.kind==.None {continue}
        origin:=rl.GetWorldToScreen2D(f.position,s.camera)
        t:=0.55 if s.reduced_motion else 1-f.life/1.1
        color:=rl.Color{123,160,91,u8(255*min(1,f.life*3))}
        en,vi:=fx_caption(f.kind)
        switch f.kind {
        case .None,.Planted:
        case .Harvested: color.r=232;color.g=163;color.b=61
        case .Fertilized: color.r=224;color.g=209;color.b=126
        }
        size:=i32(15) if s.game.vi_ui else 16
        w:=vi_width(vi,size) if s.game.vi_ui else rl.MeasureText(en,size)
        if !fx_projected_visible(origin,f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight()),f32(w)/2) {continue}
        for i in 0..<(0 if s.reduced_motion else 7) {
            angle:=f32(i)*0.8976
            dx:=math.cos(angle)*(9+42*t)
            dy:=math.sin(angle)*(8+24*t)
            rl.DrawCircle(i32(origin.x+dx),i32(origin.y+dy-15*t),max(1,4-3*t),color)
        }
        paper,ink:=rl.Color{43,58,46,color.a},rl.Color{244,235,211,color.a}
        if s.game.high_contrast {paper,ink=SCENERY_HC_INK,SCENERY_HC_WHITE}
        y:=origin.y-28-34*t
        rl.DrawRectangleRounded({origin.x-f32(w)/2-7,y,f32(w)+14,24},0.45,8,paper)
        if s.game.vi_ui {vi_draw(vi,i32(origin.x)-w/2,i32(y+1),size,ink)}
        else {rl.DrawText(en,i32(origin.x)-w/2,i32(y+4),size,ink)}
    }
}


