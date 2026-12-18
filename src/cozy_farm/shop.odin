package cozy_farm_runtime

import "core:c"
import "core:fmt"
import "core:strings"
import rl "vendor:raylib"

Trade_Material :: struct { item: Item, count: int }
Trade_Recipe :: struct {
    output: Item,
    level: int,
    materials: [3]Trade_Material,
}
Trade_Upgrade :: struct {
    title: cstring,
    coins: int,
    materials: [3]Trade_Material,
}
@(rodata) TRADE_RECIPES := [?]Trade_Recipe {
    {.Bread,0,{{.Wheat,2},{.Egg,1},{}}},
    {.Cheese,2,{{.Milk,1},{.Egg,1},{}}},
    {.Wool_Cake,4,{{.Wool,1},{.Wheat,2},{.Honey,1}}},
    {.Berry_Tart,1,{{.Berry,2},{.Egg,1},{}}},
    {.Sunflower_Crunch,3,{{.Sunflower,1},{.Egg,1},{.Wheat,1}}},
    {.Moon_Preserve,4,{{.Moon_Plum,1},{.Pumpkin,1},{}}},
}
@(rodata) TRADE_UPGRADES := [?]Trade_Upgrade {
    {"Creekside Extension",180,{{.Wheat,4},{.Egg,2},{}}},
    {"Pasture Deed",325,{{.Bread,2},{.Duck_Egg,2},{.Fertilizer,2}}},
    {"Hillside Deed",520,{{.Cheese,2},{.Milk,2},{.Fertilizer,4}}},
    {"Hollow Homestead",790,{{.Cheese,3},{.Wool,3},{.Bread,3}}},
}
// Presentation order. The catalog parity test requires every canonical Crop exactly once.
@(rodata) TRADE_SEEDS := [?]Item{
    .Wheat_Seed,.Berry_Seed,.Melon_Seed,.Pumpkin_Seed,.Snow_Turnip_Seed,.Sunflower_Seed,.Moon_Plum_Seed,
}
@(rodata) TRADE_STOCK := [?]Beast{.Chicken,.Duck,.Cow,.Sheep,.Bee}
@(rodata) MARKET_DAYS := [7]int{0,5,-5,10,0,-10,5}

TRADE_COIN_LIMIT :: 1_000_000_000
TRADE_UNIT_PRICE_LIMIT :: TRADE_COIN_LIMIT/INV_LIMIT
scaled_trade_price :: proc(base: int) -> int {
    if base <= 0 { return 0 }
    scaled:=f64(base)*f64(PRICE_SCALE)+0.5
    return int(clamp(scaled,1,f64(TRADE_UNIT_PRICE_LIMIT)))
}

seed_price :: proc(seed: Item) -> int {
    return scaled_trade_price(CROP_RULES[seed_crop(seed)].base_seed_price)
}

animal_price :: proc(beast: Beast) -> int {
    #partial switch beast {
    case .Chicken: return scaled_trade_price(240)
    case .Duck: return scaled_trade_price(315)
    case .Cow: return scaled_trade_price(465)
    case .Sheep: return scaled_trade_price(570)
    case .Bee: return scaled_trade_price(405)
    }
    return 0
}

market_peak_season :: proc(item:Item) -> int {
    #partial switch item {
    case .Wheat,.Snow_Turnip: return 3
    case .Berry: return 0
    case .Melon,.Sunflower: return 1
    case .Pumpkin,.Moon_Plum: return 2
    }
    return -1
}

market_quote :: proc(item: Item, day:int) -> int {
    base := 0
    #partial switch item {
    case .Wheat: base=11
    case .Berry: base=20
    case .Melon: base=27
    case .Pumpkin: base=33
    case .Egg: base=21
    case .Duck_Egg: base=28
    case .Milk: base=39
    case .Wool: base=47
    case .Honey: base=54
    case .Fertilizer: base=5
    case .Bread: base=49
    case .Cheese: base=78
    case .Wool_Cake: base=152
    case .Snow_Turnip: base=41
    case .Sunflower: base=60
    case .Moon_Plum: base=76
    case .Berry_Tart: base=76
    case .Sunflower_Crunch: base=116
    case .Moon_Preserve: base=136
    }
    if base<=0 { return 0 }
    bonus := MARKET_DAYS[(max(day,1)-1)%len(MARKET_DAYS)]
    if market_peak_season(item) == season(day) { bonus += 10 }
    return scaled_trade_price((base*(100+bonus)+50)/100)
}

sell_price :: proc(g: ^Game, item: Item) -> int { return market_quote(item,g.day) }
market_delta :: proc(item:Item,day:int) -> int {
    return market_quote(item,day)-market_quote(item,day-1) if day>1 else 0
}

market_trend :: proc(item:Item,day:int) -> cstring {
    if day<=1 { return "Opening day" }
    delta:=market_delta(item,day)
    if delta>0 { return fmt.ctprintf("+%d since yesterday",delta) }
    if delta<0 { return fmt.ctprintf("%d since yesterday",delta) }
    return "Unchanged since yesterday"
}

market_peak_label :: proc(item:Item,day:int) -> cstring {
    fav:=market_peak_season(item)
    if fav<0 { return "" }
    if fav==season(day) { return "  |  Seasonal bonus" }
    labels:=[4]cstring{"  |  Spring peak","  |  Summer peak","  |  Fall peak","  |  Winter peak"}
    return labels[fav]
}

seed_reason :: proc(g: ^Game, seed: Item, n: int) -> string {
    price := seed_price(seed)
    if n<=0 || n>INV_LIMIT || price<=0 { return "Not a valid seed order" }
    crop:=seed_crop(seed)
    if crop==.None { return "Not a valid seed order" }
    if g.level<crop_unlock(crop) { return "Upgrade your farm first" }
    if !can_plant_crop(crop,g.day,g.level) { return "Out of season" }
    if g.inv[seed]>INV_LIMIT-n { return "Bag is full" }
    if g.coins<price*n { return "Not enough coins" }
    return ""
}

buy_seed :: proc(g:^Game, seed:Item, n:=1) -> bool {
    reason := seed_reason(g,seed,n)
    if reason!="" { tell(g,reason); return false }
    if !give(g,seed,n) { return false }
    g.coins -= seed_price(seed)*n
    tell(g,"Seeds added to your bag.")
    return true
}

animal_reason :: proc(g:^Game, beast:Beast) -> string {
    price := animal_price(beast)
    if price<=0 { return "Not a valid animal order" }
    if g.level<beast_unlock(beast) { return "Upgrade your farm first" }
    if beast_count(g,beast)>=beast_capacity(g.level) {return "No room in the enclosure"}
    if beast_count(g,.None)==0 {return "Farm animal cap reached (20)"}
    if g.coins<price { return "Not enough coins" }
    return ""
}

trade_seed_budget_low :: proc(g:^Game,funds:int)->bool {
    if !farm_seed_purse_short(g,funds) || farm_chest_plantable_seed(g)!=.None {return false}
    for seed in TRADE_SEEDS {
        if g.inv[seed]>0 && can_plant_crop(seed_crop(seed),g.day,g.level) {return false}
    }
    for i in 0..<plot_capacity(g.level) {
        if g.plots[i].crop!=.None {return false}
    }
    return true
}

buy_animal :: proc(g:^Game, beast:Beast) -> bool {
    reason := animal_reason(g,beast)
    if reason!="" { tell(g,reason); return false }
    missing:=animal_last_slot_missing(g,beast)
    if !add_animal(g,beast) { return false }
    g.coins -= animal_price(beast)
    if missing!=.None {
        tell(g,animal_last_slot_copy(missing,g.vi_ui,true))
    } else if trade_seed_budget_low(g,g.coins) {
        tell(g,"Animal bought. Your seed budget is low.")
    } else {
        tell(g,"Your new animal is waiting at the farm.")
    }
    return true
}

trade_sale_reason :: proc(g:^Game, item:Item, n,quote:int) -> string {
    if n<=0 || n>INV_LIMIT || quote<=0 || !has(g,item,n) {
        return "You do not have that amount to sell"
    }
    if g.coins<0 || g.coins>TRADE_COIN_LIMIT || quote>(TRADE_COIN_LIMIT-g.coins)/n {
        return "Your coin pouch is full"
    }
    return ""
}

sell_reason :: proc(g:^Game, item:Item, n:int) -> string {
    return trade_sale_reason(g,item,n,sell_price(g,item))
}

trade_do_sale :: proc(g:^Game, item:Item,n,quote:int) -> bool {
    reason:=trade_sale_reason(g,item,n,quote)
    if reason!="" { tell(g,reason); return false }
    if !spend(g,item,n) { return false }
    g.coins += quote*n
    return true
}

sell :: proc(g:^Game, item:Item, n:=1) -> bool {
    if !trade_do_sale(g,item,n,sell_price(g,item)) { return false }
    tell(g,"Goods sold at today's market rate.")
    return true
}

TRADE_SPECIAL_MAX_BONUS :: 6
special_item :: proc(g:^Game) -> Item {
    count:=1
    if g.level>=2 { count=2 }
    if g.level>=4 { count=3 }
    return TRADE_RECIPES[(max(1,g.day)-1)%count].output
}

special_quote :: proc(g:^Game) -> int {
    normal:=sell_price(g,special_item(g))
    return normal+clamp(normal/10,1,TRADE_SPECIAL_MAX_BONUS)
}

sell_special :: proc(g:^Game,item:Item,n:=1) -> bool {
    if item!=special_item(g) { tell(g,"That dish is not today's special."); return false }
    if n<1 || n>TRADE_BATCH {tell(g,"Invalid special quantity.");return false}
    if !trade_do_sale(g,item,n,special_quote(g)) { return false }
    tell(g,"Faye bought today's prepared special.")
    return true
}

material_reason :: proc(g:^Game, materials:[3]Trade_Material, n:int) -> string {
    for m in materials {
        if m.item!=.None && !has(g,m.item,m.count*n) { return "Missing materials" }
    }
    return ""
}

trade_consume :: proc(g:^Game, materials:[3]Trade_Material, n:int) {
    for m in materials {
        if m.item!=.None { _=spend(g,m.item,m.count*n) }
    }
}

upgrade_reason :: proc(g:^Game) -> string {
    if g.level<0 || g.level>=len(TRADE_UPGRADES) { return "Farm is fully upgraded" }
    u := TRADE_UPGRADES[g.level]
    if g.coins<scaled_trade_price(u.coins) { return "Not enough coins" }
    return material_reason(g,u.materials,1)
}

upgrade :: proc(g:^Game) -> bool {
    reason := upgrade_reason(g)
    if reason!="" { tell(g,reason); return false }
    u := TRADE_UPGRADES[g.level]
    g.coins -= scaled_trade_price(u.coins)
    trade_consume(g,u.materials,1)
    g.level += 1
    tell(g,"Farm upgraded! New land and stock are unlocked.")
    return true
}

recipe_reason :: proc(g:^Game, recipe:Trade_Recipe, n:int) -> string {
    if n<=0 || n>INV_LIMIT { return "Not a valid recipe order" }
    if g.level<recipe.level { return "Upgrade your farm first" }
    if g.inv[recipe.output]>INV_LIMIT-n { return "Bag is full" }
    return material_reason(g,recipe.materials,n)
}

craft :: proc(g:^Game, output:Item, n:=1,variant:=Trade_Recipe_Variant.Standard) -> bool {
    if variant==.Save_Seeds && g.panel!=.Processor {tell(g,"Use the Farm Workshop to keep seeds.");return false}
    recipe,found:=trade_recipe_definition(output,variant)
    if !found {tell(g,"That recipe is not in the cookbook.");return false}
    reason:=recipe_reason(g,recipe,n)
    if reason!="" {tell(g,reason);return false}
    if !give(g,output,n) {return false}
    trade_consume(g,recipe.materials,n)
    tell(g,"Your batch is ready.")
    return true
}

