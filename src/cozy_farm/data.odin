package cozy_farm_runtime

Item :: enum {None,Wheat_Seed,Berry_Seed,Melon_Seed,Pumpkin_Seed,Wheat,Berry,Melon,Pumpkin,Egg,Milk,Wool,Duck_Egg,Honey,Fertilizer,Bread,Cheese,Wool_Cake,Snow_Turnip_Seed,Sunflower_Seed,Moon_Plum_Seed,Snow_Turnip,Sunflower,Moon_Plum,Berry_Tart,Sunflower_Crunch,Moon_Preserve}
Area :: enum {Farm,Town}
Panel :: enum {None,Seeds,Animals,Tools,Market,Recipes,Processor,Inventory,Map,NPC,Ledger,Sleep_Check,Pause,Calendar,Save_Health,Options,Compost,Pantry,Farm_Profile,Guide_VI,Festival,Orders,Chest,Animal_Care,Practice,Controls,Market_Outlook,Bag_Search,Ledger_Summary,Land_Plan,Field_Draft,Town_Errand,Field_Prep,Farm_Chores,Town_Bench,Town_Corners}
@(rodata) ITEM_NAMES := [Item]cstring {
    .None="Hands", .Wheat_Seed="Wheat seed", .Berry_Seed="Berry seed", .Melon_Seed="Melon seed", .Pumpkin_Seed="Pumpkin seed",
    .Wheat="Wheat", .Berry="Berry", .Melon="Melon", .Pumpkin="Pumpkin", .Egg="Egg", .Milk="Milk", .Wool="Wool",
    .Duck_Egg="Duck egg", .Honey="Honey", .Fertilizer="Fertilizer", .Bread="Bread", .Cheese="Cheese", .Wool_Cake="Wool cake",
    .Snow_Turnip_Seed="Snow turnip seed", .Sunflower_Seed="Sunflower seed", .Moon_Plum_Seed="Moon plum seed",
    .Snow_Turnip="Snow turnip", .Sunflower="Sunflower", .Moon_Plum="Moon plum",
    .Berry_Tart="Berry tart", .Sunflower_Crunch="Sunflower crunch", .Moon_Preserve="Moon preserve",
}
@(rodata) TOOL_ITEMS := [9]Item{.None,.Wheat_Seed,.Berry_Seed,.Melon_Seed,.Pumpkin_Seed,.Fertilizer,.Wheat,.Berry,.Melon}
@(rodata) STALL_PANELS := [5]Panel{.Seeds,.Animals,.Tools,.Market,.Recipes}

item_name :: proc(item: Item) -> cstring {
    if int(item)<0 || int(item)>=len(ITEM_NAMES) { return "Unknown" }
    return ITEM_NAMES[item]
}


Avatar_Dir :: enum {South,North,West,East}










