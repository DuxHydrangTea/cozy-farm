package cozy_farm_runtime

import "core:testing"
import rl "vendor:raylib"

Vi_Shape :: enum {None,Breve,Circumflex,Horn,Stroke,Middle_Dot}
Vi_Tone :: enum {None,Acute,Grave,Hook,Tilde,Dot}
Vi_Glyph :: struct {
    base: u8,
    shape: Vi_Shape,
    tone: Vi_Tone,
    supported: bool,
}

// Precomposed Vietnamese Unicode, represented as ASCII + marks. No font asset
// or texture is loaded. This deliberately does not accept decomposed graphemes.
vi_decode :: proc(r: rune) -> Vi_Glyph {
    if r>=32 && r<=126 {return {u8(r), .None, .None, true}}
    switch r {
    case 0xb7: return {'.', .Middle_Dot, .None, true}
    case 0xc0: return {'A', .None, .Grave, true}
    case 0xc1: return {'A', .None, .Acute, true}
    case 0xc2: return {'A', .Circumflex, .None, true}
    case 0xc3: return {'A', .None, .Tilde, true}
    case 0xc8: return {'E', .None, .Grave, true}
    case 0xc9: return {'E', .None, .Acute, true}
    case 0xca: return {'E', .Circumflex, .None, true}
    case 0xcc: return {'I', .None, .Grave, true}
    case 0xcd: return {'I', .None, .Acute, true}
    case 0xd2: return {'O', .None, .Grave, true}
    case 0xd3: return {'O', .None, .Acute, true}
    case 0xd4: return {'O', .Circumflex, .None, true}
    case 0xd5: return {'O', .None, .Tilde, true}
    case 0xd9: return {'U', .None, .Grave, true}
    case 0xda: return {'U', .None, .Acute, true}
    case 0xdd: return {'Y', .None, .Acute, true}
    case 0xe0: return {'a', .None, .Grave, true}
    case 0xe1: return {'a', .None, .Acute, true}
    case 0xe2: return {'a', .Circumflex, .None, true}
    case 0xe3: return {'a', .None, .Tilde, true}
    case 0xe8: return {'e', .None, .Grave, true}
    case 0xe9: return {'e', .None, .Acute, true}
    case 0xea: return {'e', .Circumflex, .None, true}
    case 0xec: return {'i', .None, .Grave, true}
    case 0xed: return {'i', .None, .Acute, true}
    case 0xf2: return {'o', .None, .Grave, true}
    case 0xf3: return {'o', .None, .Acute, true}
    case 0xf4: return {'o', .Circumflex, .None, true}
    case 0xf5: return {'o', .None, .Tilde, true}
    case 0xf9: return {'u', .None, .Grave, true}
    case 0xfa: return {'u', .None, .Acute, true}
    case 0xfd: return {'y', .None, .Acute, true}
    case 0x102: return {'A', .Breve, .None, true}
    case 0x103: return {'a', .Breve, .None, true}
    case 0x110: return {'D', .Stroke, .None, true}
    case 0x111: return {'d', .Stroke, .None, true}
    case 0x128: return {'I', .None, .Tilde, true}
    case 0x129: return {'i', .None, .Tilde, true}
    case 0x168: return {'U', .None, .Tilde, true}
    case 0x169: return {'u', .None, .Tilde, true}
    case 0x1a0: return {'O', .Horn, .None, true}
    case 0x1a1: return {'o', .Horn, .None, true}
    case 0x1af: return {'U', .Horn, .None, true}
    case 0x1b0: return {'u', .Horn, .None, true}
    case 0x1ea0: return {'A', .None, .Dot, true}
    case 0x1ea1: return {'a', .None, .Dot, true}
    case 0x1ea2: return {'A', .None, .Hook, true}
    case 0x1ea3: return {'a', .None, .Hook, true}
    case 0x1ea4: return {'A', .Circumflex, .Acute, true}
    case 0x1ea5: return {'a', .Circumflex, .Acute, true}
    case 0x1ea6: return {'A', .Circumflex, .Grave, true}
    case 0x1ea7: return {'a', .Circumflex, .Grave, true}
    case 0x1ea8: return {'A', .Circumflex, .Hook, true}
    case 0x1ea9: return {'a', .Circumflex, .Hook, true}
    case 0x1eaa: return {'A', .Circumflex, .Tilde, true}
    case 0x1eab: return {'a', .Circumflex, .Tilde, true}
    case 0x1eac: return {'A', .Circumflex, .Dot, true}
    case 0x1ead: return {'a', .Circumflex, .Dot, true}
    case 0x1eae: return {'A', .Breve, .Acute, true}
    case 0x1eaf: return {'a', .Breve, .Acute, true}
    case 0x1eb0: return {'A', .Breve, .Grave, true}
    case 0x1eb1: return {'a', .Breve, .Grave, true}
    case 0x1eb2: return {'A', .Breve, .Hook, true}
    case 0x1eb3: return {'a', .Breve, .Hook, true}
    case 0x1eb4: return {'A', .Breve, .Tilde, true}
    case 0x1eb5: return {'a', .Breve, .Tilde, true}
    case 0x1eb6: return {'A', .Breve, .Dot, true}
    case 0x1eb7: return {'a', .Breve, .Dot, true}
    case 0x1eb8: return {'E', .None, .Dot, true}
    case 0x1eb9: return {'e', .None, .Dot, true}
    case 0x1eba: return {'E', .None, .Hook, true}
    case 0x1ebb: return {'e', .None, .Hook, true}
    case 0x1ebc: return {'E', .None, .Tilde, true}
    case 0x1ebd: return {'e', .None, .Tilde, true}
    case 0x1ebe: return {'E', .Circumflex, .Acute, true}
    case 0x1ebf: return {'e', .Circumflex, .Acute, true}
    case 0x1ec0: return {'E', .Circumflex, .Grave, true}
    case 0x1ec1: return {'e', .Circumflex, .Grave, true}
    case 0x1ec2: return {'E', .Circumflex, .Hook, true}
    case 0x1ec3: return {'e', .Circumflex, .Hook, true}
    case 0x1ec4: return {'E', .Circumflex, .Tilde, true}
    case 0x1ec5: return {'e', .Circumflex, .Tilde, true}
    case 0x1ec6: return {'E', .Circumflex, .Dot, true}
    case 0x1ec7: return {'e', .Circumflex, .Dot, true}
    case 0x1ec8: return {'I', .None, .Hook, true}
    case 0x1ec9: return {'i', .None, .Hook, true}
    case 0x1eca: return {'I', .None, .Dot, true}
    case 0x1ecb: return {'i', .None, .Dot, true}
    case 0x1ecc: return {'O', .None, .Dot, true}
    case 0x1ecd: return {'o', .None, .Dot, true}
    case 0x1ece: return {'O', .None, .Hook, true}
    case 0x1ecf: return {'o', .None, .Hook, true}
    case 0x1ed0: return {'O', .Circumflex, .Acute, true}
    case 0x1ed1: return {'o', .Circumflex, .Acute, true}
    case 0x1ed2: return {'O', .Circumflex, .Grave, true}
    case 0x1ed3: return {'o', .Circumflex, .Grave, true}
    case 0x1ed4: return {'O', .Circumflex, .Hook, true}
    case 0x1ed5: return {'o', .Circumflex, .Hook, true}
    case 0x1ed6: return {'O', .Circumflex, .Tilde, true}
    case 0x1ed7: return {'o', .Circumflex, .Tilde, true}
    case 0x1ed8: return {'O', .Circumflex, .Dot, true}
    case 0x1ed9: return {'o', .Circumflex, .Dot, true}
    case 0x1eda: return {'O', .Horn, .Acute, true}
    case 0x1edb: return {'o', .Horn, .Acute, true}
    case 0x1edc: return {'O', .Horn, .Grave, true}
    case 0x1edd: return {'o', .Horn, .Grave, true}
    case 0x1ede: return {'O', .Horn, .Hook, true}
    case 0x1edf: return {'o', .Horn, .Hook, true}
    case 0x1ee0: return {'O', .Horn, .Tilde, true}
    case 0x1ee1: return {'o', .Horn, .Tilde, true}
    case 0x1ee2: return {'O', .Horn, .Dot, true}
    case 0x1ee3: return {'o', .Horn, .Dot, true}
    case 0x1ee4: return {'U', .None, .Dot, true}
    case 0x1ee5: return {'u', .None, .Dot, true}
    case 0x1ee6: return {'U', .None, .Hook, true}
    case 0x1ee7: return {'u', .None, .Hook, true}
    case 0x1ee8: return {'U', .Horn, .Acute, true}
    case 0x1ee9: return {'u', .Horn, .Acute, true}
    case 0x1eea: return {'U', .Horn, .Grave, true}
    case 0x1eeb: return {'u', .Horn, .Grave, true}
    case 0x1eec: return {'U', .Horn, .Hook, true}
    case 0x1eed: return {'u', .Horn, .Hook, true}
    case 0x1eee: return {'U', .Horn, .Tilde, true}
    case 0x1eef: return {'u', .Horn, .Tilde, true}
    case 0x1ef0: return {'U', .Horn, .Dot, true}
    case 0x1ef1: return {'u', .Horn, .Dot, true}
    case 0x1ef2: return {'Y', .None, .Grave, true}
    case 0x1ef3: return {'y', .None, .Grave, true}
    case 0x1ef4: return {'Y', .None, .Dot, true}
    case 0x1ef5: return {'y', .None, .Dot, true}
    case 0x1ef6: return {'Y', .None, .Hook, true}
    case 0x1ef7: return {'y', .None, .Hook, true}
    case 0x1ef8: return {'Y', .None, .Tilde, true}
    case 0x1ef9: return {'y', .None, .Tilde, true}
    case: return {'?', .None, .None, false}
    }
}

