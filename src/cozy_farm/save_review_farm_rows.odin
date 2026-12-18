package cozy_farm_runtime

save_review_farm_rows :: proc(current, primary, backup: Save_Review_Detail) -> [3]Save_Review_Row {
    // Column availability belongs to the caller; invalid views are rendered as dashes there.
    return {
        {"Planted plots",current.planted,primary.planted,backup.planted},
        {"Animals housed",current.animals,primary.animals,backup.animals},
        {"Chest units",current.chest_total,primary.chest_total,backup.chest_total},
    }
}

test_save_review_farm_rows :: proc() {
    current := Save_Review_Detail{valid=true,day=13,planted=8,animals=2,bag_total=43,chest_total=17}
    primary := Save_Review_Detail{valid=true,day=12,planted=6,animals=3,bag_total=51,chest_total=21}
    backup := Save_Review_Detail{valid=true,day=10,planted=5,animals=1,bag_total=85,chest_total=35}
    rows := save_review_farm_rows(current,primary,backup)
    test_require(string(rows[0].label)=="Planted plots" && rows[0].session==8 &&
        rows[0].primary==6 && rows[0].backup==5,
        "save review farm rows keep actual planted counts in the right columns")
    test_require(string(rows[1].label)=="Animals housed" && rows[1].session==2 &&
        rows[1].primary==3 && rows[1].backup==1,
        "save review farm rows keep housed animals separate from plant counts")
    test_require(string(rows[2].label)=="Chest units" && rows[2].session==17 &&
        rows[2].primary==21 && rows[2].backup==35,
        "save review farm rows compare chest quantities without using bag totals")
    missing := save_review_farm_rows(current,{},backup)
    test_require(missing[0].session==8 && missing[0].primary==0 && missing[0].backup==5 &&
        missing[2].primary==0 && missing[2].backup==35,
        "save review farm rows do not shift valid columns when primary is unavailable")
}

