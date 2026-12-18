
package cozy_farm_runtime

import "core:fmt"
import "core:strings"

care_location_line :: proc(beast: Beast) -> cstring {
    name := focus_pen_label(int(beast))
    if name==nil do return nil
    location: cstring
    switch beast {
    case .Chicken: location="west end of the north pens"
    case .Duck: location="second from the west in the north pens"
    case .Cow: location="third from the west in the north pens"
    case .Sheep: location="east end of the north pens"
    case .Bee: location="just east of the Workshop"
    case .None: return nil
    }
    return fmt.ctprintf("%s: %s.",name,location)
}

care_beast_vi :: proc(beast:Beast)->string {
    switch beast {
    case .Chicken: return "Gà"
    case .Duck: return "Vịt"
    case .Cow: return "Bò"
    case .Sheep: return "Cừu"
    case .Bee: return "Ong"
    case .None: return ""
    }
    return ""
}

care_location_line_vi :: proc(beast:Beast)->string {
    switch beast {
    case .Chicken: return "Chuồng gà: đầu phía tây của dãy chuồng phía bắc."
    case .Duck: return "Ao vịt: thứ hai từ phía tây của dãy chuồng phía bắc."
    case .Cow: return "Chuồng bò: thứ ba từ phía tây của dãy chuồng phía bắc."
    case .Sheep: return "Chuồng cừu: đầu phía đông của dãy chuồng phía bắc."
    case .Bee: return "Trại ong: ngay phía đông xưởng."
    case .None: return ""
    }
    return ""
}

care_guide_footer :: proc() -> cstring {
    return "Read-only. At the pen or apiary, press E to feed or collect."
}

test_care_guide :: proc() {
    hens,ducks,cows,sheep := pen_pos(.Chicken),pen_pos(.Duck),pen_pos(.Cow),pen_pos(.Sheep)
    test_require(hens.x<ducks.x && ducks.x<cows.x && cows.x<sheep.x &&
        hens.y==ducks.y && ducks.y==cows.y && cows.y==sheep.y && hens.y<BED_POS.y,
        "care directions match the real north row and west-to-east pen order")
    hive:=pen_pos(.Bee)
    test_require(hive==APIARY_POS && hive.x>PROCESS_POS.x && hive.y==PROCESS_POS.y,
        "care directions place the Apiary east of the Workshop")

    lines:=[5]string{
        "Henhouse: west end of the north pens.",
        "Duck Pond: second from the west in the north pens.",
        "Dairy Barn: third from the west in the north pens.",
        "Sheep Fold: east end of the north pens.",
        "Apiary: just east of the Workshop.",
    }
    for label,i in lines {
        test_require(string(care_location_line(Beast(i+1)))==label && len(label)<=56,
            "care directions use the familiar signs and a single short line")
    }
    test_require(care_location_line(.None)==nil && care_location_line(Beast(99))==nil,
        "care directions reject missing or unknown species")
    footer:=string(care_guide_footer())
    test_require(strings.contains(footer,"Read-only") && strings.contains(footer,"press E to feed or collect") &&
        len(footer)<=62,"care footer does not imply feeding or collection from the board")
}

