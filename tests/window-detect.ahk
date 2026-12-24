#Requires AutoHotkey v2.0
#Warn All, Off
#NoTrayIcon
#Include ..\src\core\utils.ahk
OnError((err, *) => (FileAppend(err.Message " at " err.File ":" err.Line "`n", "**"), ExitApp(1)))
checks := 0
assert(condition, label) {
    global checks
    if !condition
        throw Error(label)
    checks++
}

assert(normalizeHwnd(0) == 0, "empty hwnd")
assert(normalizeHwnd(123) == 123, "plain hwnd")
assert(normalizeHwnd(0x1FFFFFFFF) == 0xFFFFFFFF, "hwnd high bits stripped")
assert(shouldRunUnconditionalWindowRules(1, 0), "process change fires process rules")
assert(shouldRunUnconditionalWindowRules(0, 1), "hwnd/pid change fires process rules")
assert(!shouldRunUnconditionalWindowRules(0, 0), "title-only change does not fire process rules")
FileAppend("PASS: " checks " window detection helper checks`n", "*")
ExitApp(0)
