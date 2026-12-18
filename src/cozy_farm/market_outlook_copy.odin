package cozy_farm_runtime

import "core:fmt"
import "core:strings"

// The calendar view supplies Market unit quotes and the first best index.
// Captioning does not compute a different quote, inspect stock, or sell anything.
market_outlook_caption :: proc(view:^Market_Outlook_View)->(first,second:cstring) {
    if view==nil || view.item==.None || view.count<1 || view.count>len(view.days) ||
        view.bag<0 || view.best<0 || view.best>=view.count {
        return "No Market forecast for this item.","Choose a sellable item to compare daily quotes."
    }
    best:=view.days[view.best]
    if best.day<1 || best.unit<1 {
        return "No Market forecast for this item.","Choose a sellable item to compare daily quotes."
    }
    if view.count==1 {
        return fmt.ctprintf("Today only: Day %d, %dc each | Bag: %d",best.day,best.unit,view.bag),
            "Sell separately at Market; not a Courier payout."
    }
    dates:="Today + 1 day" if view.count==2 else fmt.tprintf("Today + %d days",view.count-1)
    return fmt.ctprintf("%s | Best: Day %d, %dc each (ties: earliest) | Bag: %d",
        dates,best.day,best.unit,view.bag),
        "Compare quotes. Sell separately at Market; not a Courier payout."
}

test_market_outlook_copy :: proc() {
    preview:=Market_Outlook_View{item=.Wheat,count=7,bag=5,best=2}
    for i in 0..<len(preview.days) {
        preview.days[i]={day=6+i,unit=10}
    }
    preview.days[2].unit=14
    preview.days[4].unit=14
    before:=preview
    first,second:=market_outlook_caption(&preview)
    test_require(string(first)=="Today + 6 days | Best: Day 8, 14c each (ties: earliest) | Bag: 5" &&
        strings.contains(string(second),"Sell separately at Market") &&
        strings.contains(string(second),"not a Courier payout") && preview==before &&
        controls_nav_ascii(first,80) && controls_nav_ascii(second,80),
        "Market Outlook caption reflects the earliest best quote and current bag without changing its view")

    empty:=Market_Outlook_View{best=-1}
    blank,_:=market_outlook_caption(&empty)
    absent,_:=market_outlook_caption(nil)
    preview.best=7
    invalid,_:=market_outlook_caption(&preview)
    test_require(string(blank)=="No Market forecast for this item." && string(blank)==string(absent) && string(blank)==string(invalid),
        "Market Outlook caption gives no forecast for an empty, missing, or invalid view")
}