vi_supported :: proc(text: string) -> bool {
    for r in text {
        if r=='\n' || r=='\r' || r=='\t' {continue}
        if !vi_decode(r).supported {return false}
    }
    return true
}

// The same typographic advance applies with or without an initialized Raylib
// window. Width includes the final glyph's small right-side spacing.
vi_advance :: proc(g: Vi_Glyph, size: i32) -> i32 {
    factor:=i32(72)
    switch g.base {
    case ' ': factor=39
    case 'i','l','I','!',':',';',',','.','|','\'','`': factor=46
    case 'r','f','t','j','(',')','[',']','{','}': factor=58
    case 'M','W','m','w','@','%','&': factor=90
    }
    if g.shape==.Horn {factor=max(79,factor)}
    if g.shape==.Stroke {factor=max(79,factor)}
    return (max(size,10)*factor+99)/100
}
vi_line_height :: proc(size: i32) -> i32 {
    s:=max(size,10)
    return s+(s*36+99)/100+7
}
vi_width :: proc(text: string, size: i32) -> i32 {
    line, widest:=i32(0),i32(0)
    for r in text {
        if r=='\r' {continue}
        if r=='\n' {widest=max(widest,line);line=0;continue}
        if r=='\t' {line+=4*vi_advance(vi_decode(' '),size);continue}
        line+=vi_advance(vi_decode(r),size)
    }
    return max(widest,line)
}

