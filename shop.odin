package cozy_farm

import "core:c"
import "core:fmt"
import rl "vendor:raylib"

Trade_Material :: struct { item: Item, count: int }
Trade_Recipe :: struct {
    output: Item,
    level: int,
    materials: [3]Trade_Material,
}
Trade_Upgrade :: struct {
    title: cstring,
    unlocks: cstring,
    coins: int,
    materials: [3]Trade_Material,
}
@(rodata) TRADE_RECIPES := [?]Trade_Recipe {
    {.Bread,0,{{.Wheat,2},{.Egg,1},{}}},
    {.Cheese,2,{{.Milk,1},{.Egg,1},{}}},
    {.Wool_Cake,4,{{.Wool,1},{.Wheat,2},{.Honey,1}}},
}
@(rodata) TRADE_UPGRADES := [?]Trade_Upgrade {
    {"Creekside Extension","12 plots | duck pond | pumpkin seed",180,{{.Wheat,4},{.Egg,2},{}}},
    {"Pasture Deed","20 plots | dairy barn | cheese | snow turnip seed",325,{{.Bread,2},{.Duck_Egg,2},{.Fertilizer,2}}},
    {"Hillside Deed","28 plots | sheepfold | sunflower seed",520,{{.Cheese,2},{.Milk,2},{.Fertilizer,4}}},
    {"Hollow Homestead","36 plots | apiary | wool cake | moon plum seed",790,{{.Cheese,3},{.Wool,3},{.Bread,3}}},
}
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
    #partial switch seed {
    case .Wheat_Seed: return scaled_trade_price(5)
    case .Berry_Seed: return scaled_trade_price(9)
    case .Melon_Seed: return scaled_trade_price(12)
    case .Pumpkin_Seed: return scaled_trade_price(15)
    case .Snow_Turnip_Seed: return scaled_trade_price(19)
    case .Sunflower_Seed: return scaled_trade_price(28)
    case .Moon_Plum_Seed: return scaled_trade_price(34)
    }
    return 0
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
    if !animal_can_add(g,beast) { return "No room in the enclosure" }
    if g.coins<price { return "Not enough coins" }
    return ""
}

trade_seed_budget_low :: proc(g:^Game, funds:int) -> bool {
    if funds>=seed_price(.Wheat_Seed) { return false }
    for seed in TRADE_SEEDS {
        if g.inv[seed]>0 && can_plant_crop(seed_crop(seed),g.day,g.level) { return false }
    }
    for i in 0..<plot_capacity(g.level) {
        if g.plots[i].crop!=.None { return false }
    }
    for item in Item {
        if g.inv[item]>0 && sell_price(g,item)>0 { return false }
    }
    return true
}