Trade_Row :: struct {
    title, detail: cstring,
    item: Item,
    beast: Beast,
    reason: string,
    action: cstring,
    count: int,
    alert: cstring,
    variant: Trade_Recipe_Variant,
}
Trade_Menu :: struct {
    title, flavor: cstring,
    rows: [len(ITEM_NAMES)]Trade_Row,
    count: int,
}
Trade_Row_Kind :: enum { None, Item, Beast, Upgrade, Unlock_Preview, Recipe_Preview, Special, Alternate_Recipe, Courier_Deed, Market_Supply }
Trade_Row_Key :: struct { kind: Trade_Row_Kind, item: Item, beast: Beast, level: int }
Trade_Receipt_Kind :: enum {None, Buy, Sell, Stock, Craft, Upgrade, Barter, Seed_Bundle, Buyback}
Trade_Receipt :: struct {
    kind: Trade_Receipt_Kind,
    item: Item,
    beast,blocked_species: Beast,
    count, unit, total, stock, level, sponsor_units: int,
}
Trade_Market_Filter :: enum { All,Harvest,Pen,Prepared }
Trade_View :: struct {
    panel: Panel,
    filter: Trade_Market_Filter,
    show_quotes, surplus_only: bool,
    offset,focus: int,
    key: Trade_Row_Key,
    enter_held: bool,
    receipt: Trade_Receipt,
    refusal: string,
    buyback: Market_Buyback,
    paired: Paired_Workshop,
}
trade_view: Trade_View
Trade_Painted_Quantity :: struct {panel:Panel,want:int}
@(private) trade_painted_quantity:Trade_Painted_Quantity
TRADE_QUANTITY_CHANGED :: "Quantity changed; review the offer, then choose again."

shop_reset :: proc() {trade_view={focus=-1};trade_painted_quantity={}}

trade_quote_changed :: proc(g:^Game,current:^Trade_Menu,filter:Trade_Market_Filter,target,want:int,shown:Trade_Painted_Quantity,surplus_only:=false)->bool {
    if !(g.panel==.Seeds || g.panel==.Market || g.panel==.Processor || g.panel==.Recipes) ||
        target<0 || target>=current.count || shown.panel!=g.panel ||
        shown.want<=0 || shown.want==want {return false}
    // Only on an activation plus a newly changed modifier. The idle path still
    // builds no menu, and pre-held Shift/RT never enters this branch.
    previous:=trade_menu(g,shown.want,filter,surplus_only)
    if target>=previous.count {return true}
    old,new:=previous.rows[target],current.rows[target]
    return trade_row_key(g.panel,&previous,target,g.level)!=trade_row_key(g.panel,current,target,g.level) ||
        old.count!=new.count || (old.reason=="")!=(new.reason=="")
}

trade_ingredients :: proc(g:^Game, materials:[3]Trade_Material,n:=1) -> cstring {
    a,b,c := materials[0],materials[1],materials[2]
    if c.item!=.None {
        return fmt.ctprintf("%s %d/%d  |  %s %d/%d  |  %s %d/%d",item_name(a.item),g.inv[a.item],a.count*n,item_name(b.item),g.inv[b.item],b.count*n,item_name(c.item),g.inv[c.item],c.count*n)
    }
    return fmt.ctprintf("%s %d/%d  |  %s %d/%d",item_name(a.item),g.inv[a.item],a.count*n,item_name(b.item),g.inv[b.item],b.count*n)
}

trade_push :: proc(m:^Trade_Menu, row:Trade_Row) {
    if m.count<len(m.rows) { m.rows[m.count]=row; m.count+=1 }
}

TRADE_BATCH :: 5
Trade_Batch_Limits :: struct { supply,room:int }

trade_seed_limits :: proc(g:^Game,i:Item) -> Trade_Batch_Limits {
    price:=seed_price(i)
    if price<=0 { return {} }
    return {max(0,g.coins/price),max(0,INV_LIMIT-g.inv[i])}
}

trade_stock_limits :: proc(g:^Game,i:Item,quote:int) -> Trade_Batch_Limits {
    if quote<=0 || g.coins<0 || g.coins>TRADE_COIN_LIMIT || !has(g,i,0) { return {} }
    return {max(0,g.inv[i]),(TRADE_COIN_LIMIT-g.coins)/quote}
}

trade_craft_limits :: proc(g:^Game,recipe:Trade_Recipe) -> Trade_Batch_Limits {
    supply:=INV_LIMIT
    for m in recipe.materials {
        if m.item!=.None { supply=min(supply,g.inv[m.item]/m.count) }
    }
    return {max(0,supply),max(0,INV_LIMIT-g.inv[recipe.output])}
}

trade_batch_count :: proc(limits:Trade_Batch_Limits,want:int) -> int {
    // Invalid single actions still get their existing precise reason, never a zero-size order.
    return clamp(min(limits.supply,limits.room),1,max(1,want))
}

trade_seed_count :: proc(g:^Game,i:Item,want:int) -> int {
    return trade_batch_count(trade_seed_limits(g,i),want)
}
trade_stock_count :: proc(g:^Game,i:Item,want:int,quote:int) -> int {
    return trade_batch_count(trade_stock_limits(g,i,quote),want)
}
trade_craft_count :: proc(g:^Game,recipe:Trade_Recipe,want:int) -> int {
    return trade_batch_count(trade_craft_limits(g,recipe),want)
}

trade_batch_max :: proc(limits:Trade_Batch_Limits) -> int {
    return clamp(min(limits.supply,limits.room),0,TRADE_BATCH)
}
trade_batch_hint :: proc(limits:Trade_Batch_Limits,supply_label,room_label:cstring) -> cstring {
    max_batch:=trade_batch_max(limits)
    if max_batch>=TRADE_BATCH { return "Shift max 5" }
    label:=supply_label if limits.supply<=limits.room else room_label
    if limits.supply==limits.room {
        return fmt.ctprintf("Shift max %d (%s, %s)",max_batch,supply_label,room_label)
    }
    return fmt.ctprintf("Shift max %d (%s)",max_batch,label)
}

trade_seed_window :: proc(crop:Crop) -> cstring {
    when_c:=CROP_RULES[crop].season_required
    if when_c<0 { return "Year-round" }
    labels:=[4]cstring{"Spring","Summer","Fall","Winter"}
    return labels[when_c] if when_c<len(labels) else "Unavailable"
}

trade_hotbar_slot :: proc(g:^Game,item:Item) -> int {
    if item==.None { return -1 }
    if g.tool_pin==.None && hotbar_at(g,g.slot)==item { return g.slot }
    for i in 1..<len(TOOL_ITEMS) {
        if hotbar_at(g,i)==item { return i }
    }
    return -1
}

trade_item_caption :: proc(g:^Game,item:Item) -> cstring {
    slot:=trade_hotbar_slot(g,item)
    if slot<0 { return item_name(item) }
    if g.tool_pin==.None && g.slot==slot { return fmt.ctprintf("%s [key %d equipped]",item_name(item),slot+1) }
    return fmt.ctprintf("%s [key %d]",item_name(item),slot+1)
}

trade_rare_seed_tip :: proc(g:^Game,item:Item) -> cstring {
    if !has(g,item,1) || crop_unlock(seed_crop(item))<2 || trade_hotbar_slot(g,item)>=0 { return nil }
    return "Own this seed? Focus it in Bag (I), then Shift+2-9 assigns a numbered hotbar key."
}

trade_seed_view_tip :: proc(g:^Game,item:Item,receipt:Trade_Receipt) -> cstring {
    tip:=trade_rare_seed_tip(g,item)
    if tip!=nil { return tip }
    if receipt.kind==.Buy && receipt.stock==receipt.count {
        tip=trade_rare_seed_tip(g,receipt.item)
    }
    return tip
}

trade_seed_rows :: proc(g:^Game, m:^Trade_Menu,want:int) {
    for i in TRADE_SEEDS {
        limits:=trade_seed_limits(g,i)
        n:=trade_batch_count(limits,want)
        action:=fmt.ctprintf("Buy %d  |  %d g",n,seed_price(i)*n)
        crop:=seed_crop(i)
        batch:=trade_seed_offer_hint(g,crop,limits)
        detail:=fmt.ctprintf("%d g each  |  Bag: %d  |  %s Lv.%d  |  %s",seed_price(i),g.inv[i],trade_seed_window(crop),crop_unlock(crop),batch)
        trade_push(m,{trade_item_caption(g,i),detail,i,.None,seed_reason(g,i,n),action,n,nil,.Standard})
    }
}

trade_animal_rows :: proc(g:^Game, m:^Trade_Menu) {
    for b in TRADE_STOCK {
        rule:=BEAST_RULES[b]
        detail:=fmt.ctprintf("Farm Lv.%d  |  %s -> %s  |  Pen %d/%d",rule.unlock_level,trade_item_caption(g,rule.food),trade_item_caption(g,rule.product),beast_count(g,b),beast_capacity(g.level))
        price:=animal_price(b)
        reason:=animal_reason(g,b)
        action:=fmt.ctprintf("Buy  |  %d g",price)
        if reason=="" {
            missing:=animal_last_slot_missing(g,b)
            if missing!=.None {
                action=fmt.ctprintf("Buy %d g | Last slot",price)
                detail=fmt.ctprintf("%s",animal_last_slot_copy(missing,false,false))
            } else if trade_seed_budget_low(g,g.coins-price) {
                action=fmt.ctprintf("Buy  |  %d g  |  Low seed budget",price)
            }
        }
        trade_push(m,{beast_name(b),detail,.None,b,reason,action,1,nil,.Standard})
    }
}

Trade_Keep :: struct { upgrade,recipe,starter,spare:int }
trade_keep_advice :: proc(g:^Game,item:Item) -> Trade_Keep {
    a: Trade_Keep
    if !has(g,item,0) { return a }
    if g.level>=0 && g.level<len(TRADE_UPGRADES) {
        for m in TRADE_UPGRADES[g.level].materials {
            if m.item==item { a.upgrade += m.count }
        }
    }
    for recipe in TRADE_RECIPES {
        if g.level<recipe.level { continue }
        for m in recipe.materials {
            if m.item==item { a.recipe=max(a.recipe,m.count) }
        }
    }
    if g.level==0 && item==.Wheat { a.starter=1 }
    a.spare=max(0,g.inv[item]-a.upgrade-a.recipe-a.starter)
    return a
}

trade_keep_label :: proc(g:^Game,item:Item) -> cstring {
    a:=trade_keep_advice(g,item)
    if a.upgrade+a.recipe+a.starter==0 {
        return fmt.ctprintf("Optional: no reserve suggested here  |  %d %s available to sell",a.spare,item_name(item))
    }
    return fmt.ctprintf("Optional keep: %d upgrade + %d recipe + %d starter feed  |  %d spare",a.upgrade,a.recipe,a.starter,a.spare)
}

Trade_Channel_Quotes :: struct { market,faye:int }
Trade_Quote_Preview :: struct {
    item: Item,
    yesterday,today,next: int,
    has_yesterday,has_next,after_sleep: bool,
}

trade_quote_preview :: proc(g:^Game,item:Item) -> Trade_Quote_Preview {
    if g.panel!=.Market || !playable_day(g.day) || !has(g,item,1) { return {} }
    today:=sell_price(g,item)
    if today<=0 { return {} }
    p:=Trade_Quote_Preview{item=item,today=today}
    if next:=playable_day_after(g.day,1); next>0 {
        p.has_next=true
        p.next=market_quote(item,next)
        p.after_sleep=night(g.clock) && p.next!=today
    }
    if g.day>1 {
        p.yesterday=market_quote(item,g.day-1)
        p.has_yesterday=true
    }
    return p
}

trade_quote_preview_label :: proc(p:Trade_Quote_Preview) -> cstring {
    if p.item==.None { return "Focus or hover an owned Market good to see its quotes." }
    then:cstring="n/a"
    if p.has_yesterday { then=fmt.ctprintf("%d g",p.yesterday) }
    if !p.has_next {
        return fmt.ctprintf("%s  |  Yesterday %s  |  Today %d g  |  Final day",item_name(p.item),then,p.today)
    }
    next_label:cstring="Next dawn (projected)"
    if p.after_sleep { next_label="After sleep (projected)" }
    change:=p.next-p.today
    movement:cstring="unchanged"
    if change!=0 { movement=fmt.ctprintf("%+d",change) }
    return fmt.ctprintf("%s  |  Yesterday %s  |  Today %d g  |  %s %d g (%s)",item_name(p.item),then,p.today,next_label,p.next,movement)
}

trade_channel_quotes :: proc(g:^Game,item:Item) -> Trade_Channel_Quotes {
    q:=Trade_Channel_Quotes{market=sell_price(g,item)}
    if item==special_item(g) { q.faye=special_quote(g) }
    return q
}

