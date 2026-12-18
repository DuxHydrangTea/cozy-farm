package cozy_farm_runtime

import "core:fmt"

Artisan_Spread :: struct {valid:bool, batches,raw,prepared,delta:int}

// Gross value gained by processing the shown batch, not a prediction of profit.
artisan_spread :: proc(g:^Game, output:Item, n:int)->(s:Artisan_Spread) {
    if g==nil || !playable_day(g.day) || n<1 || n>TRADE_BATCH {return}
    for recipe in TRADE_RECIPES {
        if recipe.output!=output {continue}
        s.batches=n
        s.prepared=market_quote(output,g.day)*n
        for material in recipe.materials {
            if material.item!=.None {
                s.raw+=market_quote(material.item,g.day)*material.count*n
            }
        }
        s.valid=s.raw>0 && s.prepared>0
        s.delta=s.prepared-s.raw
        return
    }
    return
}

artisan_spread_copy :: proc(s:Artisan_Spread,vi:bool)->string {
    if !s.valid {return ""}
    if vi {return fmt.tprintf("%d mẻ: %+d xu so với bán nguyên liệu theo giá chợ hôm nay.",s.batches,s.delta)}
    return fmt.tprintf("%d batch(es): %+d g vs selling ingredients at today's Market prices.",s.batches,s.delta)
}

test_artisan_spread :: proc() {
    g:=new_game()
    g.panel=.Processor;g.level=4
    g.inv[.Wheat]=2;g.inv[.Egg]=1;g.stash[.Wheat]=40
    valid:=true
    for day in 1..=(DAYS_PER_SEASON*4) {
        g.day=day
        before:=g
        for recipe in TRADE_RECIPES {
            raw:=0
            for input in recipe.materials {
                if input.item!=.None {raw+=input.count*sell_price(&g,input.item)}
            }
            one:=artisan_spread(&g,recipe.output,1)
            five:=artisan_spread(&g,recipe.output,5)
            valid=valid && g==before && one.valid && five.valid && one.raw==raw &&
                one.prepared==sell_price(&g,recipe.output) && one.delta==one.prepared-raw &&
                five.raw==5*raw && five.prepared==5*one.prepared && five.delta==5*one.delta
        }
    }
    test_require(valid,"artisan comparison uses every real seasonal Market input and output quote, not bags, chests, or Faye")
    m:=trade_menu(&g,5)
    test_require(m.rows[0].count==1 && artisan_spread(&g,m.rows[0].item,m.rows[0].count).batches==1,
        "artisan comparison scales to the actually shown batch under constrained bag stock")
    test_require(!artisan_spread(&g,.Egg,1).valid && !artisan_spread(&g,.Bread,0).valid &&
        !artisan_spread(&g,.Bread,TRADE_BATCH+1).valid &&
        artisan_spread_copy({valid=true,batches=1,delta=-2},true)!="",
        "artisan comparisons reject unrecognized terms and represent negative spreads")
}
