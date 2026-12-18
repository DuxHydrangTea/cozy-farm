package cozy_farm_runtime

// Keep all values numeric. The caller decides how to display unavailable sources
// and a valid last-order day of zero. Bag units do not include chest storage.
save_review_stock_rows :: proc(current,primary,backup:Save_Review_Detail) -> [3]Save_Review_Row {
    return {
        {label="Coins", session=current.coins, primary=primary.coins, backup=backup.coins},
        {label="Bag item units", session=current.bag_total, primary=primary.bag_total, backup=backup.bag_total},
        {label="Last order day", session=current.claim_day, primary=primary.claim_day, backup=backup.claim_day},
    }
}

test_save_review_stock_rows :: proc() {
    current:=Save_Review_Detail{valid=true,coins=79,bag_total=14,chest_total=31,day=12,claim_day=9}
    primary:=Save_Review_Detail{valid=true,coins=53,bag_total=7,chest_total=40,day=8,claim_day=6}
    backup:=Save_Review_Detail{valid=true,coins=24,bag_total=6,chest_total=50,day=3,claim_day=0}
    rows:=save_review_stock_rows(current,primary,backup)
    test_require(string(rows[0].label)=="Coins" && rows[0].session==79 && rows[0].primary==53 &&
        rows[0].backup==24,"save review projects actual coins in session, primary and backup order")
    test_require(string(rows[1].label)=="Bag item units" && rows[1].session==14 && rows[1].primary==7 &&
        rows[1].backup==6,"save review bag units exclude separate chest totals")
    test_require(string(rows[2].label)=="Last order day" && rows[2].session==9 && rows[2].primary==6 &&
        rows[2].backup==0,"save review keeps last delivery day separate from season/day and preserves never-claimed zero")
    absent:=save_review_stock_rows(current,{},backup)
    test_require(absent[0].primary==0 && absent[1].primary==0 && absent[2].primary==0 &&
        absent[0].session==79 && absent[1].backup==6,"an unavailable save does not borrow values from another review column")
}