trade_item_category :: proc(item:Item) -> Trade_Market_Filter {
    #partial switch item {
    case .Wheat,.Berry,.Melon,.Pumpkin,.Snow_Turnip,.Sunflower,.Moon_Plum: return .Harvest
    case .Egg,.Duck_Egg,.Milk,.Wool,.Honey,.Fertilizer: return .Pen
    case .Bread,.Cheese,.Wool_Cake,.Berry_Tart,.Sunflower_Crunch,.Moon_Preserve: return .Prepared
    }
    return .All
}

trade_filter_label :: proc(filter:Trade_Market_Filter) -> cstring {
    switch filter {
    case .All: return "All"
    case .Harvest: return "Harvest"
    case .Pen: return "Pen goods"
    case .Prepared: return "Prepared"
    }
    return "All"
}

trade_filter_step :: proc(filter:Trade_Market_Filter,delta:int) -> Trade_Market_Filter {
    return Trade_Market_Filter((int(filter)+4+(delta%4))%4)
}

trade_sale_rows :: proc(g:^Game, m:^Trade_Menu,want:int,filter:=Trade_Market_Filter.All,surplus_only:=false) {
    for i in Item {
        if filter!=.All && trade_item_category(i)!=filter { continue }
        channels:=trade_channel_quotes(g,i)
        quote:=channels.market
        if quote<=0 || g.inv[i]<=0 { continue }
        limits:=trade_stock_limits(g,i,quote)
        if surplus_only {limits.supply=min(limits.supply,market_surplus_count(g,i))}
        n:=trade_batch_count(limits,want)
        reason:=sell_reason(g,i,n)
        if surplus_only && limits.supply<=0 {reason=MARKET_SURPLUS_EMPTY}
        stock:=fmt.ctprintf("Bag: %d",g.inv[i])
        action:cstring
        if reason=="" {
            stock=fmt.ctprintf("Bag: %d -> %d",g.inv[i],g.inv[i]-n)
            action=fmt.ctprintf("Sell %d  |  +%d g total",n,quote*n)
        }
        quote_label:=fmt.ctprintf("%d g each",quote)
        if channels.faye>0 { quote_label=fmt.ctprintf("%d g Market / %d g Faye",quote,channels.faye) }
        trend:=market_trend(i,g.day)
        peak:=market_peak_label(i,g.day)
        detail:=fmt.ctprintf("%s  |  %s  |  %s%s",quote_label,stock,trend,peak)
        if trade_batch_max(limits)<TRADE_BATCH {
            detail=fmt.ctprintf("%s  |  %s  |  %s%s  |  %s",quote_label,stock,trend,peak,trade_batch_hint(limits,"stock","coin pouch"))
        }
        if surplus_only {detail=fmt.ctprintf("Spare %d | %s",limits.supply,detail)}
        trade_push(m,{trade_item_caption(g,i),detail,i,.None,reason,action,n,nil,.Standard})
    }
}

trade_material_deficits :: proc(g:^Game, materials:[3]Trade_Material,n:int) -> [3]int {
    result:[3]int
    for m,i in materials {
        if m.item!=.None { result[i]=max(0,m.count*n-g.inv[m.item]) }
    }
    return result
}

trade_missing_label :: proc(g:^Game, materials:[3]Trade_Material,n:int) -> cstring {
    short:=trade_material_deficits(g,materials,n)
    parts:[3]cstring
    names:=0
    for count,i in short {
        if count==0 { continue }
        parts[names]=fmt.ctprintf("%d %s",count,item_name(materials[i].item))
        names+=1
    }
    switch names {
    case 1: return fmt.ctprintf("Need %s",parts[0])
    case 2: return fmt.ctprintf("Need %s, %s",parts[0],parts[1])
    case 3: return fmt.ctprintf("Need %s, %s, %s",parts[0],parts[1],parts[2])
    }
    return nil
}

trade_recipe_row :: proc(g:^Game,m:^Trade_Menu,want:int,r:Trade_Recipe,variant:Trade_Recipe_Variant) {
    n:=1
    limits:=trade_craft_limits(g,r)
    if g.panel==.Processor {n=trade_batch_count(limits,want)}
    reason:=recipe_reason(g,r,n)
    if g.panel==.Recipes {
        reason="Workshop only"
        if g.level<r.level {reason="Upgrade your farm first"}
    }
    title:=fmt.ctprintf("%s   |   Level %d",trade_item_caption(g,r.output),r.level)
    if variant==.Egg_Free {title="Cheese without eggs | Level 2"}
    action:=fmt.ctprintf("Craft %d",n)
    alert:cstring
    if reason=="Missing materials" {alert=trade_missing_label(g,r.materials,n)}
    detail:=trade_ingredients(g,r.materials,n)
    if g.panel==.Processor && g.level>=r.level {
        detail=fmt.ctprintf("%s  |  %s",detail,trade_batch_hint(limits,"ingredients","bag room"))
    }
    trade_push(m,{title,detail,r.output,.None,reason,action,n,alert,variant})
}

trade_recipe_rows :: proc(g:^Game,m:^Trade_Menu,want:int) {
    for recipe in TRADE_RECIPES {trade_recipe_row(g,m,want,recipe,.Standard)}
    workshop_seed_keep_rows(g,m,want)
    if g.panel==.Processor {trade_recipe_row(g,m,want,EGG_FREE_CHEESE,.Egg_Free)}
}

trade_special_row :: proc(g:^Game,m:^Trade_Menu,want:int) {
    item:=special_item(g)
    quote:=special_quote(g)
    normal:=sell_price(g,item)
    title:=fmt.ctprintf("Today's special: %s",trade_item_caption(g,item))
    detail:=fmt.ctprintf("%d g Faye  |  %d g Market  |  +%d g per dish  |  Bag: %d",quote,normal,quote-normal,g.inv[item])
    n:=trade_stock_count(g,item,clamp(want,1,TRADE_BATCH),quote)
    reason:=trade_sale_reason(g,item,n,quote)
    action:cstring
    alert:cstring
    if reason=="" { action=fmt.ctprintf("Sell %d  |  +%d g",n,quote*n) }
    if g.inv[item]<=0 { alert="Bring one prepared dish" }
    trade_push(m,{title,detail,item,.None,reason,action,n,alert,.Standard})
}

trade_menu :: proc(g:^Game,want:=1,filter:=Trade_Market_Filter.All,surplus_only:=false) -> Trade_Menu {
    m: Trade_Menu
    #partial switch g.panel {
    case .Seeds:
        m.title="Seed Stand"; m.flavor="Alba: A good harvest starts with one seed."
        trade_seed_rows(g,&m,want)
        trade_push(&m,seed_bundle_row(g))
        trade_push(&m,seed_barter_row(g))
    case .Animals:
        m.title="Animal Market"; m.flavor="Rowan: Keep a few coins for seeds after buying feed and stock."
        trade_animal_rows(g,&m)
    case .Market:
        m.title="Harvest Exchange"; m.flavor="Nell: Today's prices are posted below."
        trade_sale_rows(g,&m,want,filter,surplus_only)
        if filter==.All {
            offer:=market_supply_offer(g)
            if offer.item!=.None {trade_push(&m,market_supply_row(offer))}
        }
    case .Tools:
        m.title="Land Office"; m.flavor="Ellis: A larger farm takes good work, not just coins."
        if g.level>=0 && g.level<len(TRADE_UPGRADES) {
            u:=TRADE_UPGRADES[g.level]
            trade_push(&m,{fmt.ctprintf("%s    (%d g)",u.title,scaled_trade_price(u.coins)),trade_ingredients(g,u.materials),.None,.None,upgrade_reason(g),"Upgrade",1,nil,.Standard})
            unlocked:=trade_upgrade_unlocks(g.level+1)
            trade_push(&m,{fmt.ctprintf("Level %d unlocks | %d plots",unlocked.level,unlocked.plots),
                trade_unlock_names(unlocked),.None,.None,"Preview",nil,1,nil,.Standard})
            deed:=courier_deed_quote(g)
            if deed.item!=.None {trade_push(&m,courier_deed_row(deed))}
        }
    case .Recipes, .Processor:
        m.title="Farm Workshop"; m.flavor="Make goods here and sell them at the Harvest Exchange."
        if g.panel==.Recipes {
            m.title="Cookbook Stall"; m.flavor="Faye: I'll pay a little extra for today's dish."
            trade_special_row(g,&m,want)
        }
        trade_recipe_rows(g,&m,want)
    }
    return m
}

TRADE_CREAM :: rl.Color{244,235,211,255}
TRADE_INK   :: rl.Color{59,47,42,255}
TRADE_PINE  :: rl.Color{43,58,46,255}
TRADE_AMBER :: rl.Color{232,163,61,255}
TRADE_MOSS  :: rl.Color{123,160,91,255}
TRADE_CLAY  :: rl.Color{166,70,60,255}
TRADE_ROW_H :: f32(55)

trade_rect :: proc() -> rl.Rectangle {
    w := min(f32(770),f32(rl.GetScreenWidth())-28)
    h := min(f32(516),f32(rl.GetScreenHeight())-28)
    return {(f32(rl.GetScreenWidth())-w)/2,(f32(rl.GetScreenHeight())-h)/2,w,h}
}
trade_text :: proc(label:cstring,x,y:f32,size:c.int,color:rl.Color) {
    rl.DrawText(label,c.int(x),c.int(y),size,color)
}
trade_rows_visible :: proc(r:rl.Rectangle) -> int { return max(1,int((r.height-160)/TRADE_ROW_H)) }
trade_row_rect :: proc(r:rl.Rectangle, slot:int) -> rl.Rectangle {
    return {r.x+22,r.y+119+f32(slot)*TRADE_ROW_H,r.width-44,49}
}
trade_close_rect :: proc(r:rl.Rectangle) -> rl.Rectangle { return {r.x+r.width-57,r.y+17,36,34} }

trade_filter_rect :: proc(r:rl.Rectangle,filter:Trade_Market_Filter) -> rl.Rectangle {
    return {r.x+168+f32(int(filter))*88,r.y+82,84,26}
}

trade_quote_chip :: proc(r:rl.Rectangle) -> rl.Rectangle {
    return {r.x+r.width-160,r.y+17,97,34}
}

trade_quote_toggle :: proc(view:^Trade_View,r:rl.Rectangle,pressed,clicked:bool,pointer:rl.Vector2) -> bool {
    if view.panel!=.Market { return false }
    if !pressed && !(clicked && rl.CheckCollisionPointRec(pointer,trade_quote_chip(r))) { return false }
    view.show_quotes=!view.show_quotes
    return true
}

trade_draw_quote_chip :: proc(r:rl.Rectangle,enabled,vi,pad:bool) {
    chip:=trade_quote_chip(r)
    fg,bg:=TRADE_PINE,rl.Color{231,219,186,255}
    if rl.CheckCollisionPointRec(rl.GetMousePosition(),chip) { bg={227,207,151,255} }
    if enabled { fg,bg=TRADE_CREAM,TRADE_PINE }
    rl.DrawRectangleRounded(chip,0.26,5,bg)
    menu_input_draw(trade_quote_chip_copy(pad),vi,chip.x+10,
        chip.y+(5 if vi else 10),i32(chip.width)-20,15,fg)
}

trade_draw_filters :: proc(r:rl.Rectangle,selected:Trade_Market_Filter) {
    for filter in Trade_Market_Filter {
        chip:=trade_filter_rect(r,filter)
        fg,bg:=TRADE_PINE,rl.Color{231,219,186,255}
        if rl.CheckCollisionPointRec(rl.GetMousePosition(),chip) { bg={227,207,151,255} }
        if filter==selected { fg,bg=TRADE_CREAM,TRADE_PINE }
        rl.DrawRectangleRounded(chip,0.26,5,bg)
        title:=trade_filter_label(filter)
        x:=chip.x+(chip.width-f32(rl.MeasureText(title,15)))/2
        trade_text(title,x,chip.y+5,15,fg)
    }
}

trade_modifier :: proc() -> int {
    if bulk_held() { return TRADE_BATCH }
    return 1
}

