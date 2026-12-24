; InputTip

currentState := "EN"
lastInputState := "", lastExportState := ""
leaveDelay := var.pollInterval + 500
hasTitleChange := 1, hasClassChange := 1, hasProcessChange := 1, hasWindowChange := 1
exePid := "", exeProcess := "", exeTitle := "", exeClass := "", exeControl := ""
lastProcess := "", lastTitle := "", lastClass := "", lastControl := "", lastHwnd := 0, lastPid := ""
hasProcessChange := "", hasTitleChange := "", hasClassChange := "", hasControlClassChange := "", hasWindowChange := ""
lastCaretSymbol := "", lastCursorSymbol := "", lastCursor := "", lastBorderState := ""
hwnd := 0, exeMaximized := "", exeFullscreen := "", exeNormal := ""

updateSymbolDelay()
updateCursorDelay()

if isJAB {
    loop {
        Sleep(var.pollInterval)
        if A_TimeIdle > leaveDelay
            continue

        if var._paused {
            lastCaretSymbol := "", lastCursorSymbol := "", lastCursor := ""
            lastTitle := "", lastClass := "", lastProcess := "", lastControl := ""
            continue
        }

        if !var.caretSymbolType {
            hideCaretSymbol()
            lastCaretSymbol := ""
            lastCursorSymbol := ""
            lastCursor := ""
            continue
        }

        needShow := var.caretSymbolType
        try {
            hwnd := WinExist("A")
            exePid := WinGetPID("A")
            exeProcess := ProcessGetName(exePid)
            exeTitle := WinGetTitle("A")
            exeClass := WinGetClass("A")
            if focusHwnd := getFocusedHwnd()
                try exeControl := WinGetClass(focusHwnd)

            if !InStr(getCaretCapture().capture, "JAB") {
                hideCaretSymbol()
                lastCaretSymbol := ""
                lastCursorSymbol := ""
                lastCursor := ""
                continue
            }

            hasProcessChange := lastProcess != exeProcess
            hasTitleChange := lastTitle != exeTitle
            hasClassChange := lastClass != exeClass
            hasControlClassChange := lastControl != exeControl

            if hasControlClassChange || hasTitleChange || hasClassChange || hasProcessChange {
                if matchWindowDisplay(var.WindowCaretSymbolRule["hide"]) || !matchWindowDisplay(var.WindowCaretSymbolRule["show"])
                    hideCaretSymbol(), needShow := 0

                lastCaretSymbol := ""
                lastCursorSymbol := ""
                lastCursor := ""
                lastProcess := exeProcess
                lastTitle := exeTitle
                lastClass := exeClass
                lastControl := exeControl
            }
        } catch {
            hideCaretSymbol()
            needShow := 0
        }

        try {
            currentState := IME.GetInputModeText()
        } catch {
            hideCaretSymbol()
            continue
        }

        if !currentState
            continue

        ShowCaretSymbolEx(currentState)
    }
} else {
    loop {
        Sleep(var.pollInterval)
        try JevControl.Pump(getForegroundHwnd())
        if A_TimeIdle > leaveDelay && !(var.jevControlEnabled && (JevControl.wanted || JevControl.DisplayState(currentState) != lastInputState))
            continue

        if var._paused {
            lastCaretSymbol := "", lastCursorSymbol := "", lastCursor := ""
            lastTitle := "", lastClass := "", lastProcess := "", lastControl := ""
            lastHwnd := 0, lastPid := ""
            continue
        }

        needShow := var.caretSymbolType
        try {
            identity := readForegroundIdentity()
            hwnd := identity.hwnd
            exePid := identity.pid
            exeProcess := identity.process
            exeTitle := identity.title
            exeClass := identity.class
            exeControl := identity.control

            ; Fullscreen/DirectX switches can briefly report no foreground window.
            ; Keep the previous identity so the next successful read still retriggers.
            if !hwnd || exeProcess == "" {
                hideCaretSymbol()
                needShow := 0
                continue
            }

            if var.borderActive || var.overlayActive {
                exeMaximized := WinGetMinMax(hwnd) == 1
                exeFullscreen := isFullscreen(hwnd)
                exeNormal := !exeMaximized && !exeFullscreen
            }

            hasWindowChange := lastHwnd != hwnd || lastPid != exePid
            hasProcessChange := lastProcess != exeProcess
            hasTitleChange := lastTitle != exeTitle
            hasClassChange := lastClass != exeClass
            hasControlClassChange := lastControl != exeControl

            if hasProcessChange
                initMonitor()

            if hasWindowChange || hasControlClassChange || hasTitleChange || hasClassChange || hasProcessChange {
                if var.caretSymbolType && exePid != appPid && (matchWindowDisplay(var.WindowCaretSymbolRule["hide"]) || !matchWindowDisplay(var.WindowCaretSymbolRule["show"]))
                    hideCaretSymbol(), needShow := 0

                if !waitForForegroundHwnd(hwnd, 400) {
                    hideCaretSymbol()
                    needShow := 0
                    continue
                }

                identity := readForegroundIdentity()
                if identity.hwnd != hwnd || identity.process == "" {
                    hideCaretSymbol()
                    needShow := 0
                    continue
                }
                exePid := identity.pid
                exeProcess := identity.process
                exeTitle := identity.title
                exeClass := identity.class
                exeControl := identity.control
                hasWindowChange := lastHwnd != hwnd || lastPid != exePid
                hasProcessChange := lastProcess != exeProcess
                hasTitleChange := lastTitle != exeTitle
                hasClassChange := lastClass != exeClass
                hasControlClassChange := lastControl != exeControl

                lastCaretSymbol := ""
                lastCursorSymbol := ""
                lastCursor := ""
                lastHwnd := hwnd
                lastPid := exePid
                lastProcess := exeProcess
                lastTitle := exeTitle
                lastClass := exeClass
                lastControl := exeControl

                updateWindowHotkey()
                runTriggers(returnTriggers())
            }
        } catch {
            hideCaretSymbol()
            needShow := 0
        }

        try {
            currentState := IME.GetInputModeText()
        } catch {
            hideCaretSymbol()
            continue
        }

        if !currentState
            continue

        InStr(getCaretCapture().capture, "JAB") ? hideCaretSymbol() : ShowCaretSymbolEx(currentState)

        if IME.GeneralStrategy.isHwndInitPending
            continue

        if var.borderActive {
            try {
                isPined := WinGetExStyle("A") & 0x8

                if isPined
                    targetColor := var.borderColorPinned, targetWidth := var.borderWidthPinned
                else
                    targetColor := var.%"borderColor" currentState%, targetWidth := var.%"borderWidth" currentState%

                if !targetColor
                    targetColor := var.%"borderColor" currentState%

                allowShow := targetColor != ""

                if allowShow && !isPined {
                    switch var.borderShowMode {
                        case "blacklist":
                            if exePid != appPid && matchWindowDisplay(var.WindowBorderRule["hide"])
                                allowShow := false
                        case "whitelist":
                            if exePid != appPid && !matchWindowDisplay(var.WindowBorderRule["show"])
                                allowShow := false
                    }
                }

                currentBorderFingerprint := targetColor "_" targetWidth "_" exeMaximized "_" exeFullscreen "_" allowShow "_" hwnd

                if currentBorderFingerprint != lastBorderState || (var.borderReshowOnTitleChange && hasTitleChange) || (var.borderReshowOnClassChange && hasClassChange) || (var.borderReshowOnProcessChange && hasProcessChange) {
                    if allowShow {
                        if IsSet(activeBorderTimer)
                            SetTimer(activeBorderTimer, 0)

                        if (!var.borderShowOnMaximized && exeMaximized) || (!var.borderShowOnFullscreen && exeFullscreen) || (!var.borderShowOnNormal && exeNormal)
                            hideBorder(hwnd)
                        else
                            showBorder(targetColor, targetWidth, hwnd)

                        if var.borderHideDelay {
                            activeBorderTimer := hideBorder.Bind(hwnd)
                            SetTimer(activeBorderTimer, -returnMaxTimerNumber(var.borderHideDelay))
                        }
                    } else {
                        if IsSet(activeBorderTimer)
                            SetTimer(activeBorderTimer, 0)
                        hideBorder(hwnd)
                    }
                    lastBorderState := currentBorderFingerprint
                }
            } catch {
                hideBorder()
                lastBorderState := ""
            }
        } else {
            if lastBorderState != "" {
                try hideBorder(WinExist("A"))
                lastBorderState := ""
            }
        }

        switch var.cursorSymbolShowMode {
            case "blacklist":
                if exePid != appPid && matchWindowDisplay(var.WindowCursorSymbolRule["hide"])
                    hideCursorSymbol()
                else if !cursorDelayState.hidden
                    ShowCursorSymbolEx(currentState)
            case "whitelist":
                if exePid != appPid && !matchWindowDisplay(var.WindowCursorSymbolRule["show"])
                    hideCursorSymbol()
                else if !cursorDelayState.hidden
                    ShowCursorSymbolEx(currentState)
            default:
                hideCursorSymbol()
        }

        loadCursor(currentState)
        if var.overlayActive {
            overlayState := JevControl.DisplayState(currentState)
            if overlayState != lastInputState || (var.overlayReshowOnTitleChange && hasTitleChange) || (var.overlayReshowOnClassChange && hasClassChange) || (var.overlayReshowOnProcessChange && hasProcessChange) {
                if (!var.overlayShowOnMaximized && exeMaximized) || (!var.overlayShowOnFullscreen && exeFullscreen) || (!var.overlayShowOnNormal && exeNormal) {
                    hideOverlay()
                } else {
                    switch var.overlayShowMode {
                        case "blacklist":
                            (exePid != appPid && matchWindowDisplay(var.WindowOverlayRule["hide"])) ? hideOverlay() : showOverlay(overlayState, true)
                        case "whitelist":
                            (exePid != appPid && !matchWindowDisplay(var.WindowOverlayRule["show"])) ? hideOverlay() : showOverlay(overlayState, true)
                        default:
                            showOverlay(overlayState, true)
                    }
                }
                lastInputState := overlayState
            }
        }

        if var.exportState && currentState != lastExportState {
            f := FileOpen(var.exportStateFile, "w-wd", "UTF-8-RAW")
            f.Write(currentState)
            f.Close()
            lastExportState := currentState
        }
    }
}
