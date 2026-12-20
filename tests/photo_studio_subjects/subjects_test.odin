package photo_studio_subjects

import "core:strings"
import "core:testing"
import farm "../../src/cozy_farm"

@(test)
field_subjects_follow_planted_slots :: proc(t:^testing.T) {
    g:=farm.new_game(); g.level=1
    empty:=farm.photo_farm_anchors(&g)[1]
    testing.expect(t,string(empty.label)=="Crop field")
    g.plots[0]={crop=.Wheat,growth=0.5}; g.plots[7]={crop=.Berry,growth=0.4}
    p0,_:=farm.farm_chores_marker_point(&g,{target={kind=.Plot,index=0},crop=.Wheat})
    p7,_:=farm.farm_chores_marker_point(&g,{target={kind=.Plot,index=7},crop=.Berry})
    grown:=farm.photo_farm_anchors(&g)[1]
    testing.expect(t,string(grown.label)=="Planted field" && grown.target==(p0+p7)*0.5)
    g.plots[7].growth=1;g.inv[.Berry]=farm.INV_LIMIT
    // A full bag blocks collection but does not make a ripe crop invisible in a photo.
    ripe:=farm.photo_farm_anchors(&g)[1]
    testing.expect(t,string(ripe.label)=="Ripe crops" && ripe.target==p7)
    g.plots[35]={crop=.Wheat,growth=1}
    testing.expect(t,farm.photo_farm_anchors(&g)[1]==ripe)
}

@(test)
photo_pen_prioritizes_real_subjects :: proc(t:^testing.T) {
    g:=farm.new_game(); g.level=4
    testing.expect(t,string(farm.photo_farm_anchors(&g)[2].label)=="Duck pond")
    g.animals[0]={kind=.Cow};g.animals[1]={kind=.Sheep};g.animals[2]={kind=.Cow}
    testing.expect(t,string(farm.photo_farm_anchors(&g)[2].label)=="Cow pasture")
    g.animals[1].progress=1
    r:=farm.photo_farm_anchors(&g)[2]
    testing.expect(t,string(r.label)=="Sheep pen" && r.target==farm.pen_pos(.Sheep))
    g.animals[3]={kind=.Bee,progress=1};g.animals[4]={kind=.Bee,progress=1}
    before:=g
    testing.expect(t,string(farm.photo_farm_anchors(&g)[2].label)=="Apiary")
    testing.expect(t,g.animals==before.animals && g.coins==before.coins && g.inv==before.inv)
}

@(test)
town_subjects_follow_real_clock_and_valid_pin :: proc(t:^testing.T) {
    g:=farm.new_game()
    g.area=.Town;g.day=farm.DAYS_PER_SEASON;g.clock=farm.FESTIVAL_OPEN-1
    testing.expect(t,string(farm.photo_town_anchors(&g)[0].label)=="Fountain Plaza")
    g.clock=farm.FESTIVAL_OPEN
    fair:=farm.photo_town_anchors(&g)[0]
    testing.expect(t,string(fair.label)=="Festival guests" && fair.target==(farm.npc_position(&g,0)+farm.npc_position(&g,1))*0.5)
    g.clock=farm.FESTIVAL_CLOSE
    testing.expect(t,string(farm.photo_town_anchors(&g)[0].label)=="Fountain Plaza")
    g.day=2;g.clock=27;farm.npc_update(&g,0);_=farm.quest_accept(&g,0,0)
    farm.npc_open(&g,0);farm.favor_track_toggle(&g,0,0)
    before:=g
    pinned:=farm.photo_town_anchors(&g)[2]
    testing.expect(t,string(pinned.label)=="Mira" && pinned.target==farm.npc_position(&g,0))
    testing.expect(t,g.guide==before.guide && g.quests==before.quests)
    g.quests.records[0][0].offer_day+=1
    testing.expect(t,string(farm.photo_town_anchors(&g)[2].label)=="Seed Shop")
}

@(test)
capture_context_and_previous_photo :: proc(t:^testing.T) {
    g:=farm.new_game();g.day=9;g.area=.Town
    name:="cozy-photo-day000009-town-studio-aBc21.png"
    farm.photo_receipt_record(&g,.Saved,"screenshots/cozy-photo-day000009-town-studio-aBc21.png")
    r:=g.photo_receipt
    testing.expect(t,r.studio && r.context_known && r.day==9 && r.area==.Town)
    testing.expect(t,strings.contains(farm.photo_context_heading(&r,false),"Studio photo") &&
        strings.contains(farm.photo_context_heading(&r,true),"Thị trấn, ngày 9"))
    farm.photo_receipt_record(&g,.Write_Failed)
    rows:=farm.photo_receipt_rows(&g.photo_receipt,false,648)
    testing.expect(t,rows.count==4 && strings.contains(rows.lines[0],"Could not write") &&
        rows.lines[2]=="Previously saved photo:" && rows.lines[3]==name)
    farm.photo_receipt_record(&g,.Capture_Failed)
    testing.expect(t,string(g.photo_receipt.prior[:g.photo_receipt.prior_count])==name)
    farm.photo_receipt_record(&g,.Saved,"screenshots/cozy-photo-day000009-town-Z93.png")
    testing.expect(t,!g.photo_receipt.studio && g.photo_receipt.context_known && g.photo_receipt.prior_count==0 &&
        strings.contains(farm.photo_context_heading(&g.photo_receipt,false),"Quick photo"))
    farm.photo_receipt_record(&g,.Saved,"other.png")
    testing.expect(t,g.photo_receipt.count==0 && !g.photo_receipt.context_known)
    farm.photo_receipt_record(&g,.Folder_Protected)
    testing.expect(t,g.photo_receipt.prior_count==0 && farm.photo_receipt_current(&g))
}

@(test)
vi_subjects_and_controls_fit :: proc(t:^testing.T) {
    labels:=[]cstring{"Planted field","Ripe crops","Apiary","Sheep pen","Cow pasture","Mira","Theo","Festival guests"}
    for label in labels {
        text:=farm.photo_overlay_vi_subject(label)
        testing.expect(t,text!="Tự do" && farm.vi_supported(text) && farm.vi_width(text,14)<180)
    }
    keyboard,ka:=farm.photo_vi_controls(false); pad,pa:=farm.photo_vi_controls(true)
    view:=farm.photo_overlay_layout(960,600)
    footers:=[]string{keyboard,ka,pad,pa}
    for line in footers {
        testing.expect(t,farm.vi_supported(line),line)
        testing.expect(t,farm.photo_overlay_vi_size(line,view.footer.width-20,14)>=13,line)
    }
    testing.expect(t,strings.contains(keyboard,"Home") && strings.contains(ka,"F2") && !strings.contains(ka,"R3"))
    testing.expect(t,strings.contains(pad,"RB") && strings.contains(pa,"R3") && !strings.contains(pa,"F11"))
}