trade_focus_step :: proc(view:^Trade_View,count,shown,step:int) {
    if count<=0 { view.focus=-1; view.offset=0; return }
    if step!=0 {
        if view.focus<0 { view.focus=view.offset if step>0 else min(count-1,view.offset+shown-1) }
        else { view.focus=clamp(view.focus+step,0,count-1) }
        if view.focus<view.offset { view.offset=view.focus }
        if view.focus>=view.offset+shown { view.offset=view.focus-shown+1 }
    } else if view.focus>=count { view.focus=count-1 }
    view.offset=clamp(view.offset,0,max(0,count-shown))
}

trade_row_key :: proc(panel:Panel,menu:^Trade_Menu,index,level:int) -> Trade_Row_Key {
    if index<0 || index>=menu.count { return {} }
    row:=menu.rows[index]
    #partial switch panel {
    case .Animals: return {kind=.Beast,beast=row.beast}
    case .Tools: return {kind=.Courier_Deed if row.item!=.None else (.Upgrade if index==0 else .Unlock_Preview),item=row.item,level=level}
    case .Recipes: return {kind=.Special if index==0 else .Recipe_Preview,item=row.item}
    case .Processor: return {kind=.Alternate_Recipe if row.variant!=.Standard else .Item,item=row.item}
    case .Market: return {kind=.Market_Supply if row.item==.None else .Item,item=row.item}
    case .Seeds: return {kind=.Item,item=row.item}
    }
    return {}
}

trade_focus_clear :: proc(view:^Trade_View) {
    view.focus=-1
    view.key={}
}

trade_focus_select :: proc(view:^Trade_View,menu:^Trade_Menu,index,level:int) {
    view.key=trade_row_key(view.panel,menu,index,level)
    view.focus=index if view.key.kind!=.None else -1
}

trade_focus_reconcile :: proc(view:^Trade_View,menu:^Trade_Menu,shown,level:int) {
    view.offset=clamp(view.offset,0,max(0,menu.count-shown))
    if view.key.kind==.None { trade_focus_clear(view); return }
    for i in 0..<menu.count {
        if trade_row_key(view.panel,menu,i,level)!=view.key { continue }
        view.focus=i
        if i<view.offset { view.offset=i }
        if i>=view.offset+shown { view.offset=i-shown+1 }
        return
    }
    // Same array index can now be a different item; require deliberate refocus.
    trade_focus_clear(view)
}

trade_prepare_focus :: proc(view:^Trade_View,menu:^Trade_Menu,shown,level,scroll,steer:int) {
    trade_focus_reconcile(view,menu,shown,level)
    old:=view.offset
    view.offset=clamp(view.offset-scroll,0,max(0,menu.count-shown))
    if view.offset!=old { trade_focus_clear(view) }
    if steer!=0 {
        trade_focus_step(view,menu.count,shown,steer)
        trade_focus_select(view,menu,view.focus,level)
    }
}

trade_activation :: proc(clicked,enter:bool,mouse_row,focus,count:int) -> int {
    target:=-1
    if clicked { target=mouse_row }
    else if enter { target=focus }
    return target if target>=0 && target<count else -1
}

trade_activate_receipt :: proc(g:^Game,row:Trade_Row) -> Trade_Receipt {
    if row.reason!="" { tell(g,row.reason); return {} }
    before:=g.coins
    r:=Trade_Receipt{item=row.item,beast=row.beast,count=row.count}
    #partial switch g.panel {
    case .Seeds:
        if row.item==.None {
            o:=seed_bundle_offer(g)
            if row.count!=1 || !seed_bundle_buy(g) {return {}}
            r.kind=.Seed_Bundle
            r.item=o.seasonal
            r.count=SEED_BUNDLE_TOTAL
            r.total=g.coins-before
            return r
        }
        if row.item==.Wheat {
            if row.count!=1 || !seed_barter(g) {return {}}
            r.kind=.Barter
            r.item=.Wheat_Seed
            r.stock=g.inv[.Wheat_Seed]
            return r
        }
        if !buy_seed(g,row.item,row.count) { return {} }
        r.kind=.Buy
    case .Animals:
        missing:=animal_last_slot_missing(g,row.beast)
        if !buy_animal(g,row.beast) { return {} }
        r.kind=.Stock
        r.stock=beast_count(g,row.beast)
        r.blocked_species=missing
    case .Market:
        if row.item==.None {
            o:=market_supply_offer(g)
            if row.count!=1 || !market_supply_buy(g) {return {}}
            r.kind=.Buy;r.item=o.item;r.stock=g.inv[o.item];r.total=-o.price;r.unit=o.price
            return r
        }
        if !sell(g,row.item,row.count) { return {} }
        r.kind=.Sell
    case .Tools:
        if row.item!=.None {
            q:=courier_deed_quote(g)
            if !courier_deed_buy(g,row.item) {return {}}
            r.sponsor_units=q.order_units
        } else if !upgrade(g) { return {} }
        r.kind=.Upgrade
        r.stock=plot_capacity(g.level)
        r.level=g.level
    case .Processor:
        if !craft(g,row.item,row.count,row.variant) { return {} }
        r.kind=.Craft
    case .Recipes:
        if !sell_special(g,row.item,row.count) { return {} }
        r.kind=.Sell
    }
    if r.kind==.None { return {} }
    if r.kind!=.Stock && r.kind!=.Upgrade { r.stock=g.inv[row.item] }
    r.total=g.coins-before
    r.unit=abs(r.total)/max(1,r.count)
    return r
}

trade_activate :: proc(g:^Game,row:Trade_Row) { _=trade_activate_receipt(g,row) }

trade_receipt_label :: proc(r:Trade_Receipt) -> cstring {
    switch r.kind {
    case .None: return nil
    case .Craft: return fmt.ctprintf("Crafted %d x %s | In bag: %d",r.count,item_name(r.item),r.stock)
    case .Stock: return fmt.ctprintf("Bought %s | Cost %d g | %d in pen",beast_name(r.beast),abs(r.total),r.stock)
    case .Upgrade:
        if r.sponsor_units>0 {return fmt.ctprintf("Farm level %d | Cost %d g | Courier used",r.level,abs(r.total))}
        return fmt.ctprintf("Farm level %d | Cost %d g | %d plots",r.level,abs(r.total),r.stock)
    case .Buyback: return fmt.ctprintf("Bought back %d %s | %d g",r.count,item_name(r.item),abs(r.total))
    case .Seed_Bundle: return fmt.ctprintf("Bought 3 wheat seeds + 2 %s | %d g",item_name(r.item),abs(r.total))
    case .Barter: return fmt.ctprintf("Exchanged 2 wheat for 1 seed | In bag: %d seeds",r.stock)
    case .Buy,.Sell:
        return fmt.ctprintf("%s %d x %s  |  %d g/unit  |  Total %+d g  |  bag %d",
            "Bought" if r.kind==.Buy else "Sold",r.count,item_name(r.item),r.unit,r.total,r.stock)
    }
    return nil
}

trade_dispatch :: proc(g:^Game,view:^Trade_View,menu:^Trade_Menu,shown,want:int,clicked,enter_pressed,enter_down:bool,mouse_row:int) -> (receipt:Trade_Receipt) {
    enter:=enter_pressed && !view.enter_held
    view.enter_held=enter_down || enter_pressed
    target:=trade_activation(clicked,enter,mouse_row,view.focus,menu.count)
    if target<0 { return }
    view.buyback.armed=false
    trade_focus_select(view,menu,target,g.level)
    row:=menu.rows[target]
    if g.panel==.Market && view.surplus_only && row.item!=.None && row.count>market_surplus_count(g,row.item) {
        view.refusal=MARKET_SURPLUS_EMPTY
        return
    }
    receipt=trade_activate_receipt(g,row)
    if receipt.kind!=.None {
        view.receipt=receipt
        view.buyback={}
        if g.panel==.Market && receipt.kind==.Sell {view.buyback={sale=receipt,day=g.day}}
        view.refusal=""
    } else {
        view.refusal=row.reason if row.reason!="" else "Offer changed; choose the row again."
    }
    after:=trade_menu(g,want,view.filter,view.surplus_only)
    trade_focus_reconcile(view,&after,shown,g.level)
    return
}

trade_filter_set :: proc(view:^Trade_View,g:^Game,shown,want:int,filter:Trade_Market_Filter) {
    if filter==view.filter { return }
    view.filter=filter
    view.refusal=""
    view.offset=0
    filtered:=trade_menu(g,want,filter,view.surplus_only)
    trade_focus_reconcile(view,&filtered,shown,g.level)
}

trade_filter_request :: proc(r:rl.Rectangle,current:Trade_Market_Filter,step:int,click:bool,pointer:rl.Vector2) -> (Trade_Market_Filter,bool) {
    if click {
        for filter in Trade_Market_Filter {
            if rl.CheckCollisionPointRec(pointer,trade_filter_rect(r,filter)) { return filter,true }
        }
    }
    if step!=0 { return trade_filter_step(current,step),true }
    return current,false
}

trade_needs_menu :: proc(click,accept,direction:bool,scroll:int)->bool {
    return click || accept || direction || scroll!=0
}

shop_update :: proc(g:^Game) -> (receipt:Trade_Receipt) {
    if trade_view.panel!=g.panel { trade_view={panel=g.panel,focus=-1} }
    want:=trade_modifier()
    r:=trade_rect()
    shown:=trade_rows_visible(r)
    click:=frame_mouse_pressed(.LEFT)
    p:=rl.GetMousePosition()
    if click && rl.CheckCollisionPointRec(p,trade_close_rect(r)) { g.panel=.None; shop_reset(); return }
    enter_pressed:=ui_accept()
    enter_down:=ui_accept_held()
    if g.panel==.Processor {
        pair_toggle:=rl.IsKeyPressed(.R) || pad_press(.LEFT_THUMB) ||
            (click && rl.CheckCollisionPointRec(p,paired_workshop_chip(r)))
        if pair_toggle {
            paired_workshop_open(&trade_view.paired)
            trade_view.enter_held=enter_down || enter_pressed
            return
        }
        if trade_view.paired.active {
            paired_workshop_step(g,&trade_view.paired,r,click,p,enter_pressed && !trade_view.enter_held)
            trade_view.enter_held=enter_down || enter_pressed
            return
        }
    }
    if g.panel==.Market {
        if market_buyback_valid(g,&trade_view) && (rl.IsKeyPressed(.BACKSPACE) || pad_press(.LEFT_THUMB) ||
            (click && rl.CheckCollisionPointRec(p,market_buyback_chip(r)))) {
            trade_view.enter_held=enter_down || enter_pressed
            return market_buyback_action(g,&trade_view)
        }
        if market_surplus_toggle(&trade_view,r,rl.IsKeyPressed(.R) || pad_press(.LEFT_TRIGGER_2),click,p) {
            trade_view.enter_held=enter_down || enter_pressed
            return
        }
        if trade_quote_toggle(&trade_view,r,rl.IsKeyPressed(.Q) || pad_press(.LEFT_TRIGGER_1),click,p) {
            trade_view.enter_held=enter_down || enter_pressed
            return
        }
        side:=int(ui_right())-int(ui_left())
        filter,picked:=trade_filter_request(r,trade_view.filter,side,click,p)
        if picked {
            trade_filter_set(&trade_view,g,shown,want,filter)
            trade_view.enter_held=enter_down || enter_pressed
            return
        }
    }
    scroll:=trade_wheel_steps(rl.GetMouseWheelMove())
    up,down:=ui_up(),ui_down()
    if !trade_needs_menu(click,enter_pressed,up||down,scroll) {
        trade_view.enter_held=enter_down
        return
    }
    m:=trade_menu(g,want,trade_view.filter,trade_view.surplus_only)
    if m.title==nil { return }
    steer:=int(down)-int(up)
    if trade_navigate_frame(&trade_view,&m,shown,g.level,scroll,steer,up || down,enter_pressed,enter_down) {
        return
    }
    mouse_row:=-1
    if click {
        for i in 0..<min(shown,m.count-trade_view.offset) {
            if rl.CheckCollisionPointRec(p,trade_row_rect(r,i)) { mouse_row=i+trade_view.offset; break }
        }
    }
    target:=trade_activation(click,enter_pressed && !trade_view.enter_held,mouse_row,trade_view.focus,m.count)
    if trade_quote_changed(g,&m,trade_view.filter,target,want,trade_painted_quantity,trade_view.surplus_only) {
        trade_view.enter_held=enter_down || enter_pressed
        trade_view.refusal=TRADE_QUANTITY_CHANGED
        return
    }
    return trade_dispatch(g,&trade_view,&m,shown,want,click,enter_pressed,enter_down,mouse_row)
}

