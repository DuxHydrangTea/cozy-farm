package cozy_farm_runtime

import "core:fmt"
import "core:math"

Farm_Work_ETA :: struct {seconds:int, after_dawn:bool}

farm_work_eta :: proc(g:^Game,work:f32)->Farm_Work_ETA {
    n,dawn:=grow_forecast(g,work)
    return {int(n),dawn}
}

farm_work_eta_copy :: proc(eta:Farm_Work_ETA,vi:bool)->string {
    if eta.seconds<0 {return "Không kịp trước tối" if vi else "not enough daylight"}
    if vi {
        return fmt.tprintf("sau bình minh %d giây",eta.seconds) if eta.after_dawn else
            fmt.tprintf("còn %d giây",eta.seconds)
    }
    return fmt.tprintf("%ds after dawn",eta.seconds) if eta.after_dawn else fmt.tprintf("in %ds",eta.seconds)
}

Farm_Plot_Prompt_Kind :: enum {
    Locked, Equip_Seed, Equip_Recovery, Find_Chest_Seed, Seed_Locked, Seed_Season, Seed_Missing,
    Plant, Recover, Ripe, Ripe_Full, Fertilize, Fertilizer_Missing, Already_Fertilized, Growing,
}
Farm_Plot_Prompt :: struct {
    kind:Farm_Plot_Prompt_Kind,
    crop:Crop,
    item:Item,
    eta:Farm_Work_ETA,
    fertilizer_saved:int,
    regrows,save_seed,companion:bool,
}

farm_plot_fertilizer :: proc(g:^Game,p:Plot)->(eta:Farm_Work_ETA,saved:int) {
    plain:=crop_work_left(g,p)
    faster:=p
    faster.fertilized=true
    fertilized:=crop_work_left(g,faster)
    return farm_work_eta(g,fertilized),max(0,int(math.ceil(plain))-int(math.ceil(fertilized)))
}

// No interaction, batch, or stock reservation. Read the same precedence as E.
farm_plot_prompt :: proc(g:^Game,index:int,item:Item)->(v:Farm_Plot_Prompt) {
    v.eta.seconds=-1
    if g==nil || index<0 || index>=plot_capacity(g.level) {return}
    p:=g.plots[index]
    if p.crop==.None {
        v.crop=seed_crop(item)
        v.item=item
        if v.crop==.None {
            v.kind=.Equip_Seed
            if stored:=farm_chest_plantable_seed(g); stored!=.None {
                v.kind=.Find_Chest_Seed;v.item=stored
            } else if emergency_seed_available(g) {
                v.kind=.Equip_Recovery;v.item=.Wheat_Seed
            }
        } else if g.level<crop_unlock(v.crop) {
            v.kind=.Seed_Locked
        } else if !can_plant_crop(v.crop,g.day,g.level) {
            v.kind=.Seed_Season
        } else if has(g,item,1) {
            v.kind=.Plant
            new_plot:=farm_companion_plant(g,index,v.crop)
            v.companion=new_plot.growth>0
            v.eta=farm_work_eta(g,crop_work_left(g,new_plot))
        } else if item==.Wheat_Seed && emergency_seed_available(g) {
            v.kind=.Recover
        } else {
            v.kind=.Seed_Missing
            if g.stash[item]>0 {v.kind=.Find_Chest_Seed}
        }
        return
    }
    v.crop=p.crop
    v.item=crop_produce(p.crop)
    if p.growth>=1 {
        v.kind=.Ripe if g.inv[v.item]<INV_LIMIT else .Ripe_Full
        v.regrows=farm_berry_regrows(g,p)
        v.save_seed=farm_wheat_seed_bonus(g,p) && g.inv[.Wheat_Seed]<INV_LIMIT
        return
    }
    if item==.Fertilizer {
        if p.fertilized {v.kind=.Already_Fertilized}
        else if !has(g,.Fertilizer,1) {v.kind=.Fertilizer_Missing}
        else {
            v.kind=.Fertilize
            v.eta,v.fertilizer_saved=farm_plot_fertilizer(g,p)
            return
        }
    } else {v.kind=.Growing}
    v.eta=farm_work_eta(g,crop_work_left(g,p))
    return
}

farm_plot_hud_prompt :: proc(g:^Game,v:Farm_Plot_Prompt,pad_hint:bool)->cstring {
    switch v.kind {
    case .Locked: return "Locked plot"
    case .Equip_Seed: return hud_seed_selection_hint(g,false,pad_hint)
    case .Equip_Recovery: return hud_seed_selection_hint(g,true,pad_hint)
    case .Find_Chest_Seed: return "Plantable seeds are in the farmhouse chest."
    case .Seed_Locked,.Seed_Season: return crop_season_hint(v.crop,g.day,g.level)
    case .Seed_Missing: return "Out of selected seed"
    case .Plant: return "E Plant | companion starts at 10%" if v.companion else "E  Plant seed"
    case .Recover: return "E  Plant a free wheat seed"
    case .Ripe:
        if v.save_seed {return "E Harvest wheat | +1 seed"}
        return "E  Pick berry | bush regrows" if v.regrows else "E  Harvest"
    case .Ripe_Full: return "Bag full. Harvest will wait."
    case .Fertilize:
        if v.eta.seconds<0 {return "Not enough daylight, even with fertilizer"}
        return fmt.ctprintf("E Fertilize | ready %s",farm_work_eta_copy(v.eta,false))
    case .Fertilizer_Missing:
        if v.eta.seconds<0 {return "No fertilizer in bag | final day"}
        return fmt.ctprintf("No fertilizer | ready %s",farm_work_eta_copy(v.eta,false))
    case .Already_Fertilized:
        if v.eta.seconds<0 {return "Already fertilized | final day"}
        return fmt.ctprintf("Already fertilized | ready %s",farm_work_eta_copy(v.eta,false))
    case .Growing:
        if v.eta.seconds<0 {return "Not enough daylight left to ripen"}
        return fmt.ctprintf("Crop ready %s",farm_work_eta_copy(v.eta,false))
    }
    return nil
}

