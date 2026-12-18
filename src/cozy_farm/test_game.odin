package cozy_farm_runtime
import rl "vendor:raylib"
import "core:fmt"
import "core:os"
import "core:math"

test_require :: proc(ok:bool,label:string) {
    if ok {fmt.println("PASS",label);return}
    fmt.println("FAIL",label)
    os.exit(1)
}
test_game :: proc() {
    test_frame_viewport_and_quit_policy()
    test_presented_policy()
    test_world_timing()
    test_market_outlook_model()
    test_market_lot()
    test_market_outlook_crop()
    test_market_outlook_copy()
    test_market_outlook_transient()
    test_save_review_farm_rows()
    test_save_review_stock_rows()
    test_save_review_copy()
    test_profile_slug_input()
    test_profile_picker_choice()
    test_profile_picker_copy()
    replay_matrix_cases()
    test_backup_restore_busy()
    test_save_busy_copy()
    test_controls_nav()
    test_controls_farm()
    test_controls_town()
    test_controls_save()
    test_practice_farm()
    test_practice_town()
    test_practice_neighbors()
    test_practice_guide_device()
    test_practice_rest()
    test_locale_pause()
    test_locale_trade()
    test_locale_farm()
    test_animal_care()
    test_farm_pen_fx()
    test_care_feed_stock()
    test_care_favorite_feed()
    test_care_guide()
    test_care_transient()
    test_cull_quest_independence()
    test_draw_view_guard()
    test_art_plot_visible()
    test_farm_crop_sprite()
    test_farm_crop_object_melon()
    test_farm_crop_object_pumpkin()
    test_farm_crop_object_sunflower()
    test_farm_chicken_sprite()
    test_farm_livestock_duck()
    test_farm_livestock_cow()
    test_farm_livestock_sheep()
    test_farm_bee_sprite()
    test_farm_feed_trough()
    test_farm_care_hay()
    test_farm_care_nest()
    test_scenery_town_view()
    test_focus_farm_action()
    test_focus_town_action()
    test_focus_precision_state()
    test_focus_precision_help()
    test_focus_farm()
    test_focus_town()
    test_focus_labels()
    test_focus_transient()
    test_farm_chest()
    test_farm_chest_open_art()
    test_workshop_bake_receipt()
    test_storage()
    test_chest_guide()
    test_walk_route()
    test_grid_progress_regression()
    test_farm_batch_footprint()
    test_walk_route_transient()
    test_route_market()
    test_order_farm_choice()
    test_order_lore()
    test_orders()
    test_festival_farm_tip()
    test_festival_lore()
    test_npc_character_model()
    test_neighbor_daypart_greetings()
    test_neighbor_request_vi()
    test_neighbor_portrait()
    test_town_stroll()
    test_town_welcome()
    test_neighbor_stories()
    test_favor_track()
    test_hud_neighbor_prompt()
    test_town_wayfinding()
    test_town_stall_art()
    test_town_fountain_object()
    test_town_planter_art()
    test_town_waypost_wood()
    test_town_lantern_art()
    test_festival_bunting_art()
    test_town_picnic_preview()
    test_town_bench_festival_wait()
    test_map_neighbor_schedule()
    test_festival_greet()
    test_town_corner_pins()
    test_town_bulletin_art()
    test_town_bench()
    test_neighbor_evening_route()
    test_neighbor_order_marker()
    test_town_corners()
    test_festival_market_tip()
    test_require(festival_decor_palette_ok(),"seasonal plaza palettes remain distinct and visible")
    test_studio_camera()
    test_photo_farm_anchors()
    test_photo_town_anchors()
    g:=new_game()
    test_require(plot_capacity(0)==6 && plot_capacity(4)==36,"level plot sizes")
    test_require(!spend(&g,.Egg,1) && !give(&g,.Egg,INV_LIMIT+1),"atomic stock limits")
    test_require(season(1)==0 && season(8)==1 && season(15)==2 && season(22)==3 && season(29)==0,"season cycle")
    farm_plot(&g,0,.Wheat_Seed)
    test_require(g.plots[0].crop==.Wheat && g.inv[.Wheat_Seed]==5,"plant wheat")
    g.clock=DUSK
    world_step(&g,20)
    test_require(g.plots[0].growth==0,"night freezes crop growth")
    advance_day(&g)
    world_step(&g,120)
    test_require(g.plots[0].growth>=1,"first wheat matures in two minutes")
    farm_plot(&g,0,.None)
    test_require(g.plots[0].crop==.None && g.inv[.Wheat]>0,"harvest wheat")
    test_require(add_animal(&g,.Chicken),"starter chicken allowed")
    test_require(!add_animal(&g,.Cow),"cow locked on starter farm")
    test_require(target_at(&g,GATE_FARM).kind==.Gate,"farm gate hitbox")
    swap_area(&g)
    test_require(g.area==.Town && target_at(&g,STALL_POS[0]).kind==.Stall,"town transition and seed stall")
    swap_area(&g)
    test_require(g.area==.Farm,"farm return")
    test_cycle_resources()
    test_farm_companion_plant()
    test_farm_harvest_filter()
    test_workshop_seed_keep()
    test_farm_ration_topup()
    test_farm_transplant()
    test_calendar_dusk_cycles()
    test_quests()
    trade_tests()
    test_full_progression()
    test_walk_collision()
    test_growth_round_one()
    test_growth_round_two()
    test_growth_round_four()
    test_weather()
    test_journey_log()
    test_town_details_pure()
    test_pad_unit()
    test_planting_calendar()
    test_compost()
    test_pantry()
    test_artisan_pantry()
    test_hotbar()
    test_farm_profile_summary()
    test_vi_begin()
    test_vi_farm_brief()
    test_vi_market()
    test_vi_save_lines()
    test_starter_route_budget()
    test_farm_dusk_report()
    test_farm_chores()
    test_farm_follow()
    fmt.println("QA_TEST_PASS")
}
test_save_write :: proc() {
    test_require(qa_cli_fixture_owned(QA_PERSISTENCE_MARKER,QA_PERSISTENCE_OWNER),
        "save-write requires an explicitly owned synthetic persistence fixture")
    g:=new_game()
    farm_plot(&g,0,.Wheat_Seed)
    world_step(&g,45)
    g.day=3;g.clock=512;g.coins=303;g.level=2;g.slot=5
    g.area=.Town;g.player={438,493}
    g.inv[.Egg]=11
    test_require(add_animal(&g,.Chicken),"save fixture animal")
    payload,status:=save_payload(&g)
    defer if payload!=nil {delete(payload)}
    test_require(status==.OK && qa_create_persistence_fixture(payload)==.OK,
        "isolated save written without replacing an existing fixture")
    fmt.println("QA_TEST_PASS")
}
test_save_read :: proc() {
    test_require(qa_cli_fixture_owned(QA_PERSISTENCE_MARKER,QA_PERSISTENCE_OWNER) &&
        profile_entry_status(QA_PERSISTENCE_SAVE,false)==.OK &&
        profile_entry_status(QA_PERSISTENCE_SAVE+".bak",false)==.Missing,
        "save-read requires only the owned synthetic persistence fixture")
    g:=new_game()
    test_require(load_game(&g,QA_PERSISTENCE_SAVE)==.OK,"save restored in new process")
    test_require(g.day==3 && g.clock==512 && g.coins==303 && g.level==2,"progress and nighttime restored")
    test_require(g.area==.Town && g.player=={438,493} && g.slot==5,"location and hotbar restored")
    test_require(g.inv[.Egg]==11 && g.plots[0].crop==.Wheat && g.plots[0].growth>0 && g.animals[0].kind==.Chicken,"stock, crop progress and animals restored")
    fmt.println("QA_TEST_PASS")
}
run_capture :: proc(options:Options) {
    init_screen(options,true)
    defer rl.CloseWindow()
    farm_structure_assets_qa_open(options.qa_farm_structures)
    defer farm_structure_assets_close()
    if options.qa_tree_assets {
        loaded:=scenery_tree_assets_open()
        fmt.printf("QA_TREE_ASSETS=%d/%d\n",loaded,len(SCENERY_TREES))
        if loaded!=len(SCENERY_TREES) {os.exit(1)}
    }
    defer scenery_tree_assets_close()
    terrain_ground_qa_open(options.qa_terrain_assets)
    defer terrain_ground_assets_close()
    if options.qa_crop_assets {
        loaded:=farm_crop_assets_open()
        fmt.printf("QA_CROP_ASSETS=%v\n",loaded)
        fmt.printf("QA_CROP_WHEAT=%v QA_CROP_BERRY=%v\n",farm_crop_asset_ready(.Wheat),farm_crop_asset_ready(.Berry))
        fmt.printf("QA_CROP_MELON=%v QA_CROP_PUMPKIN=%v QA_CROP_SUNFLOWER=%v\n",
            farm_crop_asset_ready(.Melon),farm_crop_asset_ready(.Pumpkin),farm_crop_asset_ready(.Sunflower))
        if !loaded {os.exit(1)}
    }
    defer farm_crop_assets_close()
    if options.qa_chicken_assets {
        loaded:=farm_chicken_assets_open()
        fmt.printf("QA_CHICKEN_ASSET=%v\n",loaded)
        if !loaded {os.exit(1)}
    }
    defer farm_chicken_assets_close()
    if options.qa_livestock_assets {
        loaded:=farm_livestock_assets_open()
        fmt.printf("QA_LIVESTOCK_ASSETS=%d\n",loaded)
        fmt.printf("QA_BEE_SPRITE=%v\n",farm_bee_assets_open())
        fmt.printf("QA_DUCK_SPRITE=%v QA_COW_SPRITE=%v QA_SHEEP_SPRITE=%v\n",
            farm_livestock_asset_ready(.Duck),farm_livestock_asset_ready(.Cow),farm_livestock_asset_ready(.Sheep))
    }
    defer farm_livestock_assets_close()
    defer farm_bee_assets_close()
    g:=new_game()
    g.coins=560;g.day=12;g.clock=190;g.level=4
    g.player={780,525}
    g.slot=1;g.inv[.Wheat_Seed]=24
    for &plot,i in g.plots {
        plot=Plot{crop=Crop(1+i%4),growth=f32(1+i%5)/5,fertilized=i%4==0}
    }
    for &a,i in g.animals {a=Animal{kind=Beast(1+i%5),feed=beast_feed_seconds(Beast(1+i%5)),progress=f32(i%3)/2}}
    paced:=options.mode==.Paced_Shot || options.mode==.Long_Paced_Shot
    label:cstring="qa-farm.png"
    if options.mode==.Town_Shot {
        g.area=.Town;g.player={770,510};label="qa-town.png"
    }
    if options.mode==.Night_Shot {
        g.clock=558
        g.player={740,470}
        label="qa-farm-night.png"
    }
    if options.mode==.Stress_Shot || paced {
        label="qa-paced-long.png" if options.mode==.Long_Paced_Shot else ("qa-paced.png" if options.mode==.Paced_Shot else "qa-stress.png")
        if paced {
            fmt.println("QA_PACED_CAP=60 QA_PACED_FRAMES=600" if options.mode==.Long_Paced_Shot else "QA_PACED_CAP=60 QA_PACED_FRAMES=240")
        }
        fmt.println("QA_STRESS_PLOTS=36 QA_STRESS_ANIMALS=20 QA_STRESS_CAMERA=pan")
    }
    if options.mode==.Panorama_Shot {label="qa-panorama.png"}
    if options.mode==.Rain_Shot {g.day=3;g.clock=155;label="qa-weather.png"}
    if options.mode==.Winter_Shot {g.day=24;g.clock=225;label="qa-snow.png"}
    if options.mode==.Rare_Shot {
        g.day=16;g.clock=165;g.player={650,530};g.tool_pin=.Moon_Plum_Seed
        g.inv[.Moon_Plum_Seed]=5
        label="qa-rare.png"
        for &plot,i in g.plots {
            if i<27 {plot={Crop(5+i/9),min(1,f32(2+i%7)/7),i%4==0}}
        }
    }
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=1,reduced_motion=options.reduced_motion || options.mode==.Winter_Shot}
    if options.mode==.Panorama_Shot {
        w,h:=f32(rl.GetScreenWidth()),f32(rl.GetScreenHeight())
        s.camera={offset={w/2,h/2},target={800,445},zoom=min(w/1520,h/870)}
    }
    pacer:=frame_pacer_open(paced)
    defer frame_pacer_close(&pacer)
    samples:[600]f64
    frames:=600 if options.mode==.Long_Paced_Shot else (240 if (options.mode==.Stress_Shot || options.mode==.Paced_Shot) else 120)
    start:=f64(0)
    prev:=rl.GetTime()
    for i in 0..<frames+10 {
        if i==10 {start=rl.GetTime();prev=start}
        if rl.WindowShouldClose() {fmt.println("ERROR: QA window closed");os.exit(1)}
        pacer_dt:=frame_pacer_frame(&pacer)
        dt:=min(pacer_dt,0.05) if paced else min(rl.GetFrameTime(),0.05)
        s.elapsed+=dt
        if options.mode==.Stress_Shot || options.mode==.Paced_Shot || options.mode==.Long_Paced_Shot {
            p:=f32(i)/f32(frames+10)
            s.game.player={790+318*math.sin(6.28318*p),525+145*math.sin(12.56636*p)}
            s.game.is_walking=true
            s.game.avatar_dir=.East if math.cos(6.28318*p)>0 else .West
        }
        world_step(&s.game,1.0/60.0 if (options.mode==.Stress_Shot || options.mode==.Paced_Shot || options.mode==.Long_Paced_Shot) else max(dt,0.001))
        if options.mode!=.Panorama_Shot {s.camera=fit_camera(s.camera.target,s.game.player,dt)}
        draw_frame(&s)
        frame_pacer_finish(&pacer)
        if i>=10 {
            now:=rl.GetTime()
            samples[i-10]=now-prev
            prev=now
        }
    }
    report_frame_metrics(samples[:frames],prev-start)
    fmt.printf("QA_PACER_BACKEND=%s\n",frame_pacer_backend(&pacer))
    qa_write_png(label)
}


