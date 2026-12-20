package paired_workshop_ui_tests

import "core:fmt"
import "core:testing"
import farm "../../src/cozy_farm"
import rl "vendor:raylib"

@(test)
quantity_follows_recipe_not_slot :: proc(t:^testing.T) {
    g:=farm.new_game();g.level=4
    p:=farm.Paired_Workshop{}
    farm.paired_workshop_open(&p)
    farm.paired_workshop_select(&g,&p,0);farm.paired_workshop_select(&g,&p,4)
    testing.expect(t,p.first_count==1 && p.second_count==1)
    for _ in 0..<7 { _=farm.paired_workshop_adjust(&p,4,1) }
    testing.expect(t,p.second_count==5 && p.first_count==1 && !farm.paired_workshop_adjust(&p,4,1))
    farm.paired_workshop_select(&g,&p,0)
    testing.expect(t,p.first==4 && p.first_count==5 && p.second==-1 && p.second_count==1)
    farm.paired_workshop_select(&g,&p,5)
    testing.expect(t,p.first_count==5 && p.second==5 && p.second_count==1)
    farm.paired_workshop_select(&g,&p,3)
    testing.expect(t,p.first_count==5 && p.second==3 && p.second_count==1)
    testing.expect(t,!farm.paired_workshop_adjust(&p,1,1) && !farm.paired_workshop_adjust(&p,3,-1))
}

@(test)
review_regions_and_truthful_counts :: proc(t:^testing.T) {
    r:=rl.Rectangle{95,42,770,516}
    first,second:=farm.paired_workshop_confirm_rect(r),farm.paired_workshop_button(r)
    testing.expect(t,first.x+first.width<second.x)
    for i in 0..<6 {
        b:=farm.paired_workshop_quote_item_rect(r,i)
        testing.expect(t,b.x+b.width<r.x+r.width && b.y+b.height<first.y)
        if i>=2 {
            earlier:=farm.paired_workshop_quote_item_rect(r,i-2)
            testing.expect(t,earlier.y+earlier.height<b.y)
        }
    }
    g:=farm.new_game();g.level=3;g.player=farm.PROCESS_POS;g.panel=.Processor
    g.inv[.Wheat]=9;g.inv[.Egg]=5;g.inv[.Sunflower]=3
    q:=farm.paired_batch_quote(&g,0,4,2,3)
    testing.expect(t,q.status==.Ready && farm.paired_workshop_quote_visible(q))
    for item,i in q.outputs {
        n:=fmt.tprintf("+%d  %s",q.counts[i],farm.chest_vi_item(item))
        testing.expect(t,farm.vi_supported(n) && farm.vi_width(n,16)<=331)
    }
    q.produces[.Wheat]=1
    testing.expect(t,!farm.paired_workshop_quote_visible(q),"unlisted third output may never confirm")
}
