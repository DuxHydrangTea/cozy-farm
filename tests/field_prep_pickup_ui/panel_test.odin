package r22_field_prep_ui_tests

import "core:testing"
import farm "../../src/cozy_farm"

@(test)
all_eight_pickup_cards_fit :: proc(t:^testing.T) {
    r:=farm.field_prep_bounds(960,600)
    p:=farm.Field_Prep_Pickup_Plan{status=.Ready,total=8,kinds=8}
    p.amounts[.Fertilizer]=1
    for crop in farm.Crop {
        if crop==.None {continue}
        p.amounts[farm.crop_seed(crop)]=1
    }
    testing.expect(t,farm.field_prep_pickup_review_visible(p))
    entry:=farm.field_prep_pickup_entry_rect(r)
    confirm:=farm.field_prep_pickup_confirm_rect(r)
    cancel:=farm.field_prep_pickup_cancel_rect(r)
    testing.expect(t,entry.y+entry.height<confirm.y && cancel.x+cancel.width<confirm.x &&
        confirm.x+confirm.width<r.x+r.width)
    for i in 0..<8 {
        b:=farm.field_prep_pickup_item_rect(r,i)
        testing.expect(t,b.x>=r.x && b.y>=r.y && b.x+b.width<=r.x+r.width && b.y+b.height<confirm.y)
        if i>=2 {
            earlier:=farm.field_prep_pickup_item_rect(r,i-2)
            testing.expect(t,earlier.y+earlier.height<b.y)
        }
        if i%2==1 {
            earlier:=farm.field_prep_pickup_item_rect(r,i-1)
            testing.expect(t,earlier.x+earlier.width<b.x)
        }
    }
    for crop in farm.Crop {
        if crop==.None {continue}
        name:=farm.chest_vi_item(farm.crop_seed(crop))
        testing.expect(t,farm.vi_supported(name) && farm.vi_width(name,18)<=318)
    }
    p.amounts[.Egg]=1;p.total+=1;p.kinds+=1
    testing.expect(t,!farm.field_prep_pickup_review_visible(p))
    p.amounts[.Egg]=0;p.total-=1;p.kinds-=1;p.total+=1
    testing.expect(t,!farm.field_prep_pickup_review_visible(p))
}
