package cozy_farm_runtime

Compost_Blend :: enum { Field_Mulch, Orchard_Compost }
Compost_Status :: enum { OK, Invalid_Blend, Invalid_Count, Insufficient_Stock, Destination_Full }
Compost_Ingredient :: struct { item: Item, count: int }
Compost_Recipe :: struct {
    title: cstring,
    materials: [2]Compost_Ingredient,
    fertilizer_per_batch: int,
}
Compost_Quote :: struct {
    status: Compost_Status,
    max_batches, fertilizer_out: int,
    missing: Compost_Ingredient,
    reserve_item: Item, // Non-blocking: first crop that would be depleted.
    shortages, remaining: [2]int,
    room_required: int,
    input_market_value, output_market_value: int, // Gross comparison only; no transaction.
    depleted: [2]bool,
}

COMPOST_MAX_BATCH :: 99
@(rodata) COMPOST_RECIPES := [Compost_Blend]Compost_Recipe{
    .Field_Mulch = {"Field Mulch", {{.Wheat, 1}, {.Berry, 1}}, 2},
    .Orchard_Compost = {"Orchard Compost", {{.Melon, 1}, {.Pumpkin, 1}}, 4},
}

compost_recipe :: proc(blend: Compost_Blend) -> Compost_Recipe {
    if int(blend)<0 || int(blend)>=len(COMPOST_RECIPES) do return {}
    return COMPOST_RECIPES[blend]
}

compost_quote :: proc(g: ^Game, blend: Compost_Blend, count := 1) -> (q: Compost_Quote) {
    recipe := compost_recipe(blend)
    output := recipe.fertilizer_per_batch
    if output <= 0 {
        q.status = .Invalid_Blend
        return
    }
    room := max(0, INV_LIMIT-g.inv[.Fertilizer])
    q.max_batches = min(COMPOST_MAX_BATCH, room/output)
    for m in recipe.materials {
        q.max_batches = min(q.max_batches, g.inv[m.item]/m.count)
    }
    if count <= 0 || count > COMPOST_MAX_BATCH {
        q.status = .Invalid_Count
        return
    }
    q.fertilizer_out = count*output
    q.output_market_value=q.fertilizer_out*sell_price(g,.Fertilizer)
    q.room_required = max(0,q.fertilizer_out-room)
    for m,i in recipe.materials {
        q.input_market_value+=m.count*count*sell_price(g,m.item)
        net:=g.inv[m.item]-m.count*count
        q.shortages[i]=max(0,-net)
        q.remaining[i]=max(0,net)
        if net<0 && q.missing.item==.None {
            q.missing={m.item,-net}
        }
    }
    if q.missing.item!=.None {
        q.status=.Insufficient_Stock
    } else if q.room_required>0 {
        q.status=.Destination_Full
    } else {
        for m,i in recipe.materials {
            q.depleted[i]=q.remaining[i]==0
            if q.depleted[i] && q.reserve_item==.None do q.reserve_item=m.item
        }
    }
    return
}

Compost_Notice :: enum {Invalid, Short, Full, Made, Last_One, Last_Both}
compost_notice_text :: proc(result:Compost_Notice,vi:bool)->string {
    switch result {
    case .Invalid: return "Chọn loại phân ủ và số mẻ hợp lệ." if vi else "Choose a compost blend and valid quantity."
    case .Short: return "Không đủ nông sản để ủ phân." if vi else "Not enough surplus crops for this blend."
    case .Full: return "Hãy chừa chỗ cho phân bón trong túi." if vi else "Make room for the fertilizer in your bag."
    case .Made: return "Đã ủ phân từ nông sản dư." if vi else "Compost made from surplus crops."
    case .Last_One: return "Đã ủ phân. Dùng hết một loại nông sản." if vi else "Compost made. You used the last of one crop."
    case .Last_Both: return "Đã ủ phân. Dùng hết cả hai loại nông sản." if vi else "Compost made. You used the last of both crops."
    }
    return ""
}

compost_notice_matches :: proc(message:string,vi:bool)->bool {
    for event in Compost_Notice {
        if message==compost_notice_text(event,vi) {return true}
    }
    return false
}

compost_panel_feedback :: proc(g:^Game)->string {
    if g.notice_t>0 && compost_notice_matches(g.notice,g.vi_ui) {return g.notice}
    return ""
}

compost_make :: proc(g: ^Game, blend: Compost_Blend, count := 1) -> bool {
    q := compost_quote(g,blend,count)
    switch q.status {
    case .Invalid_Blend,.Invalid_Count: tell(g,compost_notice_text(.Invalid,g.vi_ui))
    case .Insufficient_Stock: tell(g,compost_notice_text(.Short,g.vi_ui))
    case .Destination_Full: tell(g,compost_notice_text(.Full,g.vi_ui))
    case .OK:
        // The immutable quote validates both ingredients and output before the one inventory commit.
        recipe := compost_recipe(blend)
        next := g.inv
        for m in recipe.materials {
            next[m.item] -= m.count*count
        }
        next[.Fertilizer] += q.fertilizer_out
        g.inv = next
        event:=Compost_Notice.Last_Both if q.depleted[0] && q.depleted[1] else .Last_One if q.reserve_item!=.None else .Made
        tell(g,compost_notice_text(event,g.vi_ui))
        return true
    }
    return false
}