trade_row_icon_item :: proc(panel:Panel,item:Item)->Item {
    if panel==.Seeds && seed_crop(item)!=.None {return item}
    if panel==.Market && market_outlook_sellable(item) {return item}
    if panel==.Processor && item==.Cheese {return item}
    return .None
}

// Reserve a left-hand lane only when the current label and detail still fit
// at their existing sizes. Never move the action rail or row hit box.
trade_draw_row_icon :: proc(rails:^Trade_Copy_Rails,row:Trade_Row,r:rl.Rectangle,item:Item) {
    if item==.None {return}
    title_size:=trade_fitted_size(row.title,rails.title,18)
    detail_size:=trade_fitted_size(row.detail,rails.detail,15)
    if title_size<=0 || (row.detail!=nil && detail_size<=0) {return}
    title_width:=rl.MeasureText(row.title,title_size)
    detail_width:=rl.MeasureText(row.detail,detail_size) if detail_size>0 else 0
    room:=min(rails.title-title_width,rails.detail-detail_width)
    shift:=item_icon_caption_offset(item,rails.left,r.y+12,0,room)
    rails.left+=shift
    rails.title-=i32(shift)
    rails.detail-=i32(shift)
}

trade_draw_row :: proc(row:Trade_Row,r:rl.Rectangle,focused:bool,barter_vi:bool,wheat:int,bundle:Seed_Bundle_Offer,deed:Courier_Deed,supply:Market_Supply_Offer,vi:bool,icon:Item) {
    hot:=rl.CheckCollisionPointRec(rl.GetMousePosition(),r)
    color:=rl.Color{231,219,186,255}
    if (hot || focused) && row.reason=="" { color={227,207,151,255} }
    if focused { rl.DrawRectangleRounded({r.x-2,r.y-2,r.width+4,r.height+4},0.2,7,TRADE_PINE) }
    rl.DrawRectangleRounded(r,0.2,7,color)
    rails:=trade_copy_rails(r)
    if vi && row.variant==.Save_Seeds {
        label:=fmt.tprintf("Giữ %s | Cấp %d",chest_vi_item(row.item),WORKSHOP_SEED_LEVEL)
        field_draft_text(true,"",label,rails.left,r.y+7,f32(rails.title),17,TRADE_INK)
        detail:=fmt.tprintf("Dùng %d %s | %s",row.count*2,chest_vi_item(crop_produce(seed_crop(row.item))),
            "Có thể dùng hàng định giao" if row.alert!=nil else "Gieo đúng mùa")
        field_draft_text(true,"",detail,rails.left,r.y+28,f32(rails.detail),14,TRADE_INK)
        action:=fmt.tprintf("Giữ %d",row.count) if row.reason=="" else trade_refusal_vi(row.reason)
        field_draft_text(true,"",action,rails.right-f32(rails.action),r.y+7,f32(rails.action),14,TRADE_PINE)
        return
    }
    if vi && supply.item!=.None {
        title:=fmt.tprintf("Nguyên liệu hôm nay: %s",chest_vi_item(supply.item))
        detail:=market_supply_owner_caption(supply,true)
        room:=min(rails.title-vi_width(title,17),rails.detail-vi_width(detail,14))
        shift:=item_icon_caption_offset(market_supply_icon_item(supply),rails.left,r.y+12,0,room)
        field_draft_text(true,"",title,rails.left+shift,r.y+7,f32(rails.title)-shift,17,TRADE_INK)
        field_draft_text(true,"",detail,rails.left+shift,r.y+28,f32(rails.detail)-shift,14,TRADE_INK)
        action:=fmt.tprintf("Mua 1 | %d xu",supply.price) if row.reason=="" else trade_refusal_vi(row.reason)
        field_draft_text(true,"",action,rails.right-f32(rails.action),r.y+7,f32(rails.action),14,TRADE_PINE)
        return
    }
    if vi && deed.item!=.None {
        title:=fmt.tprintf("Mở rộng cùng đơn giao | Bớt %d xu",deed.discount)
        field_draft_text(true,"",title,rails.left,r.y+7,f32(rails.title),17,TRADE_INK)
        field_draft_text(true,"",courier_deed_requirements(deed,true),rails.left,r.y+28,f32(rails.detail),14,TRADE_INK)
        action:=fmt.tprintf("Mở rộng | %d xu",deed.price) if row.reason=="" else trade_refusal_vi(row.reason)
        field_draft_text(true,"",action,rails.right-f32(rails.action),r.y+7,f32(rails.action),14,TRADE_PINE)
        return
    }
    if vi && row.variant==.Egg_Free {
        cheese_title:="Phô mai không trứng | Cấp 2"
        detail:=fmt.tprintf("%d sữa cho %d mẻ",row.count*2,row.count)
        room:=min(rails.title-vi_width(cheese_title,17),rails.detail-vi_width(detail,14))
        shift:=item_icon_caption_offset(icon,rails.left,r.y+12,0,room)
        // The localized output name can fill the title rail. In that case
        // the row's otherwise empty lower-right corner is the output badge.
        if shift==0 && rails.detail-vi_width(detail,14)>=i32(ITEM_ICON_TEXT_GAP) {
            _=item_icon_draw(icon,rails.right-ITEM_ICON_SIDE,r.y+28)
        }
        field_draft_text(true,"",cheese_title,rails.left+shift,r.y+7,f32(rails.title)-shift,17,TRADE_INK)
        field_draft_text(true,"",detail,rails.left+shift,r.y+28,f32(rails.detail)-shift,14,TRADE_INK)
        action:=fmt.tprintf("Làm %d",row.count) if row.reason=="" else trade_refusal_vi(row.reason)
        field_draft_text(true,"",action,rails.right-f32(rails.action),r.y+7,f32(rails.action),14,TRADE_PINE)
        return
    }
    if bundle.seasonal!=.None {
        field_draft_text(true,"","Giỏ hạt theo mùa",rails.left,r.y+7,f32(rails.title),17,TRADE_INK)
        detail:=fmt.tprintf("3 hạt lúa mì + 2 %s",chest_vi_item(bundle.seasonal))
        field_draft_text(true,"",detail,rails.left,r.y+28,f32(rails.detail),14,TRADE_INK)
        action:=fmt.tprintf("Mua giỏ | %d xu",bundle.price) if row.reason=="" else trade_refusal_vi(row.reason)
        field_draft_text(true,"",action,rails.right-f32(rails.action),r.y+7,f32(rails.action),14,TRADE_PINE)
        return
    }
    if barter_vi {
        field_draft_text(true,"","Đổi hạt lúa mì",rails.left,r.y+7,f32(rails.title),17,TRADE_INK)
        field_draft_text(true,"",seed_barter_detail_vi(wheat),rails.left,r.y+28,f32(rails.detail),14,TRADE_INK)
        action:="Đổi hạt" if row.reason=="" else trade_refusal_vi(row.reason)
        field_draft_text(true,"",action,rails.right-f32(rails.action),r.y+7,f32(rails.action),14,TRADE_PINE)
        return
    }
    trade_draw_row_icon(&rails,row,r,market_supply_icon_item(supply) if supply.item!=.None else icon)
    trade_fit_text(row.title,rails.left,r.y+7,rails.title,18,TRADE_INK)
    trade_fit_text(row.detail,rails.left,r.y+28,rails.detail,15,TRADE_INK)
    label:=row.action
    ink:=TRADE_PINE
    if row.reason!="" {
        label=row.alert
        if label==nil {label=fmt.ctprintf("%s",row.reason)}
        ink=TRADE_INK
    }
    size:=trade_fitted_size(label,rails.action,15)
    if size>0 {
        x:=rails.right-f32(rl.MeasureText(label,size))
        if row.reason!="" {rl.DrawCircle(c.int(x-8),c.int(r.y+14),3.5,TRADE_CLAY)}
        trade_text(label,x,r.y+7,size,ink)
    }
}

trade_panel_tip :: proc(g:^Game) -> cstring {
    #partial switch g.panel {
    case .Seeds: return "Wheat grows year-round. Seed rows show their planting season and farm level."
    case .Animals: return "Feed one crop per ration. Wheat works for every animal; products also yield fertilizer."
    case .Tools:
        return fmt.ctprintf("Each upgrade: +%.0f%% base growth rate. Slot 6 fertilizer adds +%.0f%% to the current rate.",f64(TOOL_LEVEL_RATE*100),f64((FERTILIZED_RATE-1)*100))
    case .Market: return "A crop gets extra demand in its peak season; everyday prices shift at dawn."
    case .Recipes,.Processor: return "At level 4, the apiary makes honey for Wool cake, alongside wool from sheep."
    }
    return nil
}

trade_tip_item :: proc(m:^Trade_Menu,r:rl.Rectangle,shown,offset,focused:int,pointer:rl.Vector2) -> Item {
    for i in 0..<min(shown,m.count-offset) {
        if rl.CheckCollisionPointRec(pointer,trade_row_rect(r,i)) { return m.rows[i+offset].item }
    }
    if focused>=0 && focused<m.count { return m.rows[focused].item }
    return .None
}

trade_quote_focus_item :: proc(g:^Game,view:^Trade_View,m:^Trade_Menu,r:rl.Rectangle,shown,offset:int,pointer:rl.Vector2) -> Item {
    if g.panel!=.Market || view.panel!=.Market { return .None }
    if view.key.kind!=.None {
        for i in 0..<m.count {
            if trade_row_key(.Market,m,i,g.level)==view.key { return m.rows[i].item }
        }
        // A stale focused row must not silently borrow another item's price.
        return .None
    }
    return trade_tip_item(m,r,shown,offset,-1,pointer)
}

trade_stock_receipt_copy :: proc(r:Trade_Receipt)->(en,vi:string) {
    en=fmt.tprintf("Bought %s | Cost %d g | %d in pen",beast_name(r.beast),abs(r.total),r.stock)
    vi=fmt.tprintf("Đã mua %s | %d xu | %d trong khu nuôi",care_beast_vi(r.beast),abs(r.total),r.stock)
    if care_beast_valid(r.blocked_species) {
        en=fmt.tprintf("%s | Farm full: no room for %s",en,beast_name(r.blocked_species))
        vi=fmt.tprintf("%s | Trại đầy, hết chỗ cho %s",vi,care_beast_vi(r.blocked_species))
    }
    return
}

trade_draw_history :: proc(g:^Game,m:^Trade_Menu,r:rl.Rectangle) {
    w:=i32(r.width)-64-(170 if market_buyback_valid(g,&trade_view) else 0)
    if trade_view.panel==g.panel && trade_view.refusal!="" {
        rl.DrawRectangleRounded({r.x+20,r.y+55,r.width-40,24},0.30,5,{241,215,195,255})
        if g.vi_ui {
            caption:=fmt.tprintf("Không giao dịch. %s",trade_refusal_vi(trade_view.refusal))
            vi_draw(caption,i32(r.x)+27,i32(r.y)+53,map_vi_size(caption,w,13),TRADE_INK)
        } else {
            caption:=fmt.ctprintf("No transaction: %s",trade_view.refusal)
            trade_fit_text(caption,r.x+27,r.y+60,w,15,TRADE_INK)
        }
        return
    }
    receipt:cstring
    if trade_view.panel==g.panel { receipt=trade_receipt_label(trade_view.receipt) }
    if receipt!=nil {
        rl.DrawRectangleRounded({r.x+20,r.y+55,r.width-40,24},0.3,5,{215,225,176,255})
        if trade_view.receipt.kind==.Stock {
            en,vi:=trade_stock_receipt_copy(trade_view.receipt)
            field_draft_text(g.vi_ui,en,vi,r.x+27,r.y+60,r.width-58,14,TRADE_PINE)
        } else if trade_view.receipt.kind==.Seed_Bundle && g.vi_ui {
            rec:=trade_view.receipt
            caption:=fmt.tprintf("Đã mua 3 hạt lúa mì + 2 %s | %d xu",chest_vi_item(rec.item),abs(rec.total))
            field_draft_text(true,"",caption,r.x+27,r.y+60,r.width-58,14,TRADE_PINE)
        } else if trade_view.receipt.kind==.Barter && g.vi_ui {
            caption:=fmt.tprintf("Đã đổi 2 lúa mì lấy 1 hạt | Trong túi: %d hạt",trade_view.receipt.stock)
            field_draft_text(true,"",caption,r.x+27,r.y+60,r.width-58,14,TRADE_PINE)
        } else if trade_view.receipt.kind==.Buyback && g.vi_ui {
            q:=trade_view.receipt
            field_draft_text(true,"",fmt.tprintf("Đã mua lại %d %s | %d xu",q.count,chest_vi_item(q.item),abs(q.total)),
                r.x+27,r.y+60,f32(w),14,TRADE_PINE)
        } else {
            gap:=WORKSHOP_BAKE_LABEL_GAP if workshop_bake_receipt_draw(g,&trade_view,{r.x+27,r.y+67}) else 0
            trade_fit_text(receipt,r.x+27+f32(gap),r.y+60,w-gap,15,TRADE_PINE)
        }
    } else {
        trade_text(m.flavor,r.x+24,r.y+62,16,TRADE_INK)
    }
}

