#Requires AutoHotkey v2.0
#Warn All, Off
#NoTrayIcon
#Include ..\src\core\jev-control.ahk
OnError((err, *) => (FileAppend(err.Message " at " err.File ":" err.Line "`n", "**"), ExitApp(1)))
checks := 0
assert(condition, label) {
    global checks
    if !condition
        throw Error(label)
    checks++
}
for bad in ['{"v":1,"v":2}', '{"x":true,}', '[1,]', '{"x":"\q"}', '[] trailing', '{"x":01}'] {
    rejected := false
    try JevJSON.Parse(bad)
    catch
        rejected := true
    assert(rejected, "invalid JSON rejected: " bad)
}
assert(JevJSON.Parse('{"value":"\u7e41\u9ad4","array":[true,false,-1.5]}')["value"] == "繁體", "Unicode JSON")
cache := JevStateCache()
for mode, state in Map("ascii", "EN", "zh_hans", "CN_S", "zh_hant", "CN_T") {
    reply := JevJSON.Parse('{"v":1,"result":"ok","target":{"hwnd":123},"state":{"valid":true,"mode":"' mode '"}}')
    assert(cache.Accept(reply, 123, 1000), "accept " mode)
    assert(cache.State("CN", 123, 1100) == state, "display " mode)
    assert(cache.State("EN", 123, 1100) == state, "Jev overrides unreliable legacy mode " mode)
    assert(cache.State("US", 123, 1100) == "US", "ENG keyboard wins")
    assert(cache.State("Caps", 123, 1100) == "Caps", "CapsLock wins")
    assert(cache.State("CN", 456, 1100) == "CN", "another window is unknown")
    assert(cache.State("CN", 123, 2600) == "", "expired cache is hidden")
    reply["state"]["valid"] := false
    assert(!cache.Accept(reply, 123, 1000) && cache.State("CN", 123, 1100) == "", "invalid hides old state")
}
reply := JevJSON.Parse('{"v":1,"result":"ok","target":{"hwnd":123,"pid":11,"tid":22,"focus_hwnd":33},"focus_serial":4,"jev":{"active":true},"state":{"valid":true,"mode":"zh_hant"}}')
assert(cache.Accept(reply, 123, 1000) && cache.State("EN", 123, 1100) == "CN_T", "active Jev traditional is shown")
reply := JevJSON.Parse('{"v":1,"result":"no_context","target":{"hwnd":123,"pid":11,"tid":22,"focus_hwnd":0},"focus_serial":5,"jev":{"active":true}}')
assert(!cache.Accept(reply, 123, 1200) && cache.known && cache.State("EN", 123, 1200) == "", "no_context hides generic EN")
reply := JevJSON.Parse('{"v":1,"result":"ok","target":{"hwnd":123,"pid":11,"tid":22,"focus_hwnd":33},"focus_serial":6,"jev":{"active":true},"state":{"valid":false,"mode":"zh_hant"}}')
assert(!cache.Accept(reply, 123, 1300) && cache.State("EN", 123, 1300) == "", "invalid Jev state hides generic EN")
assert(cache.Accept(JevJSON.Parse('{"v":1,"result":"ok","target":{"hwnd":123},"jev":{"active":true},"state":{"valid":true,"mode":"ascii"}}'), 123, 1400), "restore ascii before expiry")
assert(cache.State("EN", 123, 1400 + JevStateCache.maxAge + 1) == "", "maxAge expiry hides generic EN")
reply := JevJSON.Parse('{"v":1,"result":"not_active","target":{"hwnd":123},"jev":{"active":false}}')
assert(!cache.Accept(reply, 123, 1500) && !cache.known && cache.State("EN", 123, 1500) == "EN", "not_active restores generic EN")
assert(cache.Accept(JevJSON.Parse('{"v":1,"result":"ok","target":{"hwnd":123,"pid":11,"tid":22,"focus_hwnd":33},"focus_serial":7,"jev":{"active":true},"state":{"valid":true,"mode":"zh_hans"}}'), 123, 2000), "accept simplified before busy")
assert(!cache.Accept(JevJSON.Parse('{"v":1,"result":"busy","reason":"timeout","target":{"hwnd":123,"pid":11,"tid":22,"focus_hwnd":33},"focus_serial":7,"jev":{"active":true}}'), 123, 2100), "busy timeout retains last read")
assert(cache.State("EN", 123, 2100) == "CN_S", "busy timeout keeps simplified within maxAge")
assert(!cache.Accept(JevJSON.Parse('{"v":1,"result":"busy","reason":"session_locked","target":{"hwnd":123,"pid":11,"tid":22,"focus_hwnd":33},"focus_serial":7,"jev":{"active":true}}'), 123, 2200), "busy session_locked retains last read")
assert(cache.State("CN", 123, 2200) == "CN_S", "busy session_locked keeps simplified within maxAge")
assert(cache.State("CN", 123, 2000 + JevStateCache.maxAge + 1) == "", "retained busy state still expires")
assert(cache.Accept(JevJSON.Parse('{"v":1,"result":"ok","target":{"hwnd":123,"pid":11,"tid":22,"focus_hwnd":33},"focus_serial":8,"jev":{"active":true},"state":{"valid":true,"mode":"zh_hant"}}'), 123, 3000), "accept traditional before context change")
reply := JevJSON.Parse('{"v":1,"result":"busy","reason":"timeout","target":{"hwnd":123,"pid":11,"tid":99,"focus_hwnd":44},"focus_serial":9,"jev":{"active":true}}')
assert(!cache.Accept(reply, 123, 3100) && cache.mode == "" && cache.State("EN", 123, 3100) == "", "context change clears stale script state")
assert(jevOverlayStates().Length == 8, "overlay states remain separate")
assert(jevNormalizeHwnd(0x1FFFFFFFF) == 0xFFFFFFFF, "HWND is normalized to 32 bits")
wanted := {hwnd: 100, mode: "zh_hant", until: 5000, process: "FixtureGame.exe", missingUntil: 1750}
assert(jevKeepWanted(wanted, 100, 1200, "FixtureGame.exe"), "same hwnd keeps Jev target")
assert(jevKeepWanted(wanted, 0, 1500, ""), "brief missing foreground keeps Jev target")
assert(!jevKeepWanted(wanted, 0, 1800, ""), "expired missing-foreground grace cancels")
assert(jevKeepWanted(wanted, 200, 1200, "FixtureGame.exe"), "same process hwnd recreation keeps target")
assert(!jevKeepWanted(wanted, 200, 1200, "Other.exe"), "different process cancels target")
assert(!jevKeepWanted(wanted, 100, 5000, "FixtureGame.exe"), "deadline cancels target")
reply := JevJSON.Parse('{"v":1,"result":"ok","target":{"hwnd":4294967396},"state":{"valid":true,"mode":"zh_hant"}}')
assert(cache.Accept(reply, 100, 1000), "accept HWND with high bits")
assert(cache.State("CN", 100, 1100) == "CN_T", "normalized HWND still maps traditional")
request := JevPipeRequest("\\.\pipe\InputTip-missing-test-" DllCall("GetCurrentProcessId"), '{}', 50)
assert(request.Poll() && request.reply == "", "missing pipe fails without blocking")
FileAppend("PASS: " checks " Jev parser/cache/client checks`n", "*")
ExitApp(0)
