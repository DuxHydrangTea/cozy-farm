package cozy_farm_runtime

Journal_Day_Items :: struct {
    units_in, units_out, top_delta: int,
    top: Item,
}

// This is retained bag activity, not a reconstructed inventory. Scroll/tab
// settings belong to the presentation and do not constrain a day's totals.
journal_day_items :: proc(log:^Journey_Log, day:int) -> Journal_Day_Items {
    out:Journal_Day_Items
    if log==nil || day<1 {return out}

    capacity:=len(log.rows)
    if log.head<0 || log.head>=capacity || log.count<0 || log.count>capacity {
        return out
    }

    delta_by_item:[Item]int
    cursor:=(log.head+capacity-log.count)%capacity
    for _ in 0..<log.count {
        e:=log.rows[cursor]
        cursor=(cursor+1)%capacity
        if e.day!=day || e.kind!=.Item {continue}

        item_index:=int(e.item)
        // Runtime bag deltas cannot exceed one stack. This also excludes a
        // malformed minimum-int before subtraction and bounds the day sum.
        if item_index<=int(Item.None) || item_index>=len(delta_by_item) ||
           e.delta==0 || e.delta < -INV_LIMIT || e.delta>INV_LIMIT {continue}
        delta_by_item[e.item]+=e.delta
        if e.delta>0 {
            out.units_in+=e.delta
        } else {
            out.units_out-=e.delta
        }
    }

    best_magnitude:=0
    for i in 1..<len(delta_by_item) {
        item:=Item(i)
        delta:=delta_by_item[item]
        magnitude:=abs(delta)
        if magnitude>best_magnitude {
            out.top=item
            out.top_delta=delta
            best_magnitude=magnitude
        }
    }
    return out
}

test_journal_day_items :: proc() {
    log:Journey_Log
    log_entry(&log,{kind=.Item,source=.Farm,item=.Wheat,delta=7,day=2})
    log_entry(&log,{kind=.Item,source=.Trade,item=.Wheat,delta=-2,day=2})
    log_entry(&log,{kind=.Item,source=.Quest,item=.Berry,delta=-5,day=2})
    log_entry(&log,{kind=.Item,source=.Farm,item=.Egg,delta=10,day=3})
    log_entry(&log,{kind=.Coins,source=.Trade,item=.Wheat,delta=60,day=2})
    log.filter=.Quest
    log.offset=12
    stats:=journal_day_items(&log,2)
    test_require(stats.units_in==7 && stats.units_out==7 &&
        stats.top==.Wheat && stats.top_delta==5 && log.filter==.Quest && log.offset==12,
        "daybook/day totals ignore other days/kinds/tab and tie by item order")

    log_entry(&log,{kind=.Item,source=.Trade,item=.Berry,delta=-1,day=2})
    stats=journal_day_items(&log,2)
    test_require(stats.units_out==8 && stats.top==.Berry && stats.top_delta == -6,
        "daybook/day most changed item uses absolute net and retains sign")

    cancelled:Journey_Log
    log_entry(&cancelled,{kind=.Item,item=.Egg,delta=3,day=1})
    log_entry(&cancelled,{kind=.Item,item=.Egg,delta=-3,day=1})
    stats=journal_day_items(&cancelled,1)
    test_require(stats.units_in==3 && stats.units_out==3 && stats.top==.None && stats.top_delta==0,
        "daybook/day fully offset items still count in and out but have no lead")

    ring:Journey_Log
    log_entry(&ring,{kind=.Item,item=.Wheat,delta=99,day=1})
    for _ in 0..<(len(ring.rows)-1) {
        log_entry(&ring,{kind=.Item,item=.Egg,delta=1,day=2})
    }
    log_entry(&ring,{kind=.Item,item=.Melon,delta=3,day=1})
    stats=journal_day_items(&ring,1)
    test_require(ring.count==len(ring.rows) && ring.head==1 &&
        stats.units_in==3 && stats.units_out==0 && stats.top==.Melon && stats.top_delta==3,
        "daybook/day ignores overwritten rows and retains the newest wrapped row")

    bad:Journey_Log
    sample:[Item]int
    indices:=[2]int{-1,len(sample)}
    for i in indices {
        log_entry(&bad,{kind=.Item,item=Item(i),delta=1,day=1})
    }
    log_entry(&bad,{kind=.Item,item=.None,delta=70,day=1})
    log_entry(&bad,{kind=.Item,item=.Berry,delta=INV_LIMIT+1,day=1})
    log_entry(&bad,{kind=.Item,item=.Berry,delta=-(INV_LIMIT+1),day=1})
    log_entry(&bad,{kind=.Item,item=.Berry,delta=0,day=1})
    log_entry(&bad,{kind=.Item,item=.Wheat,delta=INV_LIMIT,day=1})
    stats=journal_day_items(&bad,1)
    test_require(stats.units_in==INV_LIMIT && stats.units_out==0 &&
        stats.top==.Wheat && stats.top_delta==INV_LIMIT,
        "daybook/day skips invalid item/index/delta but accepts a full-stack delta")

    bad.head=-1
    bad_head:=journal_day_items(&bad,1)
    bad.head=0
    bad.count=len(bad.rows)+1
    bad_count:=journal_day_items(&bad,1)
    invalid_day:=journal_day_items(&ring,0)
    empty:=journal_day_items(nil,1)
    test_require(bad_head.top==.None && bad_head.units_in==0 &&
        bad_count.units_out==0 && bad_count.top==.None &&
        invalid_day.top==.None && empty.top==.None,
        "daybook/day rejects invalid ring header, day or missing log")
}

