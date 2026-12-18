package cozy_farm_runtime

Journal_Day_Summary :: struct {
    day,events,coin_in,coin_out,gates,rests,levels,seasons:int,
    accepted,delivered,expired,courier,animals_arrived,animals_rehomed:int,
    sources:[Journal_Source]int,
    items:Journal_Day_Items,
    limited:bool,
}

// This is a rollup of the retained event rows, not a balance or full account
// history. Any ring overwrite makes the completeness warning conservative.
journal_day_summary :: proc(log:^Journey_Log,day:int)->Journal_Day_Summary {
    result:=Journal_Day_Summary{day=day}
    if log==nil {return result}
    result.limited=log.truncated
    capacity:=len(log.rows)
    if day<1 || log.head<0 || log.head>=capacity || log.count<0 || log.count>capacity {return result}

    for i in 0..<log.count {
        row:=log.rows[(log.head+capacity-1-i)%capacity]
        if row.day!=day || int(row.kind)<int(Journal_Kind.Item) ||
            int(row.kind)>int(Journal_Kind.Animal_Rehomed) {continue}
        result.events+=1
        if int(row.source)>=0 && int(row.source)<len(result.sources) {
            result.sources[row.source]+=1
        }
        #partial switch row.kind {
        case .Coins:
            // Actual coin deltas are wallet-bounded; all retained rows fit int.
            if row.delta>0 {result.coin_in+=row.delta}
            else if row.delta<0 {result.coin_out-=row.delta}
        case .Gate: result.gates+=1
        case .Sleep: result.rests+=1
        case .Level: result.levels+=1
        case .Season: result.seasons+=1
        case .Quest_Accepted: result.accepted+=1
        case .Quest_Delivered: result.delivered+=1
        case .Quest_Expired: result.expired+=1
        case .Courier_Delivered: result.courier+=1
        case .Animal_Arrived: result.animals_arrived+=1
        case .Animal_Rehomed: result.animals_rehomed+=1
        }
    }
    result.items=journal_day_items(log,day)
    return result
}

test_journal_day_summary :: proc() {
    log:Journey_Log
    log_entry(&log,{kind=.Item,source=.Farm,item=.Wheat,delta=4,day=3})
    log_entry(&log,{kind=.Coins,source=.Trade,delta=-10,day=3})
    log_entry(&log,{kind=.Coins,source=.Trade,delta=23,day=3})
    log_entry(&log,{kind=.Sleep,source=.Farm,day=3})
    log_entry(&log,{kind=.Gate,source=.Travel,day=3})
    log_entry(&log,{kind=.Season,source=.Farm,day=3})
    log_entry(&log,{kind=.Level,source=.Quest,day=3})
    log_entry(&log,{kind=.Item,source=.Trade,item=.Wheat,delta=-2,day=3})
    log_entry(&log,{kind=.Coins,source=.Quest,delta=99,day=2})
    log.offset=4
    before:=log
    summary:=journal_day_summary(&log,3)
    test_require(summary.day==3 && summary.events==8 && summary.coin_in==23 && summary.coin_out==10 &&
        summary.gates==1 && summary.rests==1 && summary.levels==1 && summary.seasons==1 &&
        summary.sources[.Farm]==3 && summary.sources[.Trade]==3 && summary.sources[.Travel]==1 &&
        summary.sources[.Quest]==1 && !summary.limited,
        "Daybook summary counts exact-day retained rows, grouped sources and separate coins in and out")
    missing:=journal_day_summary(&log,1)
    test_require(summary.items.units_in==4 && summary.items.units_out==2 && summary.items.top==.Wheat &&
        summary.items.top_delta==2 && missing.day==1 && missing.events==0 && missing.coin_in==0 &&
        missing.items.top==.None && log==before,
        "Daybook combines item flow without touching the journal or borrowing a neighboring day")

    wrapped:Journey_Log
    log_entry(&wrapped,{kind=.Coins,source=.Trade,delta=91,day=1})
    for _ in 0..<len(wrapped.rows) {
        log_entry(&wrapped,{kind=.Coins,source=.Trade,delta=2,day=2})
    }
    lost:=journal_day_summary(&wrapped,1)
    kept:=journal_day_summary(&wrapped,2)
    test_require(lost.limited && lost.events==0 && lost.coin_in==0 && kept.limited &&
        kept.events==len(wrapped.rows) && kept.coin_in==2*len(wrapped.rows) &&
        kept.sources[.Trade]==len(wrapped.rows),
        "Daybook reports only retained rows and flags potentially incomplete history after overwrite")

    malformed:=Journey_Log{head=len(log.rows),count=1,truncated=true}
    unreadable:=journal_day_summary(&malformed,3)
    malformed.head=1
    malformed.rows[0]={kind=Journal_Kind(-1),source=Journal_Source(-1),day=3,delta=31}
    invalid_row:=journal_day_summary(&malformed,3)
    test_require(unreadable.events==0 && unreadable.limited && invalid_row.events==0 &&
        invalid_row.coin_in==0 && journal_day_summary(nil,3).day==3,
        "Daybook summary handles out-of-bounds ring and unknown event kinds without fabricating rows")
}