vi_line :: proc(x1,y1,x2,y2,thick:f32,color:rl.Color) {
    rl.DrawLineEx({x1,y1},{x2,y2},thick,color)
}
vi_shape_marks :: proc(g: Vi_Glyph, x,body_y,cx,height,k:f32,color:rl.Color) {
    line:=max(1.25,1.35*k)
    top:=body_y-1.7*k
    if g.base>='a' && g.base<='z' {top=body_y+2.7*k}
    switch g.shape {
    case .Middle_Dot: return
    case .None:
    case .Breve:
        vi_line(cx-3.0*k,top-1.5*k,cx-1.8*k,top+0.7*k,line,color)
        vi_line(cx-1.8*k,top+0.7*k,cx+1.8*k,top+0.7*k,line,color)
        vi_line(cx+1.8*k,top+0.7*k,cx+3.0*k,top-1.5*k,line,color)
    case .Circumflex:
        vi_line(cx-3.3*k,top+0.9*k,cx,top-1.8*k,line,color)
        vi_line(cx,top-1.8*k,cx+3.3*k,top+0.9*k,line,color)
    case .Horn:
        hx:=cx+3.7*k
        hy:=body_y+height*0.29
        if g.base<='Z' {hy-=1.7*k}
        vi_line(hx-0.8*k,hy+1.7*k,hx+2.3*k,hy-0.3*k,line,color)
        vi_line(hx+2.3*k,hy-0.3*k,hx+2.3*k,hy-2.0*k,line,color)
    case .Stroke:
        hy:=body_y+height*0.47
        if g.base=='d' { hy=body_y+height*0.25 }
        vi_line(x,hy,cx+4.7*k,hy,line,color)
    }
}
vi_tone_marks :: proc(g: Vi_Glyph,body_y,cx,height,k:f32,color:rl.Color) {
    if g.tone==.None {return}
    if g.tone==.Dot {
        y:=body_y+height*0.94+1
        if g.base=='y' {y=body_y+height+1}
        rl.DrawCircle(i32(cx+0.5),i32(y+0.5),max(1.25,1.35*k),color)
        return
    }
    y:=body_y-1.65*k
    if g.base>='a' && g.base<='z' {y=body_y+2.6*k}
    if g.base=='i' {y=body_y+2.1*k}
    if g.shape==.Circumflex || g.shape==.Breve {y-=3.85*k}
    line:=max(1.2,1.27*k)
    switch g.tone {
    case .Acute: vi_line(cx-1.9*k,y+1.4*k,cx+2.0*k,y-1.8*k,line,color)
    case .Grave: vi_line(cx-2.0*k,y-1.8*k,cx+1.9*k,y+1.4*k,line,color)
    case .Hook:
        vi_line(cx-1.8*k,y-1.1*k,cx+0.5*k,y-1.8*k,line,color)
        vi_line(cx+0.5*k,y-1.8*k,cx+1.8*k,y-0.45*k,line,color)
        vi_line(cx+1.8*k,y-0.45*k,cx-0.2*k,y+1.5*k,line,color)
    case .Tilde:
        vi_line(cx-3.0*k,y+0.8*k,cx-1.4*k,y-0.9*k,line,color)
        vi_line(cx-1.4*k,y-0.9*k,cx+0.9*k,y+0.6*k,line,color)
        vi_line(cx+0.9*k,y+0.6*k,cx+2.9*k,y-0.9*k,line,color)
    case .None,.Dot:
    }
}
vi_draw_glyph :: proc(g: Vi_Glyph,x,y,size:i32,color:rl.Color) {
    if g.base==' ' {return}
    s:=max(size,10)
    k:=f32(s)/16
    body:=y+(s*39+99)/100+2
    cx:=f32(x)+max(2.0,f32(vi_advance(g,s))*0.46)
    if g.shape==.Middle_Dot {
        rl.DrawCircle(i32(cx),i32(f32(body)+f32(s)*0.43),max(1.25,1.35*k),color)
        return
    }
    if g.base=='i' && g.tone!=.None && g.tone!=.Dot {
        // Above-vowel accents replace i's dot. A simple stem avoids drawing
        // the built-in dot or erasing pixels from the background.
        vi_line(cx,f32(body)+4.85*k,cx,f32(body)+13.0*k,max(1.5,1.85*k),color)
    } else {
        glyph:=[2]u8{g.base,0}
        rl.DrawText(cstring(&glyph[0]),x+1,body,s,color)
    }
    vi_shape_marks(g,f32(x),f32(body),cx,f32(s),k,color)
    vi_tone_marks(g,f32(body),cx,f32(s),k,color)
}
vi_draw :: proc(text:string,x,y,size:i32,color:rl.Color) {
    col,row:=x,y
    for r in text {
        if r=='\r' {continue}
        if r=='\n' {col=x;row+=vi_line_height(size);continue}
        if r=='\t' {col+=4*vi_advance(vi_decode(' '),size);continue}
        glyph:=vi_decode(r)
        vi_draw_glyph(glyph,col,row,size,color)
        col+=vi_advance(glyph,size)
    }
}