capture_panels :: proc(options:Options) {
    init_screen(options,true)
    defer rl.CloseWindow()
    g:=new_game()
    g.area=.Town;g.player={765,490};g.day=9;g.coins=180;g.level=1
    g.inv[.Wheat]=8;g.inv[.Egg]=4;g.inv[.Melon]=3
    npc_update(&g,0)
    _=quest_accept(&g,0,0)
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=4}
    panels:=[3]Panel{.Seeds,.Inventory,.Map}
    names:=[3]cstring{"qa-shop.png","qa-inventory.png","qa-map.png"}
    for panel,i in panels {
        s.game.panel=panel
        for _ in 0..<12 {
            if rl.WindowShouldClose() {fmt.println("ERROR: QA window closed");os.exit(1)}
            draw_frame(&s)
        }
        qa_write_png(names[i])
    }
}

frame_metrics_valid :: proc(samples:[]f64,elapsed:f64)->bool {
    if len(samples)==0 || !(elapsed>0 && elapsed<1e8) {return false}
    sum:f64
    for sample in samples {
        if !(sample>0 && sample<1e8) {return false}
        sum+=sample
    }
    return abs(sum-elapsed)<=max(0.001,elapsed*0.0001)
}

report_frame_metrics :: proc(samples:[]f64, elapsed:f64) {
    if !frame_metrics_valid(samples,elapsed) {
        fmt.println("QA_TEST_FAIL invalid benchmark clock or inconsistent frame-time samples")
        os.exit(1)
    }
    fmt.printf("QA_MEASURED_FRAMES=%d\nQA_MEASURED_ELAPSED_S=%.6f\n",len(samples),elapsed)
    // Sort outside the measured game loop.
    for i in 1..<len(samples) {
        x:=samples[i]
        j:=i
        for j>0 && samples[j-1]>x {samples[j]=samples[j-1];j-=1}
        samples[j]=x
    }
    if elapsed>0 && len(samples)>0 {
        fmt.printf("QA_FPS=%.2f\nQA_MEDIAN_MS=%.3f\nQA_P95_MS=%.3f\n",f64(len(samples))/elapsed,samples[(len(samples)-1)/2]*1000,samples[(len(samples)*95+99)/100-1]*1000)
        fmt.printf("QA_P99_MS=%.3f\nQA_MAX_MS=%.3f\n",samples[(len(samples)*99+99)/100-1]*1000,samples[len(samples)-1]*1000)
    }
}




