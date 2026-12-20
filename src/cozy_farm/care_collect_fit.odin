package cozy_farm_runtime

import "core:fmt"
import rl "vendor:raylib"

Care_Collect_Fit_Status :: enum {
    Unavailable, Remote, Locked, Nothing_Ready, No_Room, All_Fit, Ready, Stale, Done,
}

Care_Collect_Fit_Quote :: struct {
    status:Care_Collect_Fit_Status,
    species:Beast,
    product:Item,
    ready,fit,left,product_room,fertilizer_room:int,
    // Canonical ascending ready IDs from the same action as normal Shift.
    slots:[20]int,
    // Exact related animals, rewards and location last shown to the player.
    roster:[20]Animal,
    roster_revision:u64,
    product_before,fertilizer_before,day,level:int,
    player:rl.Vector2,
    clock:f32,
    vi,contrast,demo:bool,
    save_profile:string,
    save_token:Progress_Stamp,
}

care_collect_fit_quote :: proc(g:^Game,species:Beast)->(q:Care_Collect_Fit_Quote) {
    if g==nil || g.panel!=.Animal_Care || !care_beast_valid(species) {return}
    q.species=species
    if g.level<beast_unlock(species) {q.status=.Locked;return}
    target:=Target{.Pen,int(species)}
    if !animal_rehome_near(g,species) || target_at(g,g.player)!=target {
        q.status=.Remote
        return
    }
    q.product=beast_product(species)
    if q.product<=.None || int(q.product)>=len(g.inv) || q.product==.Fertilizer {return}
    product,fertilizer:=g.inv[q.product],g.inv[.Fertilizer]
    if product<0 || product>INV_LIMIT || fertilizer<0 || fertilizer>INV_LIMIT {return}
    stock:=care_collection_stock(g,species)
    q.ready,q.fit,q.left=stock.ready,stock.collectible,stock.ready-stock.collectible
    q.product_room,q.fertilizer_room=stock.product_room,stock.fertilizer_room
    if q.ready==0 {q.status=.Nothing_Ready;return}
    if q.fit==0 {q.status=.No_Room;return}
    if q.fit>=q.ready {q.status=.All_Fit;return}
    canonical:=pen_batch_plan(g,species,.None)
    if canonical.action!=.Collect || canonical.count!=q.ready {return {}}
    q.slots=canonical.slots
    for a,i in g.animals {if a.kind==species {q.roster[i]=a}}
    q.roster_revision=g.animal_roster_revision
    q.product_before,q.fertilizer_before=product,fertilizer
    q.player,q.day,q.level,q.clock=g.player,g.day,g.level,g.clock
    q.vi,q.contrast,q.demo=g.vi_ui,g.high_contrast,g.demo_mode
    q.save_profile,q.save_token=g.save_profile,g.save_token
    q.status=.Ready
    return
}

// The screen owns the just-painted quote and consumes it on an explicit
// action. Another attempt with the old quote cannot republish the rewards.
care_collect_fit_apply :: proc(s:^Session,shown:Care_Collect_Fit_Quote)->Care_Collect_Fit_Status {
    if s==nil || shown.status!=.Ready {return .Unavailable}
    if s.care_index<0 || s.care_index>=int(Beast.Bee) || s.rehome.open || s.fade>0 ||
        s.window_pause.blocked || s.practice.active || s.practice.preview || s.studio.active {return .Stale}
    g:=&s.game
    now:=care_collect_fit_quote(g,Beast(s.care_index+1))
    if now!=shown {return .Stale}
    // As in the standard batch, one product and one fertilizer per ready
    // animal. Preflight both additions and all exact IDs before publishing.
    scratch:=g^
    if !give(&scratch,now.product,now.fit) || !give(&scratch,.Fertilizer,now.fit) {return .Stale}
    for i in now.slots[:now.fit] {
        if i<0 || i>=len(scratch.animals) || scratch.animals[i].kind!=now.species ||
            !(scratch.animals[i].progress>=1) {return .Stale}
        scratch.animals[i].progress,scratch.animals[i].feed=0,0
    }
    probe:=log_probe(g)
    g.inv,g.animals=scratch.inv,scratch.animals
    log_change(s,probe,.Farm)
    pen_fx_record(s,now.species,probe.stock)
    tell(g,fmt.tprintf("Đã thu %d %s và %d phân bón. Còn %d chờ thu.",now.fit,chest_vi_item(now.product),now.fit,now.left) if g.vi_ui else
        fmt.tprintf("Collected %d %s and %d fertilizer. %d still ready.",now.fit,item_name(now.product),now.fit,now.left))
    return .Done
}
