package cozy_farm_runtime

import "core:fmt"

// No order priority. NPCs are only the active due-today requests with bag
// stock individually. We enumerate the at-most-four records and include
// today's Courier as a separate, optional commitment.
Delivery_Cofit :: struct {
    courier:Order_Offer,
    courier_stock:bool,
    npc_stock,npc_ready,npc_with_courier:int,
    bag_gap,space,payout,coin_gap:i64,
}
delivery_cofit :: proc(g:^Game)->(v:Delivery_Cofit) {
    limit:=min(Q_COINS_MAX,TRADE_COIN_LIMIT)
    if g==nil || g.coins<0 || g.coins>limit {return}
    v.space=i64(limit-g.coins)
    v.courier=order_offer(g)
    v.courier_stock=v.courier.status==.Ready || v.courier.status==.Pouch_Full
    requested:[4]Quest_Record
    count:=0
    for board in g.quests.records {
        for q in board {
            if q.status!=.Active || quest_playable_deadline(q)!=g.day {continue}
            status:=quest_delivery_status(g,q)
            if status!=.Ready && status!=.Pouch_Full {continue}
            requested[count]=q
            count+=1
        }
    }
    best_count:=-1
    for mask in 0..<(1<<uint(count)) {
        bag:[Item]int
        total:i64
        n:=0
        fits:=true
        for q,i in requested[:count] {
            if mask & (1<<uint(i))==0 {continue}
            bag[q.item]+=q.qty
            if bag[q.item]>g.inv[q.item] {fits=false;break}
            n+=1
            total+=i64(q.reward)
        }
        if !fits {continue}
        v.npc_stock=max(v.npc_stock,n)
        if total<=v.space {v.npc_ready=max(v.npc_ready,n)}
        if !v.courier_stock {continue}
        item:=v.courier.item
        combined:=total+i64(v.courier.reward)
        extra:=i64(max(0,bag[item]+v.courier.amount-g.inv[item]))
        if extra==0 && combined<=v.space {v.npc_with_courier=max(v.npc_with_courier,n)}
        // Retain the maximum bag-supported NPC count, then choose the smallest
        // common-item shortage and lowest payout among those equal alternatives.
        if n>best_count || (n==best_count && (extra<v.bag_gap || (extra==v.bag_gap && combined<v.payout))) {
            best_count,v.bag_gap,v.payout=n,extra,combined
        }
    }
    if v.courier_stock {v.coin_gap=max(0,v.payout-v.space)}
    return
}

Delivery_Change :: struct {npc_loss,joint_loss:int,courier_loss:bool}
delivery_change :: proc(before,after:^Game)->(change:Delivery_Change) {
    a,b:=delivery_cofit(before),delivery_cofit(after)
    change.npc_loss=max(0,a.npc_ready-b.npc_ready)
    change.courier_loss=a.courier.status==.Ready && b.courier.status!=.Ready
    if a.courier.status==.Ready && b.courier.status==.Ready {
        change.joint_loss=max(0,a.npc_with_courier-b.npc_with_courier)
    }
    return
}

delivery_cofit_copy :: proc(v:Delivery_Cofit,vi:bool)->(stock,pouch:string) {
    if !v.courier_stock || v.npc_stock==0 {return}
    if v.bag_gap>0 {
        stock=fmt.tprintf("Giao cả hai: thiếu %d %s trong túi.",v.bag_gap,chest_vi_item(v.courier.item)) if vi else
            fmt.tprintf("Courier + due NPC: %d more %s needed in bag.",v.bag_gap,item_name(v.courier.item))
    } else {
        stock=fmt.tprintf("Túi đủ hàng cho đơn chợ và %d đơn NPC đến hạn.",v.npc_stock) if vi else
            fmt.tprintf("Bag fits Courier + %d due NPC %s.",v.npc_stock,"order" if v.npc_stock==1 else "orders")
    }
    if vi {
        end:=fmt.tprintf("chừa thêm %d",v.coin_gap) if v.coin_gap>0 else "đủ chỗ"
        pouch=fmt.tprintf("Thưởng gộp %d xu | túi còn chỗ %d | %s.",v.payout,v.space,end)
    } else {
        end:=fmt.tprintf("free %dc more",v.coin_gap) if v.coin_gap>0 else "fits pouch"
        pouch=fmt.tprintf("Combined payout %dc | space %dc | %s.",v.payout,v.space,end)
    }
    return
}

delivery_change_copy :: proc(v:Delivery_Change,vi:bool)->string {
    line:=""
    if v.npc_loss>0 {
        line=fmt.tprintf("Đơn NPC sẵn sàng: bớt %d",v.npc_loss) if vi else fmt.tprintf("Ready NPC orders: %d fewer",v.npc_loss)
    }
    if v.courier_loss {
        sep:=" | " if len(line)>0 else ""
        line=fmt.tprintf("%s%sĐơn chợ không còn sẵn sàng",line,sep) if vi else
            fmt.tprintf("%s%sCourier no longer ready",line,sep)
    }
    if v.joint_loss>0 {
        sep:=" | " if len(line)>0 else ""
        line=fmt.tprintf("%s%sGiao cùng đơn chợ: bớt %d đơn NPC",line,sep,v.joint_loss) if vi else
            fmt.tprintf("%s%sWith Courier: %d fewer NPC orders",line,sep,v.joint_loss)
    }
    return line
}

Disposition_Preview :: struct {
    receipt:Trade_Receipt,
    delivery:Delivery_Change,
    coin_room:int,
    used:[Item]int,
}

trade_disposition_preview :: proc(g:^Game,row:Trade_Row)->(p:Disposition_Preview) {
    if g==nil || (g.panel!=.Market && g.panel!=.Processor && g.panel!=.Tools) {return}
    next:=g^
    p.receipt=trade_activate_receipt(&next,row)
    if p.receipt.kind==.None {return}
    p.coin_room=TRADE_COIN_LIMIT-next.coins
    for i in Item {p.used[i]=max(0,g.inv[i]-next.inv[i])}
    p.delivery=delivery_change(g,&next)
    return
}

disposition_items_copy :: proc(used:[Item]int,vi:bool)->string {
    line:=""
    for item in Item {
        if used[item]<=0 {continue}
        label:=chest_vi_item(item) if vi else string(item_name(item))
        line=fmt.tprintf("%s%s%d %s",line," + " if len(line)>0 else "",used[item],label)
    }
    return line
}

trade_disposition_copy :: proc(p:Disposition_Preview,vi:bool)->string {
    if p.receipt.kind==.None {return ""}
    warning:=delivery_change_copy(p.delivery,vi)
    if warning=="" {return ""} // Do not replace regular trade/range hints on safe rows.
    if p.receipt.kind==.Sell {
        return fmt.tprintf("Nếu bán %d (+%d xu): %s.",p.receipt.count,p.receipt.total,warning) if vi else
            fmt.tprintf("If sold (%d for %dc): %s.",p.receipt.count,p.receipt.total,warning)
    }
    if p.receipt.kind==.Craft {
        return fmt.tprintf("Nếu làm %d: %s.",p.receipt.count,warning) if vi else
            fmt.tprintf("If crafted (%d): %s.",p.receipt.count,warning)
    }
    return fmt.tprintf("Nếu mua đất: %s.",warning) if vi else fmt.tprintf("If deed bought: %s.",warning)
}