shop_draw :: proc(g:^Game) {
    view:=trade_view
    filter:=view.filter if view.panel==g.panel else Trade_Market_Filter.All
    want:=trade_modifier()
    m:=trade_menu(g,want,filter,view.panel==g.panel && view.surplus_only)
    if m.title==nil {return}
    trade_painted_quantity={g.panel,want}
    r:=trade_rect()
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{32,44,35,145})
    rl.DrawRectangleRounded({r.x+6,r.y+9,r.width,r.height},0.08,9,{30,39,29,160})
    rl.DrawRectangleRounded(r,0.08,9,TRADE_CREAM)
    loc_title:=locale_trade_title(g.panel) if g.vi_ui else ""
    if loc_title!="" {vi_draw(loc_title,i32(r.x)+24,i32(r.y)+15,27,TRADE_PINE)} else {trade_text(m.title,r.x+24,r.y+18,30,TRADE_PINE)}
    if g.panel!=.Processor || !view.paired.active {trade_draw_history(g,&m,r)}
    if g.panel!=.Processor || !view.paired.active {trade_text(fmt.ctprintf("%d g",g.coins),r.x+24,r.y+86,18,TRADE_PINE)}
    use_pad:=pad_hint_ready()
    market_buyback_draw(g,r,use_pad)
    if g.panel==.Processor {
        paired_workshop_draw(g,&view.paired,r,use_pad)
        if view.paired.active {
            close:=trade_close_rect(r)
            rl.DrawRectangleRounded(close,0.32,6,TRADE_PINE)
            trade_text("X",close.x+11,close.y+7,20,TRADE_CREAM)
            return
        }
    }
    quotes_on:=g.panel==.Market && view.panel==g.panel && view.show_quotes
    if g.panel==.Market {
        market_surplus_draw(r,view.panel==g.panel && view.surplus_only,g.vi_ui,use_pad)
        trade_draw_filters(r,filter)
        trade_draw_quote_chip(r,quotes_on,g.vi_ui,use_pad)
        outlook:=market_outlook_chip(r)
        rl.DrawRectangleRounded(outlook,0.28,7,TRADE_PINE)
        menu_input_draw(trade_outlook_chip_copy(use_pad),g.vi_ui,outlook.x+12,
            outlook.y+(4 if g.vi_ui else 8),i32(outlook.width)-24,15,TRADE_CREAM)
    }
    close:=trade_close_rect(r)
    rl.DrawRectangleRounded(close,0.32,6,TRADE_PINE)
    trade_text("X",close.x+11,close.y+7,20,TRADE_CREAM)
    shown:=trade_rows_visible(r)
    if view.panel==g.panel {
        // Draw already owns the fresh menu. Reconcile stale keyed identities
        // on a local copy instead of formatting a second menu in step().
        trade_focus_reconcile(&view,&m,shown,g.level)
    }
    offset:=0
    if view.panel==g.panel { offset=clamp(view.offset,0,max(0,m.count-shown)) }
    for i in 0..<min(shown,m.count-offset) {
        focused:=view.panel==g.panel && view.focus==i+offset
        row:=m.rows[i+offset]
        row.detail=trade_device_detail(row.detail,use_pad)
        trade_draw_row(row,trade_row_rect(r,i),focused,g.vi_ui && g.panel==.Seeds && row.item==.Wheat,g.inv[.Wheat],
            seed_bundle_offer(g) if g.vi_ui && g.panel==.Seeds && row.item==.None else Seed_Bundle_Offer{},
            courier_deed_quote(g) if g.vi_ui && g.panel==.Tools && row.item!=.None else Courier_Deed{},
            market_supply_offer(g) if g.panel==.Market && row.item==.None else Market_Supply_Offer{},
            g.vi_ui,trade_row_icon_item(g.panel,row.item))
    }
    if m.count==0 {
        empty:cstring="No produce to sell. Harvest something first."
        if g.panel==.Tools { empty="All farm upgrades are complete." }
        if g.panel==.Market && filter!=.All {
            empty=fmt.ctprintf("No %s in your bag. Choose All to see other goods.",trade_filter_label(filter))
        }
        trade_text(empty,r.x+24,r.y+133,18,TRADE_INK)
    }
    if m.count>shown {
        count_copy:=trade_scroll_copy(offset,shown,m.count,use_pad)
        if g.vi_ui {
            vi_draw(count_copy.vi,i32(r.x+r.width)-24-vi_width(count_copy.vi,14),i32(r.y)+81,14,TRADE_INK)
        } else {
            trade_text(count_copy.en,r.x+r.width-24-f32(rl.MeasureText(count_copy.en,15)),r.y+86,15,TRADE_INK)
        }
    }
    tip:=trade_panel_tip(g)
    if g.panel==.Market || g.panel==.Seeds {
        focus:=view.focus if view.panel==g.panel else -1
        item:=trade_tip_item(&m,r,shown,offset,focus,rl.GetMousePosition())
        if g.panel==.Market {
            if quotes_on {
                quote_item:=trade_quote_focus_item(g,&view,&m,r,shown,offset,rl.GetMousePosition())
                tip=trade_quote_preview_label(trade_quote_preview(g,quote_item))
            } else {
                tip=trade_keep_label(g,item) if item!=.None else "Hover or focus produce for optional reserves. Today's quotes change at dawn."
            }
        } else {
            receipt:=view.receipt if view.panel==g.panel else Trade_Receipt{}
            if quick_tip:=trade_seed_view_tip(g,item,receipt); quick_tip!=nil { tip=quick_tip }
        }
    }
    if g.panel==.Market || g.panel==.Processor || g.panel==.Tools {
        row:=trade_preview_row(&view,&m,r,shown,offset,rl.GetMousePosition(),use_pad,g.panel)
        if row!=nil {
            warning:=trade_disposition_copy(trade_disposition_preview(g,row^),g.vi_ui)
            if warning!="" {
                // The warning describes this exact currently shown count, not
                // a hypothetical full stack or a future quote. No new confirmation.
                field_draft_text(g.vi_ui,warning,warning,r.x+24,r.y+r.height-53,r.width-48,14,TRADE_INK)
                tip=nil
            }
        }
    }
    if g.panel==.Market && !quotes_on {
        item:=trade_tip_item(&m,r,shown,offset,view.focus,rl.GetMousePosition())
        reserve:=courier_sale_reserve_copy(courier_sale_reserve(g,item),g.vi_ui)
        if reserve!="" && tip!=nil {
            field_draft_text(g.vi_ui,reserve,reserve,r.x+24,r.y+r.height-53,r.width-48,14,TRADE_INK)
            tip=nil
        }
    }
    if g.panel==.Animals && tip!=nil {
        row:=trade_preview_row(&view,&m,r,shown,offset,rl.GetMousePosition(),use_pad,g.panel)
        if row!=nil {
            payback:=livestock_payback_copy(livestock_payback(g,row.beast),g.vi_ui)
            if payback!="" {
                field_draft_text(g.vi_ui,payback,payback,r.x+24,r.y+r.height-53,r.width-48,14,TRADE_INK)
                tip=nil
            }
        }
    }
    if g.panel==.Processor && tip!=nil {
        row:=trade_preview_row(&view,&m,r,shown,offset,rl.GetMousePosition(),use_pad,g.panel)
        if row!=nil {
            compare:=artisan_spread_copy(artisan_spread(g,row.item,row.count,row.variant),g.vi_ui)
            if compare!="" {
                field_draft_text(g.vi_ui,compare,compare,r.x+24,r.y+r.height-53,r.width-48,14,TRADE_INK)
                tip=nil
            }
        }
    }
    if tip!=nil { trade_text(tip,r.x+24,r.y+r.height-54,15,TRADE_INK) }
    menu_input_draw(trade_input_footer(g.panel,use_pad),g.vi_ui,r.x+24,
        r.y+r.height-(35 if g.vi_ui else 32),i32(r.width)-48,16,TRADE_INK)
}

trade_preview_row :: proc(v:^Trade_View,m:^Trade_Menu,r:rl.Rectangle,shown,offset:int,
        p:rl.Vector2,pad:bool,panel:Panel)->^Trade_Row {
    // Match what Enter/A would use before considering a pointer-only preview.
    // A still cursor parked over another row cannot silently change this story.
    if v.panel==panel && v.focus>=0 && v.focus<m.count {return &m.rows[v.focus]}
    if !pad {
        for i in 0..<min(shown,m.count-offset) {
            if rl.CheckCollisionPointRec(p,trade_row_rect(r,i)) {return &m.rows[offset+i]}
        }
    }
    return nil
}

trade_margin_tests :: proc() {
    g:=new_game()
    margins_good:=true
    for d in 1..<(4*DAYS_PER_SEASON+1) {
        g.day=d
        for recipe in TRADE_RECIPES {
            inputs:=0
            for m in recipe.materials {
                if m.item!=.None { inputs+=m.count*sell_price(&g,m.item) }
            }
            if sell_price(&g,recipe.output)<=inputs { margins_good=false }
        }
    }
    test_require(margins_good,"all prepared goods beat same-day raw material quotes")
}

trade_transaction_tests :: proc() {
    g:=new_game()
    initial_coins:=g.coins
    seed_qty:=trade_seed_count(&g,.Wheat_Seed,TRADE_BATCH)
    test_require(seed_qty==4 && buy_seed(&g,.Wheat_Seed,seed_qty) && g.coins==initial_coins-4*seed_price(.Wheat_Seed) && g.inv[.Wheat_Seed]==10,"seed batch clamps to affordable quantity")
    g.coins=100
    before:=g.inv[.Melon_Seed]
    test_require(!buy_seed(&g,.Melon_Seed,1) && g.coins==100 && g.inv[.Melon_Seed]==before,"out-of-season seed order preserves cash and stock")
    g.inv[.Egg]=2
    g.inv[.Wheat]=5
    test_require(!craft(&g,.Bread,3) && g.inv[.Egg]==2 && g.inv[.Wheat]==5,"short recipe batch leaves ingredients intact")
    test_require(craft(&g,.Bread,2) && g.inv[.Bread]==2 && g.inv[.Egg]==0 && g.inv[.Wheat]==1,"valid recipe batch deducts materials exactly")
    bread_quote:=sell_price(&g,.Bread)
    test_require(sell(&g,.Bread,2) && g.coins==100+2*bread_quote && g.inv[.Bread]==0,"batch sale uses displayed unit quote")
    g.coins=TRADE_COIN_LIMIT
    _=give(&g,.Egg,1)
    test_require(!sell(&g,.Egg,1) && g.inv[.Egg]==1 && g.coins==TRADE_COIN_LIMIT,"coin cap rejects sale before consuming produce")
}

