package cozy_farm_runtime

import "core:fmt"
import "core:strings"

WORKSHOP_SEED_LEVEL :: 2
WORKSHOP_SEED_RECIPES :: [2]Trade_Recipe{
    {.Berry_Seed,WORKSHOP_SEED_LEVEL,{{.Berry,2},{},{}}},
    {.Melon_Seed,WORKSHOP_SEED_LEVEL,{{.Melon,2},{},{}}},
}

workshop_seed_keep_rows :: proc(g:^Game,m:^Trade_Menu,want:int) {
    if g.panel!=.Processor {return}
    for recipe in WORKSHOP_SEED_RECIPES {
        input:=recipe.materials[0].item
        n:=trade_craft_count(g,recipe,want)
        reason:=recipe_reason(g,recipe,n)
        alert:cstring
        if reason=="" {
            candidate:=g^
            candidate.inv[input]-=recipe.materials[0].count*n
            warning:=delivery_change(g,&candidate)
            if warning.npc_loss>0 || warning.courier_loss || warning.joint_loss>0 {
                alert="May use goods ready to deliver"
            }
        }
        detail:=fmt.ctprintf("%s %d/%d | %s",item_name(input),g.inv[input],2*n,
            "May use delivery stock" if alert!=nil else "Plant in season")
        trade_push(m,{fmt.ctprintf("Keep %s | Level %d",item_name(recipe.output),recipe.level),detail,
            recipe.output,.None,reason,fmt.ctprintf("Keep %d",n),n,alert,.Save_Seeds})
    }
}

test_workshop_seed_keep :: proc() {
    g:=new_game()
    g.panel=.Processor
    g.day=5
    g.level=2
    amount:=order_amount_for(g.day,.Berry)
    g.inv[.Berry]=amount
    g.inv[.Melon]=2
    m:=trade_menu(&g,1)
    berry,melon:Trade_Row
    for row in m.rows[:m.count] {
        if row.variant!=.Save_Seeds {continue}
        if row.item==.Berry_Seed {berry=row}
        if row.item==.Melon_Seed {melon=row}
    }
    before:=g
    test_require(berry.reason=="" && melon.reason=="" && row_key_seed_save(berry)!=row_key_seed_save(melon) &&
        berry.alert!=nil && strings.contains(string(berry.detail),"delivery") && g==before,
        "Farm R3 Workshop shows distinct seed recipes and a read-only ready-delivery warning")
    receipt:=trade_activate_receipt(&g,berry)
    test_require(receipt.kind==.Craft && receipt.count==1 && receipt.total==0 && g.inv[.Berry_Seed]==1 &&
        g.inv[.Berry]==amount-2 && g.coins==before.coins && !can_plant_crop(.Melon,g.day,g.level),
        "Farm R3 keeping seed consumes two real crops, no money, and never bypasses season rules")
    g.inv[.Melon_Seed]=INV_LIMIT
    before=g
    test_require(!craft(&g,.Melon_Seed,1,.Save_Seeds) && g.inv==before.inv,
        "Farm R3 a full destination never consumes produce")
    g.inv[.Melon_Seed]=0
    g.inv[.Melon]=1
    before=g
    test_require(!craft(&g,.Melon_Seed,1,.Save_Seeds) && g.inv==before.inv,
        "Farm R3 short ingredients never give a free seed")
    g.inv[.Melon]=2
    test_require(craft(&g,.Melon_Seed,1,.Save_Seeds) && g.inv[.Melon]==0 && g.inv[.Melon_Seed]==1,
        "Farm R3 melon remains a distinct valid Workshop recipe")
    other_panels:=[2]Panel{.Seeds,.Recipes}
    for panel in other_panels {
        g.panel=panel
        m=trade_menu(&g,1)
        exposed:=false
        for row in m.rows[:m.count] {if row.variant==.Save_Seeds {exposed=true}}
        test_require(!exposed && !craft(&g,.Berry_Seed,1,.Save_Seeds),
            "Farm R3 seasonal baskets and recipe stall never expose Workshop-only seed conversion")
    }
}

row_key_seed_save :: proc(row:Trade_Row)->Trade_Row_Key {
    menu:=Trade_Menu{count=1}
    menu.rows[0]=row
    return trade_row_key(.Processor,&menu,0,WORKSHOP_SEED_LEVEL)
}
