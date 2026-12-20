package cozy_farm_runtime

import "core:strings"

// Search terms borrow slices of the one 32-byte normalized input field.
// Parse once per list, never once per item. No allocation or saved state.
Bag_Find_Family :: enum {Any, Seeds, Crops, Animal, Crafted, Supplies}
Bag_Find_Query :: struct {
    words: [16]string,
    count: int,
    family: Bag_Find_Family,
    least, most: int,
    valid: bool,
}

bag_find_amount :: proc(word:string)->(value:int,ok:bool) {
    if len(word)==0 {return}
    for c in transmute([]u8)word {
        if c<'0' || c>'9' {return 0,false}
        digit:=int(c-'0')
        if value>(max(int)-digit)/10 {return 0,false}
        value=value*10+digit
    }
    return value,true
}

bag_find_family :: proc(first,second:string)->(family:Bag_Find_Family,used:int) {
    switch first {
    case "seeds": return .Seeds,1
    case "crops","crop": return .Crops,1
    case "animal","animals": return .Animal,1
    case "crafted","craft": return .Crafted,1
    case "supply","supplies": return .Supplies,1
    // "hat" by itself is also part of real localized item names.
    case "hat": if second=="giong" {return .Seeds,2}
    case "nong": if second=="san" {return .Crops,2}
    case "chan": if second=="nuoi" {return .Animal,2}
    case "che": if second=="bien" {return .Crafted,2}
    case "vat": if second=="tu" {return .Supplies,2}
    }
    return .Any,0
}

bag_find_compile :: proc(needle:string)->(q:Bag_Find_Query) {
    q.valid=true
    q.most=max(int)
    terms:[16]string
    n,start:=0,0
    for i in 0..=len(needle) {
        if i<len(needle) && needle[i]!=' ' {continue}
        if i>start {
            if n==len(terms) {q.valid=false;return}
            terms[n]=needle[start:i]; n+=1
        }
        start=i+1
    }
    for i:=0; i<n; {
        first:=terms[i]; second:=""
        if i+1<n {second=terms[i+1]}
        floor:=first=="min" || (first=="it" && second=="nhat")
        ceiling:=first=="max" || (first=="toi" && second=="da")
        if floor || ceiling {
            k:=i+1
            if first=="it" || first=="toi" {k+=1}
            if k>=n {q.valid=false;return}
            value,ok:=bag_find_amount(terms[k])
            if !ok {q.valid=false;return}
            if floor {q.least=max(q.least,value)} else {q.most=min(q.most,value)}
            i=k+1;continue
        }
        family,used:=bag_find_family(first,second)
        if used!=0 {
            if q.family!=.Any && q.family!=family {q.valid=false;return}
            q.family=family; i+=used;continue
        }
        q.words[q.count]=first; q.count+=1; i+=1
    }
    q.valid=q.least<=q.most
    return
}

bag_find_family_matches :: proc(item:Item,wanted:Bag_Find_Family)->bool {
    if item==.None {return false}
    switch wanted {
    case .Any: return true
    case .Seeds: return seed_crop(item)!=.None
    case .Crops: return produce_crop(item)!=.None
    case .Animal:
        for rule in BEAST_RULES {if rule.product==item {return true}}
    case .Crafted:
        for recipe in TRADE_RECIPES {if recipe.output==item {return true}}
    case .Supplies: return item==.Fertilizer
    }
    return false
}

bag_find_exact :: proc(name:string,q:^Bag_Find_Query)->bool {
    start,index:=0,0
    for i in 0..=len(name) {
        if i<len(name) && name[i]!=' ' {continue}
        if index>=q.count || q.words[index]!=name[start:i] {return false}
        index+=1; start=i+1
    }
    return index==q.count
}

// Prefer whole words over starts of words, then substrings. Do not drop
// partial-name search, or require a player to know the same language for every word.
bag_find_word_rank :: proc(name,term:string)->int {
    start,best:=0,4
    for i in 0..=len(name) {
        if i<len(name) && name[i]!=' ' {continue}
        word:=name[start:i]
        if word==term {return 1}
        if strings.has_prefix(word,term) {best=min(best,2)}
        else if strings.contains(word,term) {best=min(best,3)}
        start=i+1
    }
    return best
}

bag_find_rank :: proc(item:Item,q:^Bag_Find_Query)->int {
    if !bag_find_family_matches(item,q.family) {return -1}
    if q.count==0 {return 0}
    english:=bag_search_normalize(string(item_name(item)))
    vietnamese:=bag_search_normalize(chest_vi_item(item))
    en,vi:=bag_search_value(&english),bag_search_value(&vietnamese)
    if bag_find_exact(en,q) || bag_find_exact(vi,q) {return 0}
    rank:=1
    for term in q.words[:q.count] {
        score:=min(bag_find_word_rank(en,term),bag_find_word_rank(vi,term))
        if score==4 {return -1}
        rank=max(rank,score)
    }
    return rank
}
