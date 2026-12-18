package cozy_farm_runtime

import "core:fmt"
import "core:strings"

market_outlook_crop_hint :: proc(g: ^Game, item: Item) -> cstring {
    if g==nil do return nil
    crop := pantry_crop(item)
    if crop==.None || sell_price(g,item)<=0 do return nil
    rule := CROP_RULES[crop]
    if rule.season_required<0 {
        return "Sow year-round. Sell held stock all year."
    }
    label := season_name(rule.season_required)
    if g.level<rule.unlock_level {
        return fmt.ctprintf("%s sowing needs Lv %d. Sell held stock all year.",label,rule.unlock_level)
    }
    days := days_until_crop_season(crop,g.day)
    if days==0 do return fmt.ctprintf("%s sowing open. Sell held stock all year.",label)
    if playable_day_after(g.day,days)<0 do return "No later sowing window. Held stock can still be sold."
    if days==1 do return fmt.ctprintf("%s sowing tomorrow. Sell held stock all year.",label)
    return fmt.ctprintf("%s sowing in %d days. Sell held stock all year.",label,days)
}

test_market_outlook_crop :: proc() {
    g := Game{day=8,level=0,coins=24}
    g.inv[.Berry]=2
    before := g.inv
    berry := market_outlook_crop_hint(&g,.Berry)
    test_require(strings.contains(string(berry),"Spring sowing in 21 days") &&
        strings.contains(string(berry),"Sell held stock all year") &&
        !can_plant_crop(.Berry,g.day,g.level) && sell_reason(&g,.Berry,1)=="" && g.inv==before,
        "market outlook keeps held spring harvest saleable during summer")

    g.day=7
    end_spring := market_outlook_crop_hint(&g,.Melon)
    g.day=8
    summer := market_outlook_crop_hint(&g,.Melon)
    test_require(strings.contains(string(end_spring),"Summer sowing tomorrow") &&
        strings.contains(string(summer),"Summer sowing open"),
        "market outlook follows the exact planting season boundary")

    g.day=22;g.level=1;g.inv[.Snow_Turnip]=1
    locked := market_outlook_crop_hint(&g,.Snow_Turnip)
    sellable := sell_reason(&g,.Snow_Turnip,1)==""
    g.level=2
    unlocked := market_outlook_crop_hint(&g,.Snow_Turnip)
    test_require(strings.contains(string(locked),"Winter sowing needs Lv 2") &&
        strings.contains(string(locked),"Sell held stock all year") && sellable &&
        strings.contains(string(unlocked),"Winter sowing open") && g.inv[.Snow_Turnip]==1,
        "market outlook reports planting upgrade without inventing a sale unlock")

    summer_game := Game{day=8}
    summer_wheat := market_outlook_crop_hint(&summer_game,.Wheat)
    winter_wheat := market_outlook_crop_hint(&g,.Wheat)
    test_require(market_peak_season(.Wheat)==3 &&
        string(summer_wheat)=="Sow year-round. Sell held stock all year." &&
        string(winter_wheat)==string(summer_wheat),
        "market outlook does not confuse a winter price peak with wheat's sowing dates")
    test_require(market_outlook_crop_hint(&g,.Wheat_Seed)==nil &&
        market_outlook_crop_hint(&g,.Moon_Plum_Seed)==nil &&
        market_outlook_crop_hint(&g,.Egg)==nil && market_outlook_crop_hint(&g,.Bread)==nil &&
        market_outlook_crop_hint(&g,Item(999))==nil && market_outlook_crop_hint(nil,.Wheat)==nil,
        "market outlook crop note is limited to harvested crop outputs")
}

