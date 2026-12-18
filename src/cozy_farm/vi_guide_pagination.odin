package cozy_farm_runtime

VI_GUIDE_FLAT_LIMIT :: 48
VI_GUIDE_CHUNK_ROWS :: 6

Vi_Guide_Rows :: struct {
    lines:[VI_GUIDE_FLAT_LIMIT]string,
    count:int,
    truncated:bool,
}

// Return slices of the original Vietnamese content; retain explicit wrapped
// blank rows but do not pad empty topic slots into physical pages.
vi_guide_flatten :: proc(content:[6]string,width,size:i32)->Vi_Guide_Rows {
    flat:Vi_Guide_Rows
    for source in content {
        wrapped:=vi_wrap(source,width,size)
        flat.truncated=flat.truncated || wrapped.truncated
        for i in 0..<wrapped.count {
            if flat.count>=len(flat.lines) {flat.truncated=true;return flat}
            flat.lines[flat.count]=wrapped.lines[i]
            flat.count+=1
        }
    }
    return flat
}

// Half-open physical range. Clamp stale page state and guard the fixed array
// without depending on count/index arithmetic outside the model's bounds.
vi_guide_chunk_span :: proc(count,index:int)->(start,end,pages:int) {
    rows:=clamp(count,0,VI_GUIDE_FLAT_LIMIT)
    pages=max(1,(rows+VI_GUIDE_CHUNK_ROWS-1)/VI_GUIDE_CHUNK_ROWS)
    at:=clamp(index,0,pages-1)
    start=at*VI_GUIDE_CHUNK_ROWS
    end=min(start+VI_GUIDE_CHUNK_ROWS,rows)
    return
}

test_vi_guide_pagination :: proc() {
    content:=[6]string{"Lúa mì\n\nTúi","", "Giữ","","",""}
    width:=max(vi_width("Lúa",16),max(vi_width("Túi",16),vi_width("Giữ",16)))
    split:=vi_guide_flatten(content,width,16)
    test_require(split.count==5 && split.lines[0]=="Lúa" && split.lines[1]=="mì" &&
        split.lines[2]=="" && split.lines[3]=="Túi" && split.lines[4]=="Giữ" && !split.truncated,
        "Vietnamese guide preserves wrapped words, explicit blank rows and topic order without padding")

    narrow:=[6]string{"a a a a a a a a a a","b","","","",""}
    clipped:=vi_guide_flatten(narrow,vi_width("a",16),16)
    impossible:=vi_guide_flatten([6]string{"W","","","","",""},1,16)
    test_require(clipped.truncated && clipped.count==9 && clipped.lines[8]=="b" &&
        impossible.truncated && impossible.count==0,
        "Vietnamese guide propagates bounded wrapping or an impossible width without losing later topic rows")

    contiguous:=true
    for count in 0..<(VI_GUIDE_FLAT_LIMIT+1) {
        _,_,pages:=vi_guide_chunk_span(count,0)
        cursor:=0
        for page in 0..<pages {
            start,end,page_total:=vi_guide_chunk_span(count,page)
            if start!=cursor || end-start>VI_GUIDE_CHUNK_ROWS || end<start || page_total!=pages ||
                (count>0 && end==start) {contiguous=false}
            cursor=end
        }
        if cursor!=count {contiguous=false}
    }
    test_require(contiguous,"Vietnamese guide chunks cover all physical rows once with no overlaps or gaps")

    zero_from,zero_to,zero_pages:=vi_guide_chunk_span(-1_000_000_000,1_000_000_000)
    first_from,first_to,first_pages:=vi_guide_chunk_span(7,-1_000_000_000)
    last_from,last_to,last_pages:=vi_guide_chunk_span(7,1_000_000_000)
    safe_from,safe_to,safe_pages:=vi_guide_chunk_span(1_000_000_000,1_000_000_000)
    test_require(zero_from==0 && zero_to==0 && zero_pages==1 &&
        first_from==0 && first_to==6 && first_pages==2 && last_from==6 && last_to==7 && last_pages==2 &&
        safe_from==42 && safe_to==48 && safe_pages==8,
        "Vietnamese guide pagination clamps stale and extreme indexes and keeps an empty topic on page one")
}
