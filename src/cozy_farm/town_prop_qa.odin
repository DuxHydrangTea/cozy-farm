package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Town_Prop_Site :: enum {Stalls,Fountain,Planters,Waypost,Lanterns,Bulletin,Bunting,Picnic}

town_prop_site_parse :: proc(raw:string)->(Town_Prop_Site,bool) {
    switch raw {
    case "stalls": return .Stalls,true
    case "fountain": return .Fountain,true
    case "planters": return .Planters,true
    case "waypost": return .Waypost,true
    case "lanterns": return .Lanterns,true
    case "bulletin": return .Bulletin,true
    case "bunting": return .Bunting,true
    case "picnic": return .Picnic,true
    }
    return {},false
}

town_prop_test_open :: proc(site:Town_Prop_Site)->bool {
    switch site {
    case .Stalls: return town_stall_assets_open()
    case .Fountain: return town_fountain_object_assets_open()
    case .Planters: return town_planter_assets_open()
    case .Waypost: return town_sign_assets_open()
    case .Lanterns: return town_lantern_assets_open()
    case .Bulletin: return town_sign_assets_open()
    case .Bunting: return festival_bunting_assets_open()
    case .Picnic: return town_picnic_assets_open()
    }
    return false
}

town_prop_test_close :: proc(site:Town_Prop_Site) {
    switch site {
    case .Stalls: town_stall_assets_close()
    case .Fountain: town_fountain_object_assets_close()
    case .Planters: town_planter_assets_close()
    case .Waypost: town_sign_assets_close()
    case .Lanterns: town_lantern_assets_close()
    case .Bulletin: town_sign_assets_close()
    case .Bunting: festival_bunting_assets_close()
    case .Picnic: town_picnic_assets_close()
    }
}

town_prop_test_anchor :: proc(site:Town_Prop_Site)->rl.Vector2 {
    switch site {
    case .Stalls: return STALL_POS[0]
    case .Fountain: return FOUNTAIN_POS
    case .Planters: return TOWN_PLANTER_FEET[0]
    case .Waypost: return town_waypost_anchor()
    case .Lanterns: return STALL_POS[0]+{-32,-43}
    case .Bulletin: return FESTIVAL_PLAZA_POINT
    case .Bunting: return FOUNTAIN_POS
    case .Picnic: return TOWN_BENCH_POINT
    }
    return {}
}

town_prop_fixture_draw :: proc(site:Town_Prop_Site,g:^Game,camera:rl.Camera2D) {
    rl.BeginMode2D(camera)
    switch site {
    case .Stalls: town_stall_object(STALL_POS[0],0,g.high_contrast)
    case .Fountain: art_town_plaza(FOUNTAIN_POS.x,FOUNTAIN_POS.y,0.2,g.high_contrast)
    case .Planters: town_planters_draw(g,{})
    case .Waypost: town_waypost_draw(g,{})
    case .Lanterns:
    case .Bulletin: festival_bulletin_draw(g,{})
    case .Bunting: if festival_decor_open_at(g,g.clock) {festival_draw_decor(g,0,{})}
    case .Picnic:
    }
    rl.EndMode2D()
    if site==.Lanterns {art_lanterns(g,camera,0, g.clock)}
    if site==.Picnic {
        session:=Session{game=g^}
        town_bench_panel_draw(&session)
        test_require(session.game==g^,"the real Town bench panel does not consume items or advance the world when drawn")
    }
}

Town_Prop_Pixels :: struct {all,border:u64}

town_prop_test_pixels :: proc(target:rl.RenderTexture2D,site:Town_Prop_Site,g:^Game)->Town_Prop_Pixels {
    at:=BED_POS+{-24,-37} if site==.Lanterns && g.area==.Farm else town_prop_test_anchor(site)
    camera:=rl.Camera2D{target=at,offset={112,130},zoom=1}
    rl.BeginTextureMode(target)
    rl.ClearBackground(rl.BLACK)
    town_prop_fixture_draw(site,g,camera)
    rl.EndTextureMode()
    frame:=rl.LoadImageFromTexture(target.texture)
    test_require(frame.data!=nil,"isolated prop render is readable in memory")
    defer rl.UnloadImage(frame)
    out:=Town_Prop_Pixels{1469598103934665603,1469598103934665603}
    for y in i32(0)..<frame.height {
        for x in i32(0)..<frame.width {
            c:=rl.GetImageColor(frame,x,frame.height-1-y)
            n:=u64(c.r)|(u64(c.g)<<8)|(u64(c.b)<<16)|(u64(c.a)<<24)
            out.all=(out.all~n)*1099511628211
            if site==.Picnic {
                r:=town_bench_rect(rl.GetScreenWidth(),rl.GetScreenHeight())
                if f32(x)<r.x+r.width-97 || f32(x)>=r.x+r.width-75 || f32(y)<r.y+26 || f32(y)>=r.y+52 {out.border=(out.border~n)*1099511628211}
            } else if x<90 || x>=134 || y<82 || y>=164 {out.border=(out.border~n)*1099511628211}
        }
    }
    return out
}

