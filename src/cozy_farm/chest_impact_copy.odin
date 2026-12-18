package cozy_farm_runtime

import "core:fmt"
import "core:strings"

// Input is the loss of already-ready, due-today deliveries, not all open jobs.
// Text alone never blocks a transfer, marks it confirmed, or changes stock.
chest_impact_caption :: proc(quest_loss:int,courier_loss,armed,vi:bool)->string {
    records:Quest_State
    capacity:=len(records.records)*len(records.records[0])
    if quest_loss<0 || quest_loss>capacity || (quest_loss==0 && !courier_loss) do return ""

    if vi {
        affected:="đơn giao hàng"
        if quest_loss>0 {
            affected=fmt.tprintf("%d đơn NPC + đơn giao hàng",quest_loss) if courier_loss else
                fmt.tprintf("%d đơn NPC",quest_loss)
        }
        next:="Enter/A lần nữa: cất." if armed else "Có thể lấy lại."
        return fmt.tprintf("Cất sẽ thiếu hàng hôm nay: %s. %s",affected,next)
    }

    affected:="Courier"
    if quest_loss>0 {
        affected=fmt.tprintf("%d NPC + Courier orders",quest_loss) if courier_loss else
            fmt.tprintf("%d NPC %s",quest_loss,"order" if quest_loss==1 else "orders")
    }
    next:="Enter/A again to move." if armed else "Take stock back later."
    return fmt.tprintf("Short today if moved: %s. %s",affected,next)
}

chest_joint_caption :: proc(n:int,armed,vi:bool)->string {
    if n<=0 {return ""}
    if vi {
        tail:="Enter/A lần nữa: cất." if armed else ""
        return fmt.tprintf("Cất đồ: giao chung với đơn chợ ít hơn %d đơn NPC. %s",n,tail)
    }
    tail:="Enter/A again to store." if armed else ""
    return fmt.tprintf("Storing leaves %d fewer NPC with Courier. %s",n,tail)
}

test_chest_impact_copy :: proc() {
    test_require(chest_impact_caption(0,false,true,false)=="" &&
        chest_impact_caption(0,false,false,true)=="" &&
        chest_impact_caption(-1,true,false,true)=="" &&
        chest_impact_caption(5,true,true,false)=="",
        "chest shows no delivery warning for safe or invalid impact")

    due:=chest_impact_caption(1,false,false,false)
    courier:=chest_impact_caption(0,true,false,false)
    review:=chest_impact_caption(2,true,true,false)
    local_review:=chest_impact_caption(2,true,true,true)
    test_require(due=="Short today if moved: 1 NPC order. Take stock back later." &&
        courier=="Short today if moved: Courier. Take stock back later." &&
        strings.contains(review,"2 NPC + Courier orders") && strings.contains(review,"Enter/A again to move") &&
        strings.contains(local_review,"2 đơn NPC + đơn giao hàng") &&
        strings.contains(local_review,"Enter/A lần nữa: cất."),
        "chest impact text distinguishes NPC and Courier shortages and asks for the second confirm")

    choices:=[2]bool{false,true}
    fits:=true
    for n in 0..=4 {
        for courier_loss in choices {
            for armed in choices {
                en:=chest_impact_caption(n,courier_loss,armed,false)
                vi:=chest_impact_caption(n,courier_loss,armed,true)
                fits=fits && len(en)<70 && vi_supported(vi) && vi_width(vi,15)<=720
            }
        }
    }
    test_require(fits,"chest impact caption fits the English and Vietnamese review line")
}