trade_upgrade_tests :: proc() {
    g:=new_game()
    g.coins=1000
    test_require(!buy_animal(&g,.Duck) && beast_count(&g,.Duck)==0 && g.coins==1000,"locked animal does not charge")
    test_require(!trade_seed_budget_low(&g,0),"seed budget warning accounts for plantable stock")
    g.inv[.Wheat_Seed]=0
    test_require(trade_seed_budget_low(&g,0),"seed budget warning flags empty farm and pouch")
    g.coins=animal_price(.Chicken)
    test_require(buy_animal(&g,.Chicken) && g.coins==0 && beast_count(&g,.Chicken)==1,"seed budget warning does not block animal purchase")
    for i in 0..<len(TRADE_UPGRADES) {
        u:=TRADE_UPGRADES[i]
        g.coins=scaled_trade_price(u.coins)
        for m in u.materials { if m.item!=.None { g.inv[m.item]=m.count } }
        first:=u.materials[0]
        g.inv[first.item]-=1
        test_require(!upgrade(&g) && g.level==i && g.coins==scaled_trade_price(u.coins),"missing upgrade material preserves level and funds")
        g.inv[first.item]+=1
        test_require(upgrade(&g) && g.level==i+1 && g.coins==0 && g.inv[first.item]==0,"valid upgrade commits level and recipe")
    }
    test_require(!upgrade(&g) && g.level==4,"farm level is bounded")
}

trade_guidance_tests :: proc() {
    first_day:=1
    second_day:=2
    first_winter:=3*DAYS_PER_SEASON+1
    test_require(market_delta(.Egg,first_day)==0 && market_delta(.None,second_day)==0,"market trends handle opening day and non-traded items")
    test_require(market_delta(.Egg,second_day)==market_quote(.Egg,second_day)-market_quote(.Egg,first_day) && market_delta(.Egg,second_day)>0,"market trend compares exact quote to yesterday")
    test_require(market_quote(.Wheat,first_winter)>market_quote(.Wheat,first_day) && market_peak_season(.Wheat)==3,"wheat peak changes market quote, not growing season")
    g:=new_game()
    g.panel=.Processor
    g.level=4
    g.inv[.Wool]=1
    g.inv[.Wheat]=1
    cake:=TRADE_RECIPES[2]
    test_require(trade_material_deficits(&g,cake.materials,1)==[3]int{0,1,1} && trade_material_deficits(&g,cake.materials,3)==[3]int{2,5,3},"workshop reports exact per-ingredient deficits")
    test_require(trade_menu(&g).rows[2].alert!=nil && trade_panel_tip(&g)!=nil,"workshop model exposes deficit and apiary provenance")
}

trade_special_tests :: proc() {
    g:=new_game()
    g.panel=.Recipes
    g.level=4
    for d in 1..<4 {
        g.day=d
        expected:=TRADE_RECIPES[d-1].output
        test_require(special_item(&g)==expected,"cookbook special rotates among unlocked dishes")
        q:=special_quote(&g)
        normal:=sell_price(&g,expected)
        test_require(q>normal && q-normal<=TRADE_SPECIAL_MAX_BONUS,"cookbook premium is bounded")
        row:=trade_menu(&g).rows[0]
        test_require(row.action==nil && row.reason!="" && row.alert!=nil,"missing dish never shows an active sell control")
        money:=g.coins
        test_require(!sell_special(&g,expected) && g.coins==money,"empty special sale does not create money")
        _=give(&g,expected,1)
        test_require(sell_special(&g,expected) && g.coins==money+q && g.inv[expected]==0,"special sale honors posted quote and consumes one")
    }
    _=give(&g,.Wheat,2)
    start:=g.coins
    test_require(!trade_do_sale(&g,.Wheat,2,-1) && !trade_do_sale(&g,.Wheat,2,TRADE_COIN_LIMIT) && g.coins==start && g.inv[.Wheat]==2,"negative and overflowing price leave pockets unchanged")
    g.coins=4
    test_require(!buy_seed(&g,.Wheat_Seed,1) && g.coins==4 && scaled_trade_price(-1)==0,"unaffordable orders never underflow coins")
}

trade_navigation_tests :: proc() {
    view:=Trade_View{focus=-1}
    trade_focus_step(&view,9,3,1)
    test_require(view.focus==0 && view.offset==0,"arrow selects initial row")
    for _ in 0..<5 { trade_focus_step(&view,9,3,1) }
    test_require(view.focus==5 && view.offset==3,"keyboard focus follows into scrolled rows")
    trade_focus_step(&view,0,3,0)
    test_require(view.focus==-1 && trade_activation(false,true,-1,view.focus,0)==-1,"empty list never activates a row")
    test_require(trade_activation(true,true,1,2,4)==1 && trade_activation(true,true,-1,2,4)==-1,"mouse event takes priority over Enter with no duplicate transaction")
    g:=new_game()
    g.panel=.Market
    test_require(trade_menu(&g).count==0,"empty market has no sell rows")
}

trade_rare_tests :: proc() {
    g:=new_game()
    g.coins=999
    seeds:=[3]Item{.Snow_Turnip_Seed,.Sunflower_Seed,.Moon_Plum_Seed}
    produce:=[3]Item{.Snow_Turnip,.Sunflower,.Moon_Plum}
    days:=[3]int{22,8,15}
    for seed,i in seeds {
        lv:=i+2
        g.level=lv-1
        g.day=days[i]
        start:=g.coins
        test_require(!buy_seed(&g,seed) && g.coins==start && g.inv[seed]==0,"rare seed remains locked below required level")
        g.level=lv
        g.day=1
        test_require(!buy_seed(&g,seed) && g.coins==start,"rare seed remains out of season")
        g.day=days[i]
        test_require(buy_seed(&g,seed) && g.coins==start-seed_price(seed) && g.inv[seed]==1,"rare seed purchases in season at designated farm level")
        test_require(sell_price(&g,produce[i])>market_quote(produce[i],1) && sell_price(&g,produce[i])>seed_price(seed),"rare produce has peak premium and a viable harvest margin")
    }
    g.panel=.Seeds
    test_require(trade_menu(&g).count==len(TRADE_SEEDS)+2,"all rare seed stock and the two distinct optional seed actions are shown")
}

trade_sellout_focus_tests :: proc() {
    g:=new_game()
    g.panel=.Market
    g.inv[.Wheat]=1
    g.inv[.Berry]=2
    view:=Trade_View{panel=.Market,focus=-1}
    m:=trade_menu(&g)
    trade_prepare_focus(&view,&m,1,g.level,0,1)
    q:=sell_price(&g,.Wheat)
    cash:=g.coins
    trade_dispatch(&g,&view,&m,1,1,false,true,true,-1)
    test_require(g.inv[.Wheat]==0 && g.inv[.Berry]==2 && g.coins==cash+q && view.focus==-1,"selling last focused wheat pays once and clears focus")
    m=trade_menu(&g)
    trade_dispatch(&g,&view,&m,1,1,false,true,true,-1)
    trade_dispatch(&g,&view,&m,1,1,false,false,false,-1)
    trade_dispatch(&g,&view,&m,1,1,false,true,true,-1)
    test_require(g.inv[.Berry]==2 && g.coins==cash+q,"held and fresh Enter cannot sell replacement row without deliberate focus")
    trade_prepare_focus(&view,&m,1,g.level,0,1)
    trade_dispatch(&g,&view,&m,1,1,false,false,false,-1)
    trade_dispatch(&g,&view,&m,1,1,false,true,true,-1)
    test_require(g.inv[.Berry]==1 && view.key.item==.Berry,"deliberate refocus enables exactly one sale of the next row")
}

trade_reordered_focus_tests :: proc() {
    g:=new_game()
    g.panel=.Market
    g.inv[.Wheat]=3
    g.inv[.Berry]=2
    g.inv[.Melon]=3
    view:=Trade_View{panel=.Market,focus=-1}
    m:=trade_menu(&g)
    trade_focus_select(&view,&m,1,g.level)
    g.inv[.Wheat]=0
    m=trade_menu(&g)
    trade_prepare_focus(&view,&m,1,g.level,0,0)
    test_require(view.focus==0 && view.key.item==.Berry,"surviving focus follows its item after rows reorder")
    trade_prepare_focus(&view,&m,1,g.level,-1,0)
    test_require(view.focus==-1 && view.offset==1,"scrolling to a different viewport clears prior item focus")
    cash:=g.coins
    trade_dispatch(&g,&view,&m,1,1,false,true,true,-1)
    test_require(g.coins==cash && g.inv[.Berry]==2 && g.inv[.Melon]==3,"Enter alone cannot sell newly scrolled row")
    q:=sell_price(&g,.Melon)
    trade_dispatch(&g,&view,&m,1,1,true,true,true,1)
    test_require(g.coins==cash+q && g.inv[.Melon]==2 && g.inv[.Berry]==2,"simultaneous pointer and Enter route one exact transaction")
    m=trade_menu(&g)
    trade_dispatch(&g,&view,&m,1,1,false,true,true,-1)
    test_require(g.inv[.Melon]==2 && g.coins==cash+q,"held Enter on surviving row cannot repeat the sale")
}

trade_advice_tests :: proc() {
    g:=new_game()
    g.inv[.Wheat]=9
    a:=trade_keep_advice(&g,.Wheat)
    test_require(a.upgrade==4 && a.recipe==2 && a.starter==1 && a.spare==2 && g.inv[.Wheat]==9,"optional reserve plans one recipe, a farm upgrade and a starter ration without mutation")
    g.level=2
    _=give(&g,.Egg,3)
    b:=trade_keep_advice(&g,.Egg)
    test_require(b.upgrade==0 && b.recipe==1 && b.starter==0 && b.spare==2,"optional reserves follow the current level and not unavailable recipes")
    g.day=2
    q:=trade_channel_quotes(&g,.Cheese)
    test_require(q.market==sell_price(&g,.Cheese) && q.faye==special_quote(&g) && q.faye>q.market && trade_channel_quotes(&g,.Bread).faye==0,"comparison quotes only the actual rotating special")
}

trade_receipt_tests :: proc() {
    g:=new_game()
    g.coins=200
    g.panel=.Seeds
    view:=Trade_View{panel=.Seeds,focus=-1}
    m:=trade_menu(&g,TRADE_BATCH)
    trade_dispatch(&g,&view,&m,6,TRADE_BATCH,true,false,false,0)
    seed:=seed_price(.Wheat_Seed)
    receipt:=view.receipt
    test_require(receipt.kind==.Buy && receipt.count==5 && receipt.unit==seed && receipt.total==-5*seed && receipt.stock==g.inv[.Wheat_Seed],"seed receipt reports exact quantity, unit, debit and bag")
    trade_dispatch(&g,&view,&m,6,TRADE_BATCH,true,false,false,2)
    test_require(view.receipt==receipt,"failed input never creates a successful transaction receipt")
    g.panel=.Market
    g.inv[.Wheat]=5
    view={panel=.Market,focus=-1}
    m=trade_menu(&g,TRADE_BATCH)
    trade_dispatch(&g,&view,&m,6,TRADE_BATCH,true,false,false,0)
    receipt=view.receipt
    quote:=sell_price(&g,.Wheat)
    test_require(receipt.kind==.Sell && receipt.count==5 && receipt.unit==quote && receipt.total==5*quote && receipt.stock==0 && view.focus==-1 && trade_receipt_label(receipt)!=nil,"sold-out batch keeps its receipt without arming another row")
    g.panel=.Recipes
    g.inv[.Bread]=1
    view={panel=.Recipes,focus=-1}
    m=trade_menu(&g)
    special:=special_quote(&g)
    trade_dispatch(&g,&view,&m,6,1,true,false,false,0)
    test_require(view.receipt.kind==.Sell && view.receipt.count==1 && view.receipt.total==special && view.receipt.stock==0,"cookbook receipt uses premium quote and never fallback market rate")
    g.panel=.Processor
    g.inv[.Wheat]=2
    g.inv[.Egg]=1
    view={panel=.Processor,focus=-1}
    m=trade_menu(&g)
    trade_dispatch(&g,&view,&m,6,1,true,false,false,0)
    test_require(view.receipt.kind==.Craft && view.receipt.total==0 && view.receipt.stock==1,"craft receipt records a batch without inventing a gold cost")
}

