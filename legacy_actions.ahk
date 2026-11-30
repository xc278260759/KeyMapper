; ============================================================
; 旧 wacom_key.ahk 的动作型功能
; 这里只保留函数，热键统一由 KeyMapper.ini 的 Action 规则注册
; ============================================================

RunAction(name) {
    switch name {
        case "ToggleCaps":
            SetCapsLockState(!GetKeyState("CapsLock", "T"))
        case "UnrealMMB":
            UnrealMMB()
        case "ExplorerPath":
            A_Clipboard := Explorer_GetSelection("path")
        case "ExplorerPaths":
            A_Clipboard := Explorer_GetSelection("paths")
        case "ExplorerName":
            A_Clipboard := Explorer_GetSelection("name")
        case "ExplorerNavPane":
            ExplorerNavPane()
        case "HoudiniUSD":
            A_Clipboard := houdini_GetUSDPath()
        case "SC2Exit":
            SC2Exit()
    }

    if RegExMatch(name, "^SC2Click10:([a-z])$", &m) {
        SC2Click10(m[1])
        return
    }
    if RegExMatch(name, "^SC2Hold:([a-z])$", &m) {
        SC2Hold(m[1])
        return
    }
}

SC2Exit() {
    Send "{F12}"
    Sleep 200
    WinMinimize "A"
}

SC2Click10(key) {
    Loop 10
        Send "{" . key . "}"
    Send "{space up}"
    Send "{space up}"
    Send "{space up}"
}

SC2Hold(key) {
    if (GetKeyState(key) && GetKeyState("LButton")) {
        Send "{" . key . " Down}"
        while GetKeyState(key, "P") {
            Click
            Sleep 100
        }
        Sleep 100
        Send "{" . key . " Up}"
        Click
    }
}

UnrealMMB() {
    if GetKeyState("MButton", "P") {
        Send "{Ctrl Down}{LButton Down}{RButton Down}"
        KeyWait "MButton"
        Send "{RButton Up}{LButton Up}{Ctrl Up}"
    }
}

ExplorerNavPane() {
    Send "!v"
    Sleep 150
    Send "n"
    Sleep 150
    Send "{Space}"
}

houdini_GetUSDPath() {
    Send("^c")
    ClipWait(1)
    clipboardContent := A_Clipboard
    if (InStr(clipboardContent, "/")) {
        usdName := StrSplit(clipboardContent, "/")
        MsgBox usdName[-1]
        return usdName[-1]
    }
}

Explorer_GetSelection(iee) {
    result := ""
    winClass := WinGetClass("ahk_id" . hWnd := WinExist("A"))
    if !(winClass ~= "^(Progman|WorkerW|(Cabinet|Explore)WClass)$")
        Return
    shellWindows := ComObject("Shell.Application").Windows
    if (winClass ~= "Progman|WorkerW")
        shellFolderView := shellWindows.Item(ComValue(VT_UI4 := 0x13, SWC_DESKTOP := 0x8)).Document
    else {
        for window in shellWindows
            if (hWnd = window.HWND) && (shellFolderView := window.Document)
                break
    }

    if (iee == "path") {
        for item in shellFolderView.SelectedItems
            result .= (result = "" ? "" : "`n") . item.Path
        Return result
    }
    if (iee == "paths") {
        for item in shellFolderView.SelectedItems
            result .= (result = "" ? "" : "`n") . item.Path
        Return StrReplace(result, "\", "/")
    }
    if (iee == "name") {
        for item in shellFolderView.SelectedItems
            result .= (result = "" ? "" : "`n") . item.Name
        Return result
    }
}