qa_graphics_host_probe :: proc(o:Options) {
    init_screen(o,true)
    if !rl.IsWindowReady() || rl.GetRenderWidth()<=0 || rl.GetRenderHeight()<=0 {
        fmt.println("ERROR: Native graphics probe produced no drawable viewport")
        os.exit(1)
    }
    defer rl.CloseWindow()
    rl.BeginDrawing()
    rl.ClearBackground({43,58,46,255})
    rl.EndDrawing()
    fmt.println("QA_GRAPHICS_READY")
}

qa_write_png :: proc(name:cstring) {
    w,h:i32
    data,size:=frame_png(&w,&h)
    if data==nil || size<=0 {fmt.println("ERROR: PNG capture encoding failed");os.exit(1)}
    defer rl.MemFree(data)
    if w!=rl.GetScreenWidth() || h!=rl.GetScreenHeight() {
        fmt.printf("QA_WINDOW_LOGICAL=%dx%d\n",rl.GetScreenWidth(),rl.GetScreenHeight())
    }
    fmt.printf("QA_VIEWPORT=%dx%d\n",w,h)
    payload:=cast([^]byte)data
    if err:=os.write_entire_file(string(name),payload[:int(size)]); err!=nil {
        fmt.println("ERROR: unable to write screenshot",string(name),err)
        os.exit(1)
    }
}
capture_night_panels :: proc(options:Options) {
    init_screen(options,true)
    defer rl.CloseWindow()
    g:=new_game()
    g.area=.Town
    g.player={765,490}
    g.day=3
    g.clock=566
    g.coins=61
    npc_update(&g,0)
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),elapsed=4}
    s.game.panel=.Seeds
    qa_render_panel(&s,"qa-night-shop.png")
    quest_open_help(&s.game)
    qa_render_panel(&s,"qa-night-help.png")
}
qa_render_panel :: proc(s:^Session,path:cstring) {
    for _ in 0..<12 {
        if rl.WindowShouldClose() {fmt.println("ERROR: QA window closed");os.exit(1)}
        draw_frame(s)
    }
    qa_write_png(path)
}



capture_rare_bag :: proc(options:Options) {
    init_screen(options,true)
    defer rl.CloseWindow()
    g:=new_game()
    g.level=4;g.day=24;g.clock=151;g.panel=.Inventory
    g.inv[.Snow_Turnip_Seed]=3;g.inv[.Sunflower_Seed]=2;g.inv[.Moon_Plum_Seed]=5
    g.inv[.Snow_Turnip]=4;g.inv[.Sunflower]=8;g.inv[.Moon_Plum]=9
    s:=Session{game=g,camera=fit_camera(g.player,g.player,1),bag_focus=.Snow_Turnip_Seed,elapsed=2}
    qa_render_panel(&s,"qa-rare-bag.png")
}