farm_plot_focus_prompt :: proc(g:^Game,v:Farm_Plot_Prompt)->cstring {
    switch v.kind {
    case .Locked: return "Plot locked or unavailable"
    case .Equip_Seed: return "Equip a seed to plant here"
    case .Equip_Recovery: return "Equip wheat seed for starter recovery"
    case .Find_Chest_Seed: return "Plantable seeds are in the chest"
    case .Seed_Locked: return fmt.ctprintf("Seed requires farm level %d",crop_unlock(v.crop))
    case .Seed_Season: return "Selected seed is out of season"
    case .Seed_Missing: return "No selected seed in bag"
    case .Plant:
        if farm_last_sow_today(g,v.crop) {
            return "Last sowing day | Companion +10%" if v.companion else "Plant | Last sowing day"
        }
        if v.companion {return fmt.ctprintf("Companion +10%% | ready %s",farm_work_eta_copy(v.eta,false))}
        return fmt.ctprintf("Plant %s",item_name(crop_produce(v.crop)))
    case .Recover: return "Plant one free starter wheat seed"
    case .Ripe:
        if v.save_seed {return "Harvest wheat and keep a seed"}
        return "Pick berry; bush regrows" if v.regrows else fmt.ctprintf("Harvest %s",item_name(v.item))
    case .Ripe_Full: return "Bag full for this harvest"
    case .Fertilize: return farm_plot_focus_fertilizer(v.eta,v.fertilizer_saved)
    case .Fertilizer_Missing: return "No fertilizer in bag"
    case .Already_Fertilized: return "This crop is already fertilized"
    case .Growing:
        if v.eta.seconds<0 {return "Not enough daylight left to ripen"}
        if night(g.clock) {return "Crop growth resumes at dawn"}
        return "Crop is not ready to harvest"
    }
    return nil
}

farm_plot_focus_fertilizer :: proc(eta:Farm_Work_ETA,saved:int)->cstring {
    if eta.seconds<0 {return "Not enough daylight, even with fertilizer"}
    return fmt.ctprintf("Fertilize: -%ds | ready dawn+%ds",saved,eta.seconds) if eta.after_dawn else
        fmt.ctprintf("Fertilize: -%ds | ready in %ds",saved,eta.seconds)
}

farm_plot_focus_vi :: proc(g:^Game,v:Farm_Plot_Prompt)->string {
    switch v.kind {
    case .Locked: return "Ô đất chưa mở"
    case .Equip_Seed: return "Chọn hạt giống để gieo"
    case .Equip_Recovery: return "Chọn hạt lúa mì để gieo hạt cứu trợ"
    case .Find_Chest_Seed: return fmt.tprintf("Lấy %s trong rương",chest_vi_item(v.item))
    case .Seed_Locked: return fmt.tprintf("Hạt giống cần cấp nông trại %d",crop_unlock(v.crop))
    case .Seed_Season: return fmt.tprintf("%s đang trái vụ",chest_vi_item(v.item))
    case .Seed_Missing: return fmt.tprintf("Túi không có %s",chest_vi_item(v.item))
    case .Plant:
        if farm_last_sow_today(g,v.crop) {
            return "Ngày gieo cuối | Xen canh +10%" if v.companion else "Gieo | Ngày gieo cuối"
        }
        if v.companion {return fmt.tprintf("Xen canh +10%% | %s",farm_work_eta_copy(v.eta,true))}
        return fmt.tprintf("Gieo %s",chest_vi_item(v.item))
    case .Recover: return "Gieo một hạt lúa mì cứu trợ"
    case .Ripe:
        if v.save_seed {return "Thu lúa và giữ một hạt giống"}
        return "Hái dâu; bụi dâu sẽ mọc lại" if v.regrows else fmt.tprintf("Thu hoạch %s",chest_vi_item(v.item))
    case .Ripe_Full: return fmt.tprintf("Túi đầy: %s vẫn đợi thu",chest_vi_item(v.item))
    case .Fertilize:
        if v.eta.seconds<0 {return "Bón phân cũng không kịp thu hôm nay"}
        return fmt.tprintf("Bón phân: bớt %d giây | %s",v.fertilizer_saved,farm_work_eta_copy(v.eta,true))
    case .Fertilizer_Missing: return "Túi không có phân bón"
    case .Already_Fertilized: return "Ô này đã bón phân"
    case .Growing:
        if v.eta.seconds<0 {return "Không còn đủ nắng để thu hoạch"}
        if night(g.clock) {return "Cây lớn tiếp vào bình minh"}
        return "Cây chưa chín"
    }
    return ""
}