buy_animal :: proc(g:^Game, beast:Beast) -> bool {
    reason := animal_reason(g,beast)
    if reason!="" { tell(g,reason); return false }
    if !add_animal(g,beast) { return false }
    g.coins -= animal_price(beast)
    if trade_seed_budget_low(g,g.coins) {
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

sell_special :: proc(g:^Game,item:Item) -> bool {
    if item!=special_item(g) { tell(g,"That dish is not today's special."); return false }
    if !trade_do_sale(g,item,1,special_quote(g)) { return false }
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

craft :: proc(g:^Game, output:Item, n:=1) -> bool {
    for recipe in TRADE_RECIPES {
        if recipe.output!=output { continue }
        reason := recipe_reason(g,recipe,n)
        if reason!="" { tell(g,reason); return false }
        if !give(g,output,n) { return false }
        trade_consume(g,recipe.materials,n)
        tell(g,"Your batch is ready.")
        return true
    }
    tell(g,"That recipe is not in the cookbook.")
    return false
}

Trade_Row :: struct {
    title, detail: cstring,
    item: Item,
    beast: Beast,
    reason: string,
    action: cstring,
    count: int,
    alert: cstring,
}
Trade_Menu :: struct {
    title, flavor: cstring,
    rows: [len(ITEM_NAMES)]Trade_Row,
    count: int,
}
Trade_Row_Kind :: enum { None, Item, Beast, Upgrade, Unlock_Preview, Recipe_Preview, Special }
Trade_Row_Key :: struct { kind: Trade_Row_Kind, item: Item, beast: Beast, level: int }
Trade_View :: struct {
    panel: Panel,
    offset,focus: int,
    key: Trade_Row_Key,
    enter_held: bool,
}
trade_view: Trade_View

shop_reset :: proc() { trade_view={focus=-1} }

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
trade_seed_count :: proc(g:^Game,i:Item,want:int) -> int {
    price:=seed_price(i)
    if price<=0 { return 1 }
    return clamp(min(g.coins/price,INV_LIMIT-g.inv[i]),1,max(1,want))
}
trade_stock_count :: proc(g:^Game,i:Item,want:int,quote:int) -> int {
    if quote<=0 || g.coins<0 || g.coins>TRADE_COIN_LIMIT || !has(g,i,1) { return 1 }
    return clamp(min(g.inv[i],(TRADE_COIN_LIMIT-g.coins)/quote),1,max(1,want))
}
trade_craft_count :: proc(g:^Game, recipe:Trade_Recipe,want:int) -> int {
    possible := INV_LIMIT-g.inv[recipe.output]
    for m in recipe.materials {
        if m.item!=.None { possible=min(possible,g.inv[m.item]/m.count) }
    }
    return clamp(possible,1,max(1,want))
}

trade_seed_window :: proc(crop:Crop) -> cstring {
    when_c:=CROP_RULES[crop].season_required
    if when_c<0 { return "Year-round" }
    labels:=[4]cstring{"Spring","Summer","Fall","Winter"}
    return labels[when_c] if when_c<len(labels) else "Unavailable"
}

trade_seed_rows :: proc(g:^Game, m:^Trade_Menu,want:int) {
    for i in TRADE_SEEDS {
        n:=trade_seed_count(g,i,want)
        action:=fmt.ctprintf("Buy %d  |  %d g",n,seed_price(i)*n)
        crop:=seed_crop(i)
        detail:=fmt.ctprintf("%d g each  |  Bag: %d  |  %s  |  Farm Lv.%d",seed_price(i),g.inv[i],trade_seed_window(crop),crop_unlock(crop))
        trade_push(m,{item_name(i),detail,i,.None,seed_reason(g,i,n),action,n,nil})
    }
}

trade_animal_rows :: proc(g:^Game, m:^Trade_Menu) {
    for b in TRADE_STOCK {
        rule:=BEAST_RULES[b]
        detail:=fmt.ctprintf("Farm Lv.%d  |  %s -> %s  |  Pen %d/%d",rule.unlock_level,item_name(rule.food),item_name(rule.product),beast_count(g,b),beast_capacity(g.level))
        price:=animal_price(b)
        reason:=animal_reason(g,b)
        action:=fmt.ctprintf("Buy  |  %d g",price)
        if reason=="" && trade_seed_budget_low(g,g.coins-price) {
            action=fmt.ctprintf("Buy  |  %d g  |  Low seed budget",price)
        }
        trade_push(m,{beast_name(b),detail,.None,b,reason,action,1,nil})
    }
}

trade_sale_rows :: proc(g:^Game, m:^Trade_Menu,want:int) {
    for i in Item {
        quote:=sell_price(g,i)
        if quote<=0 || g.inv[i]<=0 { continue }
        n:=trade_stock_count(g,i,want,quote)
        reason:=sell_reason(g,i,n)
        stock:=fmt.ctprintf("Bag: %d",g.inv[i])
        action:cstring
        if reason=="" {
            stock=fmt.ctprintf("Bag: %d -> %d",g.inv[i],g.inv[i]-n)
            action=fmt.ctprintf("Sell %d  |  +%d g total",n,quote*n)
        }
        detail:=fmt.ctprintf("%d g each  |  %s  |  %s%s",quote,stock,market_trend(i,g.day),market_peak_label(i,g.day))
        trade_push(m,{item_name(i),detail,i,.None,reason,action,n,nil})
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

trade_recipe_rows :: proc(g:^Game, m:^Trade_Menu,want:int) {
    for r in TRADE_RECIPES {
        n:=1
        if g.panel == .Processor { n=trade_craft_count(g,r,want) }
        reason:=recipe_reason(g,r,n)
        if g.panel == .Recipes {
            reason="Workshop only"
            if g.level<r.level { reason="Upgrade your farm first" }
        }
        title:=fmt.ctprintf("%s   |   Level %d",item_name(r.output),r.level)
        action:=fmt.ctprintf("Craft %d",n)
        alert:cstring
        if reason=="Missing materials" { alert=trade_missing_label(g,r.materials,n) }
        trade_push(m,{title,trade_ingredients(g,r.materials,n),r.output,.None,reason,action,n,alert})
    }
}

trade_special_row :: proc(g:^Game,m:^Trade_Menu) {
    item:=special_item(g)
    quote:=special_quote(g)
    normal:=sell_price(g,item)
    title:=fmt.ctprintf("Today's special: %s",item_name(item))
    detail:=fmt.ctprintf("%d g for one  |  Market %d g + %d g bonus  |  Bag: %d",quote,normal,quote-normal,g.inv[item])
    reason:=trade_sale_reason(g,item,1,quote)
    action:cstring
    alert:cstring
    if reason=="" { action=fmt.ctprintf("Sell 1  |  +%d g",quote) }
    if g.inv[item]<=0 { alert="Bring one prepared dish" }
    trade_push(m,{title,detail,item,.None,reason,action,1,alert})
}

trade_menu :: proc(g:^Game,want:=1) -> Trade_Menu {
    m: Trade_Menu
    #partial switch g.panel {
    case .Seeds:
        m.title="Seed Stand"; m.flavor="Alba: A good harvest starts with one seed."
        trade_seed_rows(g,&m,want)
    case .Animals:
        m.title="Animal Market"; m.flavor="Rowan: Keep a few coins for seeds after buying feed and stock."
        trade_animal_rows(g,&m)
    case .Market:
        m.title="Harvest Exchange"; m.flavor="Nell: Today's prices are posted below."
        trade_sale_rows(g,&m,want)
    case .Tools:
        m.title="Land Office"; m.flavor="Ellis: A larger farm takes good work, not just coins."
        if g.level>=0 && g.level<len(TRADE_UPGRADES) {
            u:=TRADE_UPGRADES[g.level]
            trade_push(&m,{fmt.ctprintf("%s    (%d g)",u.title,scaled_trade_price(u.coins)),trade_ingredients(g,u.materials),.None,.None,upgrade_reason(g),"Upgrade",1,nil})
            trade_push(&m,{u.unlocks,"Higher levels also expand pen capacity.",.None,.None,"Preview",nil,1,nil})
        }
    case .Recipes, .Processor:
        m.title="Farm Workshop"; m.flavor="Make goods here and sell them at the Harvest Exchange."
        if g.panel==.Recipes {
            m.title="Cookbook Stall"; m.flavor="Faye: I'll pay a little extra for today's dish."
            trade_special_row(g,&m)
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
    case .Tools: return {kind=.Upgrade if index==0 else .Unlock_Preview,level=level}
    case .Recipes: return {kind=.Special if index==0 else .Recipe_Preview,item=row.item}
    case .Seeds,.Market,.Processor: return {kind=.Item,item=row.item}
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

trade_activate :: proc(g:^Game,row:Trade_Row) {
    if row.reason!="" { tell(g,row.reason); return }
    #partial switch g.panel {
    case .Seeds: _=buy_seed(g,row.item,row.count)
    case .Animals: _=buy_animal(g,row.beast)
    case .Market: _=sell(g,row.item,row.count)
    case .Tools: _=upgrade(g)
    case .Processor: _=craft(g,row.item,row.count)
    case .Recipes: _=sell_special(g,row.item)
    }
}

trade_dispatch :: proc(g:^Game,view:^Trade_View,menu:^Trade_Menu,shown,want:int,clicked,enter_pressed,enter_down:bool,mouse_row:int) {
    enter:=enter_pressed && !view.enter_held
    view.enter_held=enter_down || enter_pressed
    target:=trade_activation(clicked,enter,mouse_row,view.focus,menu.count)
    if target<0 { return }
    trade_focus_select(view,menu,target,g.level)
    trade_activate(g,menu.rows[target])
    after:=trade_menu(g,want)
    trade_focus_reconcile(view,&after,shown,g.level)
}

shop_update :: proc(g:^Game) {
    if trade_view.panel!=g.panel { trade_view={panel=g.panel,focus=-1} }
    want:=trade_modifier()
    m:=trade_menu(g,want)
    if m.title==nil { return }
    r:=trade_rect()
    shown:=trade_rows_visible(r)
    scroll:=int(rl.GetMouseWheelMove())
    steer:=int(ui_down())-int(ui_up())
    trade_prepare_focus(&trade_view,&m,shown,g.level,scroll,steer)
    click:=rl.IsMouseButtonPressed(.LEFT)
    p:=rl.GetMousePosition()
    if click && rl.CheckCollisionPointRec(p,trade_close_rect(r)) { g.panel=.None; shop_reset(); return }
    mouse_row:=-1
    if click {
        for i in 0..<min(shown,m.count-trade_view.offset) {
            if rl.CheckCollisionPointRec(p,trade_row_rect(r,i)) { mouse_row=i+trade_view.offset; break }
        }
    }
    enter_pressed:=ui_accept()
    enter_down:=ui_accept_held()
    trade_dispatch(g,&trade_view,&m,shown,want,click,enter_pressed,enter_down,mouse_row)
}

trade_draw_row :: proc(row:Trade_Row,r:rl.Rectangle,focused:bool) {
    hot:=rl.CheckCollisionPointRec(rl.GetMousePosition(),r)
    color:=rl.Color{231,219,186,255}
    if (hot || focused) && row.reason=="" { color={227,207,151,255} }
    if focused { rl.DrawRectangleRounded({r.x-2,r.y-2,r.width+4,r.height+4},0.2,7,TRADE_PINE) }
    rl.DrawRectangleRounded(r,0.2,7,color)
    trade_text(row.title,r.x+12,r.y+7,18,TRADE_INK)
    trade_text(row.detail,r.x+12,r.y+28,15,TRADE_INK)
    if row.reason!="" {
        reason := row.alert
        if reason==nil { reason=fmt.ctprintf("%s",row.reason) }
        x:=r.x+r.width-12-f32(rl.MeasureText(reason,15))
        rl.DrawCircle(c.int(x-9),c.int(r.y+14),3.5,TRADE_CLAY)
        trade_text(reason,x,r.y+7,15,TRADE_INK)
    } else {
        x:=r.x+r.width-12-f32(rl.MeasureText(row.action,15))
        trade_text(row.action,x,r.y+7,15,TRADE_PINE)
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

shop_draw :: proc(g:^Game) {
    m:=trade_menu(g,trade_modifier())
    if m.title==nil { return }
    r:=trade_rect()
    rl.DrawRectangle(0,0,rl.GetScreenWidth(),rl.GetScreenHeight(),{32,44,35,145})
    rl.DrawRectangleRounded({r.x+6,r.y+9,r.width,r.height},0.08,9,{30,39,29,160})
    rl.DrawRectangleRounded(r,0.08,9,TRADE_CREAM)
    trade_text(m.title,r.x+24,r.y+18,30,TRADE_PINE)
    trade_text(m.flavor,r.x+24,r.y+62,16,TRADE_INK)
    trade_text(fmt.ctprintf("%d g",g.coins),r.x+24,r.y+86,18,TRADE_PINE)
    close:=trade_close_rect(r)
    rl.DrawRectangleRounded(close,0.32,6,TRADE_PINE)
    trade_text("X",close.x+11,close.y+7,20,TRADE_CREAM)
    shown:=trade_rows_visible(r)
    offset:=0
    if trade_view.panel==g.panel { offset=clamp(trade_view.offset,0,max(0,m.count-shown)) }
    for i in 0..<min(shown,m.count-offset) {
        focused:=trade_view.panel==g.panel && trade_view.focus==i+offset
        trade_draw_row(m.rows[i+offset],trade_row_rect(r,i),focused)
    }
    if m.count==0 {
        empty:cstring="No produce to sell. Harvest something first."
        if g.panel==.Tools { empty="All farm upgrades are complete." }
        trade_text(empty,r.x+24,r.y+133,18,TRADE_INK)
    }
    footer:cstring="Click or Up/Down + Enter   |   Esc / X closes"
    if g.panel==.Seeds || g.panel==.Market || g.panel==.Processor {
        footer="Click or Up/Down + Enter: 1   |   Hold Shift: up to 5   |   Esc / X closes"
    }
    if m.count>shown {
        scroll_info:=fmt.ctprintf("%d-%d of %d  |  Wheel to scroll",offset+1,min(m.count,offset+shown),m.count)
        trade_text(scroll_info,r.x+r.width-24-f32(rl.MeasureText(scroll_info,15)),r.y+86,15,TRADE_INK)
    }
    tip:=trade_panel_tip(g)
    if tip!=nil { trade_text(tip,r.x+24,r.y+r.height-54,15,TRADE_INK) }
    trade_text(footer,r.x+24,r.y+r.height-32,16,TRADE_INK)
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
    test_require(trade_menu(&g).count==len(TRADE_SEEDS),"all rare seed stock is shown")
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

trade_tests :: proc() {
    trade_margin_tests()
    trade_transaction_tests()
    trade_upgrade_tests()
    trade_guidance_tests()
    trade_special_tests()
    trade_navigation_tests()
    trade_rare_tests()
    trade_sellout_focus_tests()
    trade_reordered_focus_tests()
}







