package cozy_farm_runtime

import "core:math"
import "core:testing"
import rl "vendor:raylib"

TOOL_TONE_RATE :: 24_000
TOOL_TONE_FRAMES :: 960
TOOL_TONE_PEAK :: 2900
TOOL_TONE_COOLDOWN :: 0.070

Tool_Audio :: struct {
    live_allowed, enabled, failed, owner:bool,
    sound:rl.Sound,
    ready:bool,
    next:f64,
}

Tool_Audio_Sink :: proc(a:^Tool_Audio)

// Generate a short low-level tone without needing an external licensed asset.
tool_audio_samples :: proc()->[TOOL_TONE_FRAMES]i16 {
    samples:[TOOL_TONE_FRAMES]i16
    for i in 1..<len(samples)-1 {
        t:=f64(i)/f64(TOOL_TONE_RATE)
        attack:=min(1.0,f64(i)/96.0)
        decay:=1.0-f64(i)/f64(len(samples)-1)
        samples[i]=i16(f64(TOOL_TONE_PEAK)*attack*decay*decay*math.sin(2*math.PI*620*t))
    }
    return samples
}

tool_audio_play :: proc(a:^Tool_Audio) {
    if !a.ready {
        if !rl.IsAudioDeviceReady() {
            rl.InitAudioDevice()
            a.owner=rl.IsAudioDeviceReady()
        }
        if !rl.IsAudioDeviceReady() {a.failed=true;return}
        samples:=tool_audio_samples()
        wave:=rl.Wave{frameCount=TOOL_TONE_FRAMES,sampleRate=TOOL_TONE_RATE,sampleSize=16,channels=1,
            data=&samples[0]}
        // Raylib copies/converts the input during this call.
        a.sound=rl.LoadSoundFromWave(wave)
        a.ready=rl.IsSoundValid(a.sound)
        if !a.ready {a.failed=true;return}
    }
    if !rl.IsAudioDeviceReady() {a.failed=true;return}
    // A quiet one-shot never changes Windows or Raylib master volume.
    rl.SetSoundVolume(a.sound,0.65)
    if rl.IsSoundPlaying(a.sound) {return}
    rl.PlaySound(a.sound)
}

tool_audio_emit :: proc(a:^Tool_Audio,changed,focused:bool,now:f64,sink:Tool_Audio_Sink=tool_audio_play)->bool {
    if !a.live_allowed || !a.enabled || a.failed || !changed || !focused || !(now>=a.next && now<1e12) {return false}
    a.next=now+TOOL_TONE_COOLDOWN
    sink(a)
    return !a.failed
}

tool_audio_for_selection :: proc(s:^Session) {
    a:=&s.tool_audio
    if !a.live_allowed || !a.enabled || a.failed || !rl.IsWindowReady() || !rl.IsWindowFocused() {return}
    _=tool_audio_emit(a,true,true,rl.GetTime())
}

tool_audio_close :: proc(a:^Tool_Audio) {
    if a.ready && rl.IsAudioDeviceReady() {rl.UnloadSound(a.sound)}
    if a.owner && rl.IsAudioDeviceReady() {rl.CloseAudioDevice()}
    allowed:=a.live_allowed
    a^={live_allowed=allowed}
}

tool_audio_toggle :: proc(a:^Tool_Audio) {
    if !a.live_allowed {return}
    if a.enabled {tool_audio_close(a);return}
    a.enabled=true // No device is opened until a real tool change.
}

tool_audio_chip_rect :: proc(r:rl.Rectangle)->rl.Rectangle {
    return {r.x+r.width-299,r.y+20,227,32}
}

tool_audio_chip_copy :: proc(a:^Tool_Audio)->(en:cstring,vi:string) {
    if a.failed || !a.live_allowed {return "V/Y: sound unavailable","V/Y: không có âm thanh"}
    if a.enabled {return "V/Y: tool sound on","V/Y: âm dụng cụ bật"}
    return "V/Y: tool sound off","V/Y: âm dụng cụ tắt"
}

@(private) qa_tone_calls:int
tool_audio_fake :: proc(a:^Tool_Audio) {
    qa_tone_calls+=1
}

// root-odin-test: tool_audio_opt_in_test
tool_audio_opt_in_test :: proc(t:^testing.T) {
    qa_tone_calls=0
    a:=Tool_Audio{live_allowed=true}
    testing.expect(t,!tool_audio_emit(&a,true,true,1,tool_audio_fake) && qa_tone_calls==0,
        "new sessions are muted until an explicit opt-in")
    tool_audio_toggle(&a)
    testing.expect(t,a.enabled && !a.ready && !a.owner && qa_tone_calls==0,
        "enabling the option does not open audio or play a sound")
    testing.expect(t,!tool_audio_emit(&a,false,true,1,tool_audio_fake) &&
        !tool_audio_emit(&a,true,false,1,tool_audio_fake) &&
        tool_audio_emit(&a,true,true,1,tool_audio_fake) &&
        !tool_audio_emit(&a,true,true,1.01,tool_audio_fake) &&
        tool_audio_emit(&a,true,true,1.08,tool_audio_fake) && qa_tone_calls==2,
        "only actual, focused selection changes send sound; tight bursts are throttled")
    a.failed=true
    testing.expect(t,!tool_audio_emit(&a,true,true,2,tool_audio_fake) && qa_tone_calls==2)
    tool_audio_toggle(&a)
    testing.expect(t,!a.enabled && !a.failed && a.live_allowed)
    samples:=tool_audio_samples()
    peak:=0
    for sample in samples {peak=max(peak,abs(int(sample)))}
    testing.expect(t,samples[0]==0 && samples[len(samples)-1]==0 && peak>200 && peak<=TOOL_TONE_PEAK,
        "generated click has bounded amplitude and zero endpoints")
    r:=rl.Rectangle{122,45,716,510}
    hit:=tool_audio_chip_rect(r)
    en,vi:=tool_audio_chip_copy(&a)
    testing.expect(t,vi_supported(vi) && vi_width(vi,14)<=i32(hit.width)-18 &&
        vi_width(string(en),14)<=i32(hit.width)-18 &&
        !rl.CheckCollisionRecs(hit,read_panel_close_rect(r)) && hit.y+hit.height<options_row(r,0).y,
        "the bilingual opt-in button fits without blocking close or settings rows")
}