test_town_prop_art :: proc(o:Options) {
    init_screen(o,true,true)
    test_require(qa_window_is_hidden(),"town prop probe stays hidden and never receives focus")
    defer rl.CloseWindow()
    size:=[2]i32{224,180}
    if o.qa_town_prop==.Picnic {size={rl.GetScreenWidth(),rl.GetScreenHeight()}}
    target:=rl.LoadRenderTexture(size[0],size[1])
    test_require(target.id!=0,"town prop QA uses a private render texture")
    defer rl.UnloadRenderTexture(target)
    g:=new_game();g.demo_mode=true;g.area=.Town;g.day=2;g.clock=DUSK
    site:=o.qa_town_prop
    if site==.Bunting {g.day=7;g.clock=FESTIVAL_OPEN}
    if site==.Picnic {g.player=TOWN_BENCH_POINT;g.panel=.Town_Bench;g.clock=30;g.vi_ui=true}
    before:=g
    if site==.Fountain && o.qa_town_prop_expected {
        _=terrain_ground_assets_open()
        test_require(terrain_ground_texture(.Fountain_Stone).id!=0,"fountain QA holds the existing basin texture loaded before the first comparison")
    }
    defer {if site==.Fountain {terrain_ground_assets_close()}}
    reference:=town_prop_test_pixels(target,site,&g)
    g.high_contrast=true
    reference_hc:=town_prop_test_pixels(target,site,&g)
    g.high_contrast=false
    dawn,farm:Town_Prop_Pixels
    if site==.Lanterns {
        g.clock=434
        dawn=town_prop_test_pixels(target,site,&g)
        g.area=.Farm;g.clock=DUSK
        farm=town_prop_test_pixels(target,site,&g)
        g.area=.Town
    }
    outside:[3]Town_Prop_Pixels
    boundary:=[3]f32{FESTIVAL_OPEN-0.01,FESTIVAL_CLOSE,FESTIVAL_OPEN}
    if site==.Bunting {
        for c,i in boundary {g.clock=c;g.day=6 if i==2 else 7;outside[i]=town_prop_test_pixels(target,site,&g)}
        g=before
    }
    found:=town_prop_test_open(site)
    test_require(found==o.qa_town_prop_expected,"the exact optional art presence or absence matches this fixture")
    probe:=town_prop_test_pixels(target,site,&g)
    g.high_contrast=true
    probe_hc:=town_prop_test_pixels(target,site,&g)
    g.high_contrast=false
    if site==.Lanterns {
        g.clock=434
        test_require(town_prop_test_pixels(target,site,&g)==dawn,"Town lamps remain dark before the existing dusk curve")
        g.area=.Farm;g.clock=DUSK
        test_require(town_prop_test_pixels(target,site,&g)==farm,"the same loaded Town atlas never changes the Farm lighting pixels")
        g.area=.Town
    }
    if site==.Bunting {
        for c,i in boundary {
            g.clock=c;g.day=6 if i==2 else 7
            test_require(outside[i]==town_prop_test_pixels(target,site,&g),
                "Town flags leave the exact pre-opening, close and ordinary-day pixels alone")
        }
        g=before
    }
    town_prop_test_close(site)
    test_require(g==before && qa_window_is_hidden(),"rendering local art changes no simulation or window focus")
    test_require((probe.all!=reference.all)==found && reference_hc==probe_hc,
        "normal sprite pixels change only when the asset loads; high contrast stays on original art")
    if site==.Picnic {test_require(probe.border==reference.border,"the actual bench panel is pixel-identical outside its noninteractive title icon")}
    if site==.Fountain {test_require(probe.border==reference.border,"the existing basin perimeter and plaza pixels are identical outside the central object")}
    test_require(town_prop_test_pixels(target,site,&g)==reference,"closing the atlas restores every fallback pixel")
    fmt.printf("QA_TOWN_PROP=%v PRIVATE_FIXTURE=%v\n",site,found)
    fmt.println("QA_TEST_PASS")
}
