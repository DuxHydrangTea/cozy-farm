package cozy_farm_runtime

// The picker resolves a name only. The caller still uses the ordinary guarded profile
// loader; a metadata listing is not proof that a save payload is readable or valid.
profile_pick :: proc(c:^Profile_Catalog,row:int,typed:string,use_typed:bool) -> (string,bool) {
    if (use_typed && typed=="main") || (!use_typed && row==0) { return "main",true }
    if c==nil || (c.status!=.OK && c.status!=.Missing) ||
       c.count<0 || c.count>PROFILE_CATALOG_LIMIT { return "",false }

    if use_typed {
        // Input is already normalized by the field implementation. No blank fallback.
        if !valid_save_profile(typed) { return "",false }
        for i in 0..<c.count {
            name:=profile_catalog_name(c,i)
            if typed==name { return name,true }
        }
        // A bounded catalogue may omit an existing entry. This picks the exact slug
        // without promising it is new or attempting to create anything.
        return typed,true
    }

    if c.status!=.OK || row<1 || row>c.count { return "",false }
    name:=profile_catalog_name(c,row-1)
    if name=="main" || !valid_save_profile(name) { return "",false }
    return name,true
}

test_profile_picker_choice :: proc() {
    c:=Profile_Catalog{status=.OK}
    profile_catalog_insert(&c,"orchard-1")
    profile_catalog_insert(&c,"garden")
    start:=c

    a,a_ok:=profile_pick(&c,0,"",false)
    b,b_ok:=profile_pick(nil,4,"main",true)
    test_require(a_ok && b_ok && a=="main" && b=="main","profile picker maps only the explicit Main row or alias to Main")

    first,first_ok:=profile_pick(&c,1,"ignored",false)
    next,next_ok:=profile_pick(&c,2,"",false)
    listed,listed_ok:=profile_pick(&c,0,"orchard-1",true)
    test_require(first_ok && next_ok && listed_ok && first==profile_catalog_name(&c,0) &&
        next==profile_catalog_name(&c,1) && listed=="orchard-1" && first!=next,
        "profile picker keeps existing selections in catalogue order and honors an exact typed match")

    _,low:=profile_pick(&c,-1,"",false)
    _,high:=profile_pick(&c,c.count+1,"",false)
    _,empty:=profile_pick(&c,0,"",true)
    _,unsafe:=profile_pick(&c,0,"../garden",true)
    _,uppercase:=profile_pick(&c,0,"UPPER",true)
    _,padded:=profile_pick(&c,0," garden",true)
    test_require(!low && !high && !empty && !unsafe && !uppercase && !padded,
        "invalid rows and unsafe or noncanonical input never fall back to Main")

    new_name,new_ok:=profile_pick(&c,0,"new-hollow",true)
    missing:=Profile_Catalog{status=.Missing}
    first_name,first_new:=profile_pick(&missing,0,"first-day",true)
    c.limited=true
    beyond,beyond_ok:=profile_pick(&c,0,"late-listed",true)
    test_require(new_ok && new_name=="new-hollow" && first_new && first_name=="first-day" &&
        beyond_ok && beyond=="late-listed",
        "safe explicit names can be picked from readable, missing or bounded catalogues")

    safe:=true
    rejected:=[3]Save_Status{.Protected,.IO_Error,.Invalid}
    for status in rejected {
        denied:=start
        denied.status=status
        main,main_ok:=profile_pick(&denied,0,"",false)
        typed_main,typed_main_ok:=profile_pick(&denied,7,"main",true)
        _,named_row:=profile_pick(&denied,1,"",false)
        _,named_existing:=profile_pick(&denied,0,"garden",true)
        _,named_new:=profile_pick(&denied,0,"new-hollow",true)
        if !main_ok || !typed_main_ok || main!="main" || typed_main!="main" ||
            named_row || named_existing || named_new { safe=false }
    }
    test_require(safe,"protected and unavailable named catalogues still permit Main but never named selection")
    c.limited=false
    test_require(c==start,"pure profile picker reads but never mutates the catalogue")
}