trade_filter_tests :: proc() {
    g:=new_game()
    g.panel=.Market
    give(&g,.Wheat,6)
    give(&g,.Sunflower,2)
    give(&g,.Egg,4)
    give(&g,.Fertilizer,3)
    give(&g,.Bread,2)
    m:=trade_menu(&g)
    test_require(m.count==5 && trade_menu(&g,1,.Harvest).count==2 && trade_menu(&g,1,.Pen).count==2 && trade_menu(&g,1,.Prepared).count==1,"Market category filters show only owned goods and classify rare produce")
    view:=Trade_View{panel=.Market,focus=-1}
    trade_focus_select(&view,&m,0,g.level)
    trade_filter_set(&view,&g,2,1,.Harvest)
    test_require(view.focus==0 && view.key.item==.Wheat,"market filter retains the same good if it remains visible")
    trade_filter_set(&view,&g,2,1,.Pen)
    pen:=trade_menu(&g,1,view.filter)
    cash:=g.coins
    trade_dispatch(&g,&view,&pen,2,1,false,true,true,-1)
    test_require(view.focus==-1 && g.coins==cash && g.inv[.Egg]==4,"filter removing focused good disarms Enter and never sells another item")
    trade_dispatch(&g,&view,&pen,2,1,true,false,false,0)
    test_require(view.key.item==.Egg && g.inv[.Egg]==3 && view.filter==.Pen && view.receipt.total==sell_price(&g,.Egg),"sale preserves its filtered selection and exact R10 receipt")
    test_require(trade_filter_step(.All,-1)==.Prepared && trade_filter_step(.Prepared,1)==.All,"filter arrows wrap safely")
}

trade_scarcity_tests :: proc() {
    g:=new_game()
    g.coins=14
    seed:=trade_seed_limits(&g,.Wheat_Seed)
    test_require(seed.supply==2 && trade_batch_max(seed)==2 && trade_seed_count(&g,.Wheat_Seed,1)==1 && trade_seed_count(&g,.Wheat_Seed,5)==2,"scarce seed funds show and execute at most two without changing single buy")
    g.coins=500
    g.inv[.Wheat_Seed]=INV_LIMIT-1
    seed=trade_seed_limits(&g,.Wheat_Seed)
    test_require(seed.room==1 && trade_batch_max(seed)==1 && trade_seed_count(&g,.Wheat_Seed,5)==1,"last seed bag slot caps the displayed batch")
    g.inv[.Wheat]=5
    quote:=sell_price(&g,.Wheat)
    g.coins=TRADE_COIN_LIMIT-2*quote
    market:=trade_stock_limits(&g,.Wheat,quote)
    test_require(market.room==2 && trade_batch_max(market)==2 && trade_stock_count(&g,.Wheat,5,quote)==2,"near-full coin pouch previews the true sale limit")
    g.inv[.Egg]=3
    g.inv[.Bread]=INV_LIMIT-1
    craft_limits:=trade_craft_limits(&g,TRADE_RECIPES[0])
    test_require(craft_limits.supply==2 && craft_limits.room==1 && trade_batch_max(craft_limits)==1 && trade_craft_count(&g,TRADE_RECIPES[0],5)==1,"recipe preview uses material count and output room independently")
    g.inv[.Bread]=INV_LIMIT
    g.panel=.Processor
    m:=trade_menu(&g,5)
    test_require(trade_batch_max(trade_craft_limits(&g,TRADE_RECIPES[0]))==0 && m.rows[0].reason!="","zero-cap recipe preview cannot craft")
}

trade_artisan_margin_tests :: proc() {
    for index in 3..<len(TRADE_RECIPES) {
        recipe:=TRADE_RECIPES[index]
        margin_positive:=true
        for day in 1..<(4*DAYS_PER_SEASON+1) {
            raw:=0
            for m in recipe.materials {
                if m.item!=.None { raw+=market_quote(m.item,day)*m.count }
            }
            if market_quote(recipe.output,day)<=raw { margin_positive=false }
        }
        test_require(margin_positive,"artisan recipe beats its same-day raw inputs in all 28 calendar quotes")
    }
}

trade_artisan_flow_tests :: proc() {
    for index in 3..<len(TRADE_RECIPES) {
        recipe:=TRADE_RECIPES[index]
        g:=new_game()
        g.level=recipe.level-1
        g.panel=.Processor
        for m in recipe.materials {
            if m.item!=.None { _=give(&g,m.item,2*m.count) }
        }
        bag:=g.inv
        test_require(!craft(&g,recipe.output,2) && g.inv==bag,"artisan farm-level lock never consumes inputs")
        g.level=recipe.level
        m:=trade_menu(&g,TRADE_BATCH)
        test_require(m.rows[index].item==recipe.output && m.rows[index].count==2 && m.rows[index].reason=="","artisan Shift batch previews two for the exact available ingredients")
        view:=Trade_View{panel=.Processor,focus=-1}
        trade_dispatch(&g,&view,&m,6,TRADE_BATCH,true,false,false,index)
        empty_inputs:=true
        for ingredient in recipe.materials {
            if ingredient.item!=.None && g.inv[ingredient.item]!=0 { empty_inputs=false }
        }
        test_require(empty_inputs && g.inv[recipe.output]==2 && view.receipt.kind==.Craft && view.receipt.count==2 && view.receipt.total==0 && view.receipt.stock==2,"artisan craft atomically consumes its listed inputs and records the receipt")
        g.panel=.Market
        view={panel=.Market,filter=.Prepared,focus=-1}
        m=trade_menu(&g,TRADE_BATCH,.Prepared)
        q:=sell_price(&g,recipe.output)
        before:=g.coins
        trade_dispatch(&g,&view,&m,6,TRADE_BATCH,true,false,false,0)
        test_require(m.count==1 && m.rows[0].item==recipe.output && g.coins==before+2*q && g.inv[recipe.output]==0 && view.receipt.unit==q && view.receipt.total==2*q,"artisan good appears under Prepared and sells at its quoted premium rate")
    }
}

trade_hotbar_tests :: proc() {
    g:=new_game()
    g.panel=.Seeds
    test_require(trade_hotbar_slot(&g,.Wheat_Seed)==1 && string(trade_menu(&g).rows[0].title)=="Wheat seed [key 2]","default seed row shows its actual numbered hotbar key")
    test_require(trade_hotbar_slot(&g,.Wheat)==6 && trade_hotbar_slot(&g,.Moon_Plum_Seed)==-1 && string(trade_item_caption(&g,.Moon_Plum_Seed))=="Moon plum seed","bound feed gets its original key while unbound seed keeps its plain name")
    g.day=22
    g.level=2
    g.coins=100
    m:=trade_menu(&g)
    view:=Trade_View{panel=.Seeds,focus=-1}
    trade_dispatch(&g,&view,&m,6,1,true,false,false,4)
    test_require(g.inv[.Snow_Turnip_Seed]==1 && trade_hotbar_slot(&g,.Snow_Turnip_Seed)==-1 && trade_seed_view_tip(&g,.None,view.receipt)!=nil,"first rare seed purchase suggests optional Bag assignment but never assigns itself")
    test_require(hotbar_assign(&g,1,.Snow_Turnip_Seed),"rare hotbar binding fixture")
    g.slot=1
    m=trade_menu(&g)
    test_require(string(m.rows[4].title)=="Snow turnip seed [key 2 equipped]" && string(m.rows[0].title)=="Wheat seed","seed captions follow rebind and equipped state without changing row identity")
    test_require(m.rows[4].item==.Snow_Turnip_Seed && trade_seed_view_tip(&g,.Snow_Turnip_Seed,view.receipt)==nil,"bound seed hides the assignment tip and keeps its transaction ID")
    test_require(hotbar_assign(&g,8,.Snow_Turnip_Seed),"duplicate hotbar binding fixture")
    g.slot=8
    test_require(string(trade_item_caption(&g,.Snow_Turnip_Seed))=="Snow turnip seed [key 9 equipped]","duplicate seed caption highlights the active key, not the first key")
    g.level=0
    g.panel=.Market
    g.inv[.Wheat]=1
    g.slot=6
    view={panel=.Market,focus=-1}
    m=trade_menu(&g)
    test_require(string(m.rows[0].title)=="Wheat [key 7 equipped]" && trade_keep_advice(&g,.Wheat).spare==0,"reserved feed row shows the currently configured hotbar key")
    before:=g.coins
    trade_dispatch(&g,&view,&m,6,1,true,false,false,0)
    test_require(g.inv[.Wheat]==0 && g.coins==before+sell_price(&g,.Wheat) && g.slot==6 && hotbar_at(&g,6)==.Wheat && selected_item(&g)==.Wheat,"selling the last reserved feed is allowed and leaves the equipment binding intact")
}

trade_quote_prices_tests :: proc() {
    g:=new_game()
    g.panel=.Market
    g.day=7
    g.clock=DUSK
    g.inv[.Sunflower]=2
    g.inv[.Wheat]=1
    before:=g
    p:=trade_quote_preview(&g,.Sunflower)
    previous,next:=g,g
    previous.day-=1
    next.day+=1
    test_require(p.item==.Sunflower && p.has_yesterday && p.yesterday==sell_price(&previous,.Sunflower) && p.today==sell_price(&g,.Sunflower) && p.next==sell_price(&next,.Sunflower),"quote preview matches all three live prices across a season boundary")
    test_require(p.after_sleep && strings.contains(string(trade_quote_preview_label(p)),"After sleep (projected)"),"changed quote at night identifies next price as after sleep")
    test_require(g.day==before.day && g.clock==before.clock && g.coins==before.coins && g.inv==before.inv && g.save_token==before.save_token,"quote preview neither advances nor trades nor changes save state")
    g.day=1
    g.clock=0
    p=trade_quote_preview(&g,.Wheat)
    test_require(!p.has_yesterday && !p.after_sleep && strings.contains(string(trade_quote_preview_label(p)),"Yesterday n/a"),"opening day does not fabricate a yesterday quote")
    g.day=6
    g.clock=DUSK
    p=trade_quote_preview(&g,.Fertilizer)
    test_require(p.item==.None && trade_quote_preview(&g,.Wheat_Seed).item==.None && trade_quote_preview(&g,.None).item==.None,"unsold inventory, seeds and no item never display a quote")
    g.inv[.Fertilizer]=1
    p=trade_quote_preview(&g,.Fertilizer)
    if p.next==p.today { test_require(!p.after_sleep,"unchanged night quote does not pretend there is a sleep benefit") }
}

trade_quote_focus_tests :: proc() {
    g:=new_game()
    g.panel=.Market
    g.inv[.Wheat]=2
    g.inv[.Berry]=2
    m:=trade_menu(&g)
    view:=Trade_View{panel=.Market,focus=-1}
    rect:=rl.Rectangle{0,0,770,516}
    trade_focus_select(&view,&m,0,g.level)
    hover_other:=rl.Vector2{40,182}
    test_require(trade_quote_focus_item(&g,&view,&m,rect,6,0,hover_other)==.Wheat,"keyed quote follows focus even if the pointer is over a different product")
    g.inv[.Wheat]=0
    m=trade_menu(&g)
    test_require(trade_quote_focus_item(&g,&view,&m,rect,6,0,{40,127})==.None,"removed focus never shows its replacement row's quote")
    trade_focus_clear(&view)
    test_require(trade_quote_focus_item(&g,&view,&m,rect,6,0,{40,127})==.Berry,"unfocused plot allows intentional row hover")
    cash:=g.coins
    chip:=trade_quote_chip(rect)
    test_require(trade_quote_toggle(&view,rect,false,true,{chip.x+4,chip.y+4}) && view.show_quotes && g.coins==cash && g.inv[.Berry]==2,"mouse quote chip toggles read-only without a transaction")
    test_require(trade_quote_toggle(&view,rect,true,false,{}) && !view.show_quotes,"Q restores the original reserve caption")
}

trade_tests :: proc() {
    trade_margin_tests()
    trade_transaction_tests()
    trade_upgrade_tests()
    trade_guidance_tests()
    trade_special_tests()
    test_faye_batch()
    trade_navigation_tests()
    trade_rare_tests()
    trade_sellout_focus_tests()
    trade_reordered_focus_tests()
    trade_advice_tests()
    test_courier_sale_reserve()
    test_artisan_spread()
    test_egg_free_cheese()
    test_livestock_payback()
    test_market_surplus_mode()
    test_market_buyback()
    test_courier_deed()
    test_paired_workshop()
    test_market_supply()
    test_seed_barter()
    test_seed_bundle()
    trade_receipt_tests()
    trade_filter_tests()
    trade_scarcity_tests()
    trade_artisan_margin_tests()
    trade_artisan_flow_tests()
    trade_hotbar_tests()
    trade_quote_prices_tests()
    trade_quote_focus_tests()
}




















