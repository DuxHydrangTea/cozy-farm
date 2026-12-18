package cozy_farm_runtime

import "core:fmt"

compost_market_copy :: proc(q:Compost_Quote)->(en,vi:string) {
    if q.fertilizer_out<=0 {return}
    gap:=q.output_market_value-q.input_market_value
    return fmt.tprintf("Market %d to %d (%+d)",q.input_market_value,q.output_market_value,gap),
        fmt.tprintf("Giá chợ %d thành %d (%+d)",q.input_market_value,q.output_market_value,gap)
}