test_compost :: proc() {
    test_compost_prepared()
    g := new_game()
    starting_coins := g.coins
    q := compost_quote(&g,.Field_Mulch)
    test_require(q.status==.Insufficient_Stock && q.max_batches==0 &&
        q.missing.item==.Wheat && q.missing.count==1 && !compost_make(&g,.Field_Mulch) &&
        g.inv[.Wheat_Seed]==6 && g.inv[.Fertilizer]==0,
        "compost starter seeds cannot become free fertilizer")
    g.inv[.Wheat]=2; g.inv[.Berry]=3
    q = compost_quote(&g,.Field_Mulch,2)
    test_require(q.status==.OK && q.max_batches==2 && q.fertilizer_out==4 &&
        q.reserve_item==.Wheat && g.inv[.Wheat]==2,
        "compost quote warns before spending the last wheat")
    test_require(compost_make(&g,.Field_Mulch,2) && g.inv[.Wheat]==0 && g.inv[.Berry]==1 &&
        g.inv[.Fertilizer]==4 && g.coins==starting_coins,
        "compost blend exchanges exact stock without minting coins")
    g.inv[.Melon]=2; g.inv[.Pumpkin]=2
    g.inv[.Fertilizer]=INV_LIMIT-3
    q = compost_quote(&g,.Orchard_Compost)
    test_require(q.status==.Destination_Full && q.max_batches==0 &&
        !compost_make(&g,.Orchard_Compost) && g.inv[.Melon]==2 &&
        g.inv[.Pumpkin]==2 && g.inv[.Fertilizer]==INV_LIMIT-3,
        "compost saturated bag never consumes either ingredient")
    g.inv[.Fertilizer]=INV_LIMIT-4
    test_require(compost_make(&g,.Orchard_Compost) && g.inv[.Fertilizer]==INV_LIMIT &&
        g.inv[.Melon]==1 && g.inv[.Pumpkin]==1,
        "compost destination can fill exactly to its cap")
    g.inv[.Fertilizer]=0; g.inv[.Melon]=4; g.inv[.Pumpkin]=0
    q = compost_quote(&g,.Orchard_Compost,2)
    test_require(q.status==.Insufficient_Stock && q.missing.item==.Pumpkin && q.missing.count==2 &&
        !compost_make(&g,.Orchard_Compost,2) && g.inv[.Melon]==4,
        "compost second ingredient shortage stays atomic")
    test_require(compost_quote(&g,.Field_Mulch,0).status==.Invalid_Count &&
        compost_quote(&g,.Field_Mulch,-1).status==.Invalid_Count &&
        compost_quote(&g,.Field_Mulch,1<<30).status==.Invalid_Count &&
        compost_quote(&g,Compost_Blend(9)).status==.Invalid_Blend &&
        !compost_make(&g,.Orchard_Compost,COMPOST_MAX_BATCH+1),
        "compost rejects invalid counts and blend before multiplication")
    test_compost_projection()
    test_compost_value()
}

test_compost_projection :: proc() {
    g:=new_game()
    g.inv[.Wheat]=1; g.inv[.Berry]=2; g.inv[.Fertilizer]=INV_LIMIT-1
    got:=compost_quote(&g,.Field_Mulch,5)
    test_require(got.status==.Insufficient_Stock && got.shortages==[2]int{4,3} &&
        got.missing=={.Wheat,4} && got.room_required==9 && got.remaining==[2]int{0,0},
        "five compost batches show both crop shortages and exact destination deficit")
    test_require(!compost_make(&g,.Field_Mulch,5) && g.inv[.Wheat]==1 && g.inv[.Berry]==2,
        "invalid compost projection spends neither crop")
    g.inv[.Wheat]=2; g.inv[.Berry]=2; g.inv[.Fertilizer]=INV_LIMIT-4
    got=compost_quote(&g,.Field_Mulch,2)
    test_require(got.status==.OK && got.max_batches==2 && got.depleted==[2]bool{true,true} &&
        got.remaining==[2]int{0,0} && got.room_required==0,
        "exact fit compost quote projects both crops running out without spending them")
    g.vi_ui=true
    test_require(compost_make(&g,.Field_Mulch,2) && g.inv[.Fertilizer]==INV_LIMIT &&
        compost_panel_feedback(&g)=="Đã ủ phân. Dùng hết cả hai loại nông sản.",
        "compost warns in Vietnamese when both stocks are used up")
}

test_compost_value :: proc() {
    g := new_game()
    g.inv[.Wheat]=INV_LIMIT; g.inv[.Berry]=INV_LIMIT
    test_require(compost_quote(&g,.Field_Mulch,COMPOST_MAX_BATCH).max_batches==COMPOST_MAX_BATCH,
        "compost quote caps the maximum batch quantity")
    profitable := false
    for day in 1..=(DAYS_PER_SEASON*4) {
        g.day=day
        for blend in Compost_Blend {
            recipe := compost_recipe(blend)
            market_cost := 0
            for m in recipe.materials { market_cost += m.count*sell_price(&g,m.item) }
            if recipe.fertilizer_per_batch*sell_price(&g,.Fertilizer) >= market_cost do profitable = true
        }
    }
    test_require(!profitable,"compost is a convenience tradeoff, not a resale arbitrage")
}