vi_headless_ok :: proc() -> bool {
    all_vowels:="ÀÁÂÃÈÉÊÌÍÒÓÔÕÙÚÝàáâãèéêìíòóôõùúýĂăĐđĨĩŨũƠơƯưẠạẢảẤấẦầẨẩẪẫẬậẮắẰằẲẳẴẵẶặẸẹẺẻẼẽẾếỀềỂểỄễỆệỈỉỊịỌọỎỏỐốỒồỔổỖỗỘộỚớỜờỞởỠỡỢợỤụỦủỨứỪừỬửỮữỰựỲỳỴỵỶỷỸỹ"
    return vi_supported(all_vowels) && vi_supported("F1 / 123!?\r\n\t") &&
           vi_supported("Tiếng Việt: Nông trại ấm cúng") &&
           !vi_supported("🙂") && !vi_supported("á") &&
           vi_decode(0x1ea5).shape==.Circumflex && vi_decode(0x1ea5).tone==.Acute &&
           vi_decode(0x1ee3).shape==.Horn && vi_decode(0x1ee3).tone==.Dot &&
           vi_decode(0x1eb4).shape==.Breve && vi_decode(0x1eb4).tone==.Tilde &&
           vi_decode(0x111).shape==.Stroke && vi_decode(0xb7).shape==.Middle_Dot &&
           vi_width("ấ",18)==vi_width("a",18) &&
           vi_width("🙂",18)==vi_width("?",18) &&
           vi_width("Ấn Enter\nMột ngày dài",18)==max(vi_width("Ấn Enter",18),vi_width("Một ngày dài",18)) &&
           vi_width("a\tb",18)==vi_width("a    b",18) &&
           vi_line_height(18)>18
}

// root-odin-test: vi_layout_headless_test
vi_layout_headless_test :: proc(t:^testing.T) {
    testing.expect(t,vi_headless_ok(),"Vietnamese glyph support, fallback, shared widths and multiline layout")
}

