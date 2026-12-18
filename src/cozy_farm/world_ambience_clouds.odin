package cozy_farm_runtime

import "core:math"
import "core:testing"
import rl "vendor:raylib"

Cloud_Shadow :: struct {source,dest:rl.Rectangle,visible:bool}
CLOUD_SHADOW_COUNT :: 2

cloud_shadow_sample :: proc(area:Area,sky:Weather,light,elapsed:f32,contrast:bool,index:int)->Cloud_Shadow {
    if sky!=.Cloudy || !(light>=0 && light<DUSK) || contrast ||
        index<0 || index>=CLOUD_SHADOW_COUNT {return {}}
    t:=min(elapsed,1.0e6) if elapsed>0 && !math.is_inf(elapsed) else 0
    cycle := WORLD_W+480
    seeds:=[CLOUD_SHADOW_COUNT]f32{500,1160}
    bands:=[CLOUD_SHADOW_COUNT]f32{245,615}
    widths:=[CLOUD_SHADOW_COUNT]f32{420,320}
    speed:=f32(8+index*3)
    raw:=seeds[index]+t*speed
    x:=raw-math.floor(raw/cycle)*cycle-240
    y:=bands[index]+(50 if area==.Town else 0)
    w:=widths[index]
    h:=w*0.49
    // These are complete silhouettes (four source cells a side), not terrain tiles.
    f:=f32(index)*64
    return {source={f,f,64,64},dest={x-w/2,y-h/2,w,h},visible=true}
}

cloud_shadow_in_view :: proc(c:Cloud_Shadow,view:Draw_View)->bool {
    r:=c.dest
    return c.visible && draw_view_hits(view,r.x,r.y,r.x+r.width,r.y+r.height)
}

world_cloud_shadows_draw :: proc(area:Area,sky:Weather,light,elapsed:f32,contrast:bool,view:Draw_View) {
    if sky!=.Cloudy || contrast || light>=DUSK {return}
    texture:=terrain_ground_texture(.Cloud_Silhouettes)
    for i in 0..<CLOUD_SHADOW_COUNT {
        shadow:=cloud_shadow_sample(area,sky,light,elapsed,contrast,i)
        if !cloud_shadow_in_view(shadow,view) {continue}
        r:=shadow.dest
        if texture.id!=0 {
            rl.DrawTexturePro(texture,shadow.source,r,{},0,rl.Fade(rl.WHITE,0.21))
        } else {
            // Fallback is two broad, low-opacity silhouettes, kept beneath
            // actors and interaction highlights.
            x,y:=r.x+r.width/2,r.y+r.height*0.52
            ink:=rl.Color{30,46,36,15}
            rl.DrawEllipse(i32(x),i32(y),r.width*0.35,r.height*0.25,ink)
            rl.DrawEllipse(i32(x-r.width*0.15),i32(y-r.height*0.12),r.width*0.19,r.height*0.20,ink)
        }
    }
}

test_world_cloud_shadow :: proc(t:^testing.T) {
    a:=cloud_shadow_sample(.Farm,.Cloudy,100,0,false,0)
    b:=cloud_shadow_sample(.Farm,.Cloudy,100,1,false,0)
    c:=cloud_shadow_sample(.Town,.Cloudy,100,0,false,1)
    testing.expect(t,a.visible && b.visible && c.visible &&
        a==cloud_shadow_sample(.Farm,.Cloudy,100,0,false,0))
    testing.expect(t,a.source=={0,0,64,64} && c.source=={64,64,64,64} && b.dest.x>a.dest.x)
    for sky in Weather {
        testing.expect(t,cloud_shadow_sample(.Farm,sky,DUSK-1,0,false,0).visible==(sky==.Cloudy))
        testing.expect(t,!cloud_shadow_sample(.Farm,sky,DUSK,0,false,0).visible &&
            !cloud_shadow_sample(.Farm,sky,DUSK-1,0,true,0).visible)
    }
    testing.expect(t,cloud_shadow_in_view(a,{left=a.dest.x+4,top=a.dest.y+4,right=a.dest.x+18,bottom=a.dest.y+18,valid=true}))
    k:=a.dest.x+a.dest.width+DRAW_VIEW_GUARD+1
    testing.expect(t,!cloud_shadow_in_view(a,{left=k,top=a.dest.y,right=k+22,bottom=a.dest.y+22,valid=true}))
    testing.expect(t,studio_weather_resolve(1,.Cloudy)==.Cloudy && !cloud_shadow_sample(.Farm,studio_weather_resolve(2,.Clear),100,0,false,0).visible)
}
