#Requires AutoHotkey v2.0
#SingleInstance Force
SetWorkingDir A_ScriptDir

; ============================================================
; KeyMapper - 键鼠映射工具（AHK v2）
; 规则存于 KeyMapper.ini；动作型旧热键在 legacy_actions.ahk
; ============================================================

global AppName := "KeyMapper"
global ConfigFile := A_ScriptDir "\KeyMapper.ini"
global Rules := []
global HotkeyErrors := []
global HotkeyRegistry := Map()
global MouseDownState := Map()
global ProbeErrors := []
global StartupEnabled := false
global MainGui := ""
global RuleList := ""
global AppList := ""
global AppNames := []
global SelectedApp := "*"
global DisplayRules := []
global StatusBar := ""
global StartupCheck := ""
global IsSelfTest := false
global IsTestRun := false
global IsRebuildConfig := false
global IsReloadTest := false

for arg in A_Args {
    if (arg = "--selftest")
        IsSelfTest := true
    else if (arg = "--testrun")
        IsTestRun := true
    else if (arg = "--rebuildconfig")
        IsRebuildConfig := true
    else if (arg = "--reloadtest")
        IsReloadTest := true
}

if IsRebuildConfig {
    Rules := []
    CreateDefaultRules()
    StartupEnabled := false
    SaveConfig()
    ExitApp
}

if IsReloadTest {
    try {
        BuildHotkeys()
        BuildGui(false)
        ReloadAll()
        f := FileOpen(A_ScriptDir "\reloadtest.txt", "w", "UTF-8-RAW")
        f.Write("reload=ok`n")
        f.Close()
    } catch as e {
        f := FileOpen(A_ScriptDir "\reloadtest.txt", "w", "UTF-8-RAW")
        f.Write("reload=FATAL: " e.Message " @ " e.File ":" e.Line "`n")
        f.Close()
    }
    ExitApp
}

LoadConfig()

if IsTestRun {
    BuildHotkeys()
    Sleep 4000
    ExitApp
}

if IsSelfTest {
    try {
        BuildHotkeys()
        ProbeMouseHotkeys()
        BuildGui(false)
        UpdateStatus()
        ShowRuleDialog(0, false)
    } catch as e {
        try FileDelete A_ScriptDir "\selftest.txt"
        FileAppend("KeyMapper selftest`nFATAL: " e.Message " @ " e.File ":" e.Line "`n", A_ScriptDir "\selftest.txt")
        ExitApp
    }
    SelfTestReport()
    MainGui.Destroy()
    ExitApp
}

BuildHotkeys()
BuildGui()
BuildTray()
UpdateStatus()

; ============================================================
; 配置读写
; ============================================================

ReadIniMap() {
    global ConfigFile
    result := Map()
    if !FileExist(ConfigFile)
        return result

    f := FileOpen(ConfigFile, "r", "UTF-8-RAW")
    if !f
        return result
    text := f.Read()
    f.Close()
    if (SubStr(text, 1, 1) = Chr(0xFEFF))
        text := SubStr(text, 2)

    section := ""
    for line in StrSplit(text, "`n", "`r") {
        line := Trim(line)
        if (line = "" || SubStr(line, 1, 1) = ";")
            continue
        if (SubStr(line, 1, 1) = "[" && SubStr(line, -1) = "]") {
            section := SubStr(line, 2, StrLen(line) - 2)
            if !result.Has(section)
                result[section] := Map()
            continue
        }
        p := InStr(line, "=")
        if (p && section != "") {
            key := Trim(SubStr(line, 1, p - 1))
            value := Trim(SubStr(line, p + 1))
            result[section][key] := value
        }
    }
    return result
}

GetIniValue(map, section, key, default := "") {
    if (map.Has(section) && map[section].Has(key))
        return map[section][key]
    return default
}

LoadConfig() {
    global Rules, ConfigFile, StartupEnabled

    Rules := []
    if !FileExist(ConfigFile) {
        CreateDefaultRules()
        StartupEnabled := false
        SaveConfig()
        return
    }

    ini := ReadIniMap()
    StartupEnabled := GetIniValue(ini, "General", "Startup", "0") = "1"
    count := Integer(GetIniValue(ini, "General", "Count", "0"))
    if (count < 1) {
        CreateDefaultRules()
        return
    }

    Loop count {
        sec := "Rule" A_Index
        r := {
            Enabled: GetIniValue(ini, sec, "Enabled", "1") = "1",
            App: GetIniValue(ini, sec, "App", "*"),
            From: GetIniValue(ini, sec, "From", ""),
            To: GetIniValue(ini, sec, "To", ""),
            Type: GetIniValue(ini, sec, "Type", "Remap")
        }
        if (Trim(r.From) != "")
            Rules.Push(r)
    }

    version := Integer(GetIniValue(ini, "General", "Version", "0"))
    if (version < 2) {
        EnsureBuiltinRules()
        EnsureGameRules()
        SaveConfig()
    } else if (version < 3) {
        EnsureGameRules()
        SaveConfig()
    } else if (version < 4) {
        UpgradeCapsLockWildcard()
        SaveConfig()
    }
}

CreateDefaultRules() {
    global Rules
    Rules := []
    EnsureBuiltinRules()
    EnsureGameRules()
}

EnsureBuiltinRules() {
    for r in BuiltinRuleList()
        EnsureRule(r.App, r.From, r.To, r.Type)
}

EnsureGameRules() {
    for r in GameRuleList()
        EnsureRule(r.App, r.From, r.To, r.Type)
}

UpgradeCapsLockWildcard() {
    global Rules
    for r in Rules {
        if (r.App = "*" && r.From = "CapsLock" && r.To = "RButton" && r.Type = "Remap")
            r.From := "*CapsLock"
    }
}

BuiltinRuleList() {
    return [
        {App: "*", From: "*CapsLock", To: "RButton", Type: "Remap"},
        {App: "*", From: "#CapsLock", To: "ToggleCaps", Type: "Action"},

        {App: "maya.exe", From: "!Left", To: "WheelDown", Type: "Remap"},
        {App: "maya.exe", From: "!Right", To: "WheelUp", Type: "Remap"},

        {App: "UnrealEditor.exe", From: "!Left", To: "WheelDown", Type: "Remap"},
        {App: "UnrealEditor.exe", From: "!Right", To: "WheelUp", Type: "Remap"},
        {App: "UnrealEditor.exe", From: "^MButton", To: "UnrealMMB", Type: "Action"},

        {App: "rizomuv.exe", From: "!Left", To: "WheelDown", Type: "Remap"},
        {App: "rizomuv.exe", From: "!Right", To: "WheelUp", Type: "Remap"},

        {App: "clarisse.exe", From: "f1", To: "{Insert}", Type: "Remap"},
        {App: "clarisse.exe", From: "#w", To: "{RButton}Wireframe{Return}", Type: "Send"},
        {App: "clarisse.exe", From: "#s", To: "{RButton}Simple Shading Smooth{Return}", Type: "Send"},
        {App: "clarisse.exe", From: "#e", To: "{RButton}Simple Shading Flat{Return}", Type: "Send"},
        {App: "clarisse.exe", From: "#r", To: "{RButton}previz{Return}", Type: "Send"},
        {App: "clarisse.exe", From: "#d", To: "{RButton}Rendering{Return}", Type: "Send"},

        {App: "explorer.exe", From: "^+c", To: "ExplorerPath", Type: "Action"},
        {App: "explorer.exe", From: "!+c", To: "ExplorerPaths", Type: "Action"},
        {App: "explorer.exe", From: "^+v", To: "ExplorerName", Type: "Action"},
        {App: "explorer.exe", From: "#s", To: "ExplorerNavPane", Type: "Action"},

        {App: "houdinifx.exe", From: "^+c", To: "HoudiniUSD", Type: "Action"},

        {App: "DeepSeek Harness.exe", From: "^+/", To: "{Text}/plan{Enter}", Type: "Send"},
        {App: "DeepSeek Harness.exe", From: "^!/", To: "等确认反馈再开工", Type: "SendText"}
    ]
}

GameRuleList() {
    list := [
        {App: "SC2_x64.exe", From: "~space & Esc", To: "SC2Exit", Type: "Action"}
    ]
    keys := ["q", "w", "e", "r", "t", "a", "s", "d", "f", "g", "z", "x", "c", "v", "b"]
    for key in keys
        list.Push({App: "SC2_x64.exe", From: "~space & " . key, To: "SC2Click10:" . key, Type: "Action"})
    for key in keys
        list.Push({App: "SC2_x64.exe", From: "~" . key, To: "SC2Hold:" . key, Type: "Action"})
    return list
}

EnsureRule(app, from, to, type) {
    global Rules
    for r in Rules {
        if (StrLower(r.App) = StrLower(app) && StrLower(r.From) = StrLower(from))
            return
    }
    Rules.Push({Enabled: true, App: app, From: from, To: to, Type: type})
}

SaveConfig() {
    global Rules, ConfigFile, StartupEnabled
    text := "[General]`nVersion=4`nCount=" Rules.Length "`nStartup=" (StartupEnabled ? "1" : "0") "`n`n"
    for i, r in Rules {
        text .= "[Rule" i "]`n"
        text .= "Enabled=" (r.Enabled ? "1" : "0") "`n"
        text .= "App=" r.App "`n"
        text .= "From=" r.From "`n"
        text .= "To=" r.To "`n"
        text .= "Type=" r.Type "`n`n"
    }
    f := FileOpen(ConfigFile, "w", "UTF-8-RAW")
    if !f
        throw Error("无法写入配置文件：" ConfigFile)
    f.Write(text)
    f.Close()
}

; ============================================================
; 热键注册
; ============================================================

BuildHotkeys() {
    global Rules, HotkeyErrors, HotkeyRegistry, MouseDownState

    ; 先注销上一轮注册的热键
    for _, hk in HotkeyRegistry {
        try Hotkey(hk, "", "Off")
    }
    HotkeyRegistry := Map()
    MouseDownState := Map()
    HotkeyErrors := []
    HotIf()

    for i, r in Rules {
        if !r.Enabled
            continue
        key := Trim(r.From)
        if (key = "")
            continue

        app := Trim(r.App)
        cond := (app = "" || app = "*") ? "" : app

        try {
            if (cond != "")
                HotIf(MakeAppCond(cond))
            else
                HotIf()

            hk := InStr(key, " & ") ? key : "$" . key
            Hotkey(hk, HandlerDown.Bind(i), "On")
            HotkeyRegistry[hk] := hk

            ; 键/鼠标键 -> 鼠标键：需要按下/抬起成对处理，才能按住拖动
            if (r.Type = "Remap" && IsMouseButton(Trim(r.To)) && !IsWheel(key)) {
                if (cond != "")
                    HotIf(MakeAppCond(cond))
                else
                    HotIf()
                up := "$" key " Up"
                Hotkey(up, HandlerUp.Bind(i), "On")
                HotkeyRegistry[up] := up
            }
        } catch as e {
            HotkeyErrors.Push("规则 " i "（" r.From "）：" e.Message)
        }
    }

    HotIf()
}

MakeAppCond(app) {
    return (*) => WinActive("ahk_exe " app)
}

HandlerDown(ruleIndex, *) {
    global Rules, MouseDownState
    r := Rules[ruleIndex]
    if !r.Enabled
        return

    switch r.Type {
        case "Block":
            return
        case "SendText":
            SendText r.To
            return
        case "Send":
            Send r.To
            return
        case "Action":
            RunAction(r.To)
            return
        case "Run":
            Run r.To
            return
    }

    to := Trim(r.To)
    if (to = "")
        return

    if IsWheel(to) {
        Send "{" to "}"
    } else if (IsMouseButton(to) && !IsWheel(r.From)) {
        ; 键盘自动重复会再次触发 Down；同一规则按住期间只发一次 Down
        if !MouseDownState.Has(ruleIndex) {
            MouseDownState[ruleIndex] := true
            SendInput "{Blind}{" to " Down}"
        }
    } else {
        Send NormalizeSendTarget(to)
    }
}

NormalizeSendTarget(to) {
    t := Trim(to)
    if (t = "")
        return ""
    if (SubStr(t, 1, 1) = "{")
        return t
    if InStr("^!#+~$", SubStr(t, 1, 1))
        return t
    if RegExMatch(t, "i)^(F(?:[1-9]|1[0-9]|2[0-4])|Enter|Tab|Esc|Escape|Space|Backspace|BS|Delete|Del|Insert|Ins|Home|End|PgUp|PgDn|Up|Down|Left|Right|CapsLock|NumLock|ScrollLock|PrintScreen|Pause|AppsKey|Sleep|Numpad[0-9]|NumpadDot|NumpadEnter|NumpadAdd|NumpadSub|NumpadMult|NumpadDiv|LButton|RButton|MButton|XButton1|XButton2|WheelUp|WheelDown|WheelLeft|WheelRight)$")
        return "{" t "}"
    return t
}

HandlerUp(ruleIndex, *) {
    global Rules, MouseDownState
    r := Rules[ruleIndex]
    if !r.Enabled
        return
    if (r.Type != "Remap")
        return
    if !IsMouseButton(Trim(r.To))
        return
    if IsWheel(r.From)
        return
    if MouseDownState.Has(ruleIndex) {
        MouseDownState.Delete(ruleIndex)
        SendInput "{Blind}{" Trim(r.To) " Up}"
    }
}

IsMouseButton(name) {
    n := StrLower(Trim(name))
    return (n = "lbutton" || n = "rbutton" || n = "mbutton" || n = "xbutton1" || n = "xbutton2")
}

IsWheel(name) {
    n := StrLower(Trim(name))
    return (n = "wheelup" || n = "wheeldown" || n = "wheelleft" || n = "wheelright")
}

ProbeMouseHotkeys() {
    global ProbeErrors
    ProbeErrors := []
    for name in ["LButton", "RButton", "MButton", "XButton1", "XButton2", "WheelUp", "WheelDown", "WheelLeft", "WheelRight"] {
        try {
            Hotkey("$" name, (*) => 0, "On")
            Hotkey("$" name, "", "Off")
        } catch as e {
            ProbeErrors.Push(name "：" e.Message)
        }
    }
}

TestSendTarget() {
    errs := []
    cases := [["F14", "{F14}"], ["^v", "^v"], ["a", "a"], ["{Enter}", "{Enter}"], ["!{Tab}", "!{Tab}"], ["Insert", "{Insert}"]]
    for c in cases {
        got := NormalizeSendTarget(c[1])
        if (got != c[2])
            errs.Push(c[1] " => " got " (期望 " c[2] ")")
    }
    return errs
}

TestGroups() {
    global AppNames, Rules, SelectedApp, RuleList, AppList
    errs := []
    if (AppList.Value < 1)
        errs.Push("应用列表没有选中项")
    if !InStr(AppList.Text, "全局")
        errs.Push("应用列表首项不是全局：" AppList.Text)
    for app in AppNames {
        SelectedApp := app
        RefreshList()
        expected := 0
        for _, r in Rules {
            ra := Trim(r.App)
            if (ra = "")
                ra := "*"
            if (ra = app)
                expected++
        }
        got := RuleList.GetCount()
        if (got != expected)
            errs.Push(app "：显示 " got " 条，应为 " expected " 条")
    }
    SelectedApp := "DeepSeek Harness.exe"
    RefreshList()
    if (RuleList.GetText(2, 3) != "等确认反馈再开工")
        errs.Push("中文输出异常：" RuleList.GetText(2, 3))
    SelectedApp := "*"
    RefreshList()
    return errs
}

SelfTestReport() {
    global Rules, HotkeyErrors, RuleList, ProbeErrors, AppNames
    try FileDelete A_ScriptDir "\selftest.txt"
    SendTargetErrors := TestSendTarget()
    try GroupErrors := TestGroups()
    catch as e
        GroupErrors := ["EXCEPTION: " e.Message " @ " e.File ":" e.Line]
    out := "KeyMapper selftest`n"
    out .= "gui=ok`n"
    out .= "dialog=ok`n"
    out .= "rows=" RuleList.GetCount() "`n"
    out .= "rules=" Rules.Length "`n"
    out .= "apps=" AppNames.Length "`n"
    sc2 := 0
    for _, r in Rules {
        if (r.App = "SC2_x64.exe")
            sc2++
    }
    out .= "sc2_rules=" sc2 " (expected 31)`n"
    if (sc2 != 31)
        out .= "sc2_errors=1`n"
    out .= "group_errors=" GroupErrors.Length "`n"
    for e in GroupErrors
        out .= "GROUP: " e "`n"
    out .= "mouse_probe_errors=" ProbeErrors.Length "`n"
    out .= "sendtarget_errors=" SendTargetErrors.Length "`n"
    for e in SendTargetErrors
        out .= "SENDTARGET: " e "`n"
    for e in ProbeErrors
        out .= "MOUSE: " e "`n"
    for i, r in Rules {
        out .= i "|" r.Enabled "|" r.App "|" r.From "|" r.To "|" r.Type "`n"
    }
    out .= "hotkey_errors=" HotkeyErrors.Length "`n"
    for e in HotkeyErrors
        out .= "ERROR: " e "`n"
    f := FileOpen(A_ScriptDir "\selftest.txt", "w", "UTF-8-RAW")
    if f {
        f.Write(out)
        f.Close()
    }
}

; ============================================================
; 主界面
; ============================================================

BuildGui(showIt := true) {
    global MainGui, RuleList, AppList, StatusBar, StartupCheck

    MainGui := Gui("", "KeyMapper - 键鼠映射")
    MainGui.SetFont("s10", "Microsoft YaHei UI")
    MainGui.Add("Text", "x12 y10 w860", "左侧选应用，右侧显示该应用的全部规则；一个应用可以放多条映射。关闭窗口后仍在托盘运行。")

    AppList := MainGui.Add("ListBox", "x12 y34 w180 h320", [])
    AppList.OnEvent("Change", (*) => OnAppChange())

    RuleList := MainGui.Add("ListView", "x204 y34 w684 h320 Grid Report", ["启用", "输入", "输出", "类型"])
    RuleList.ModifyCol(1, 50)
    RuleList.ModifyCol(2, 170)
    RuleList.ModifyCol(3, 350)
    RuleList.ModifyCol(4, 100)

    MainGui.Add("Button", "x12 y366 w180 h28", "新增应用").OnEvent("Click", (*) => NewApp())
    MainGui.Add("Button", "x204 y366 w90 h28", "添加规则").OnEvent("Click", (*) => AddRule())
    MainGui.Add("Button", "x300 y366 w70 h28", "编辑").OnEvent("Click", (*) => EditSelected())
    MainGui.Add("Button", "x376 y366 w70 h28", "删除").OnEvent("Click", (*) => DeleteSelected())
    MainGui.Add("Button", "x452 y366 w90 h28", "启用/禁用").OnEvent("Click", (*) => ToggleSelected())
    MainGui.Add("Button", "x548 y366 w70 h28", "重载").OnEvent("Click", (*) => ReloadAll())
    MainGui.Add("Button", "x624 y366 w90 h28", "打开配置").OnEvent("Click", (*) => EditConfig())

    StartupCheck := MainGui.Add("CheckBox", "x204 y406 w90", "开机自启")
    StartupCheck.Value := StartupEnabled ? 1 : 0
    StartupCheck.OnEvent("Click", (*) => ToggleStartup())

    MainGui.Add("Button", "x300 y402 w110 h28", "接管旧脚本").OnEvent("Click", (*) => TakeOverOld())
    MainGui.Add("Button", "x820 y402 w68 h28", "退出").OnEvent("Click", (*) => ExitApp())

    StatusBar := MainGui.Add("StatusBar", , "就绪")
    RuleList.OnEvent("DoubleClick", (ctrl, row) => EditSelected())
    MainGui.OnEvent("Close", (*) => MainGui.Hide())

    if showIt
        MainGui.Show("w900 h500")
    else
        MainGui.Show("Hide")
    RefreshAppList()
    RefreshList()
}

ApplyTrayIcon() {
    iconPath := A_ScriptDir "\KeyMapper.ico"
    if FileExist(iconPath) {
        try TraySetIcon(iconPath, 1, true)
    }
}

BuildTray() {
    global MainGui
    A_IconTip := "KeyMapper - 键鼠映射"
    ApplyTrayIcon()
    A_TrayMenu.Delete()
    A_TrayMenu.Add("打开主窗口", (*) => MainGui.Show())
    A_TrayMenu.Add("重载配置", (*) => ReloadAll())
    A_TrayMenu.Add("退出", (*) => ExitApp())
    A_TrayMenu.Default := "打开主窗口"
}

RefreshAppList() {
    global AppList, AppNames, Rules, SelectedApp

    AppNames := ["*"]
    for _, r in Rules {
        app := Trim(r.App)
        if (app = "")
            app := "*"
        if !HasAppName(app)
            AppNames.Push(app)
    }
    if (SelectedApp != "" && !HasAppName(SelectedApp))
        AppNames.Push(SelectedApp)
    if (SelectedApp = "")
        SelectedApp := AppNames[1]

    AppList.Opt("-Redraw")
    AppList.Delete()
    for app in AppNames {
        count := 0
        for _, r in Rules {
            ra := Trim(r.App)
            if (ra = "")
                ra := "*"
            if (ra = app)
                count++
        }
        AppList.Add([(app = "*" ? "* 全局" : app) "  (" count ")"])
    }
    AppList.Opt("Redraw")

    idx := 1
    for i, app in AppNames {
        if (app = SelectedApp) {
            idx := i
            break
        }
    }
    AppList.Value := idx
}

HasAppName(app) {
    global AppNames
    for a in AppNames {
        if (StrLower(a) = StrLower(app))
            return true
    }
    return false
}

OnAppChange(*) {
    global AppList, AppNames, SelectedApp
    idx := AppList.Value
    if (idx >= 1 && idx <= AppNames.Length)
        SelectedApp := AppNames[idx]
    RefreshList()
    UpdateStatus()
}

AddRule(*) {
    global SelectedApp
    ShowRuleDialog(0, true, SelectedApp ? SelectedApp : "*")
}

NewApp(*) {
    global SelectedApp
    ib := InputBox("输入应用 exe 名，例如 maya.exe；全局填 *", "新增应用", "w380 h140", SelectedApp = "*" ? "" : SelectedApp)
    if (ib.Result != "OK")
        return
    app := Trim(ib.Value)
    if (app = "")
        return
    SelectedApp := app
    RefreshAppList()
    RefreshList()
    UpdateStatus()
}

RefreshList() {
    global RuleList, Rules, SelectedApp, DisplayRules

    DisplayRules := []
    RuleList.Opt("-Redraw")
    RuleList.Delete()
    for i, r in Rules {
        app := Trim(r.App)
        if (app = "")
            app := "*"
        if (app != SelectedApp)
            continue
        DisplayRules.Push(i)
        out := (r.Type = "Block") ? "(屏蔽)" : (r.Type = "Action") ? ActionLabel(r.To) : r.To
        RuleList.Add(, r.Enabled ? "✓" : "", r.From, out, TypeLabel(r.Type))
    }
    RuleList.Opt("Redraw")
}

TypeLabel(type) {
    switch type {
        case "Action": return "内置动作"
        case "Send": return "序列"
        case "SendText": return "文本"
        case "Run": return "运行"
        case "Block": return "屏蔽"
        default: return "映射"
    }
}

ActionLabel(name) {
    switch name {
        case "ToggleCaps": return "切换 CapsLock"
        case "UnrealMMB": return "Ctrl+左键+右键拖动"
        case "ExplorerPath": return "复制路径"
        case "ExplorerPaths": return "复制正斜杠路径"
        case "ExplorerName": return "复制文件名"
        case "ExplorerNavPane": return "显示/隐藏导航窗格"
        case "HoudiniUSD": return "复制 USD 节点名"
        default: return name
    }
}

UpdateStatus() {
    global StatusBar, Rules, HotkeyErrors, SelectedApp
    if IsObject(StatusBar) {
        if HotkeyErrors.Length
            StatusBar.SetText("规则 " Rules.Length " 条；" HotkeyErrors.Length " 条注册失败：" HotkeyErrors[1])
        else
            StatusBar.SetText("规则 " Rules.Length " 条；当前应用：" (SelectedApp = "*" ? "全局" : SelectedApp))
    }
}

GetSelectedRuleIndex() {
    global RuleList, DisplayRules
    row := RuleList.GetNext(0)
    if (!row || row > DisplayRules.Length)
        return 0
    return DisplayRules[row]
}

EditSelected(*) {
    global Rules
    i := GetSelectedRuleIndex()
    if !i {
        MsgBox("请先在右侧列表中选择一条规则。", "KeyMapper")
        return
    }
    ShowRuleDialog(i, true, Rules[i].App)
}

DeleteSelected(*) {
    global Rules
    i := GetSelectedRuleIndex()
    if !i {
        MsgBox("请先在右侧列表中选择一条规则。", "KeyMapper")
        return
    }
    if MsgBox("删除选中规则？", "KeyMapper", "YesNo") != "Yes"
        return
    Rules.RemoveAt(i)
    SaveConfig()
    BuildHotkeys()
    RefreshAppList()
    RefreshList()
    UpdateStatus()
}

ToggleSelected(*) {
    global Rules
    i := GetSelectedRuleIndex()
    if !i {
        MsgBox("请先在右侧列表中选择一条规则。", "KeyMapper")
        return
    }
    Rules[i].Enabled := !Rules[i].Enabled
    SaveConfig()
    BuildHotkeys()
    RefreshList()
    UpdateStatus()
}

ReloadAll(*) {
    global Rules, AppNames, StatusBar
    try {
        LoadConfig()
        BuildHotkeys()
        RefreshAppList()
        RefreshList()
        ApplyTrayIcon()
        UpdateStatus()
        if IsObject(StatusBar)
            StatusBar.SetText("已重载：" Rules.Length " 条规则 / " AppNames.Length " 个应用")
    } catch as e {
        MsgBox("重载失败：`n" e.Message "`n" e.File ":" e.Line, "KeyMapper")
    }
}

EditConfig(*) {
    global ConfigFile
    Run "notepad.exe " ConfigFile
}

; ============================================================
; 规则编辑对话框
; ============================================================

ShowRuleDialog(index := 0, showIt := true, appOverride := "*") {
    global MainGui, Rules

    title := index ? "编辑规则" : "添加规则"
    app := index ? Rules[index].App : appOverride
    if (app = "")
        app := "*"

    dlg := Gui("+Owner" MainGui.Hwnd, title)
    dlg.SetFont("s10", "Microsoft YaHei UI")

    dlg.Add("Text", "x14 y12 w520", "应用：" (app = "*" ? "* 全局" : app))
    dlg.Add("Text", "x14 y44 w520", "输入（AHK 写法：CapsLock、^c、!Left、XButton1、WheelUp）")
    fromEdit := dlg.Add("Edit", "x14 y66 w500", index ? Rules[index].From : "")

    dlg.Add("Text", "x14 y104 w520", "输出（按键/组合/鼠标键：RButton、^v、WheelDown；Send/SendText/Run 填内容）")
    toEdit := dlg.Add("Edit", "x14 y126 w500", index ? Rules[index].To : "")

    typeLabel := dlg.Add("Text", "x14 y164 w120", "类型")
    typeDD := dlg.Add("DropDownList", "x14 y186 w180", ["Remap", "Block", "SendText", "Send", "Action", "Run"])
    typeDD.Value := 1
    typeHint := dlg.Add("Text", "x14 y188 w180 cGray", "Remap（按键/鼠标映射）")

    advancedCB := dlg.Add("CheckBox", "x210 y164 w220", "高级类型（手动选择）")
    enabledCB := dlg.Add("CheckBox", "x210 y186 w100", "启用")
    enabledCB.Value := index ? (Rules[index].Enabled ? 1 : 0) : 1

    advancedCB.Value := 0
    if index {
        switch Rules[index].Type {
            case "Block": typeDD.Value := 2
            case "SendText": typeDD.Value := 3
            case "Send": typeDD.Value := 4
            case "Action": typeDD.Value := 5
            case "Run": typeDD.Value := 6
            default: typeDD.Value := 1
        }
        if (Rules[index].Type != "Remap")
            advancedCB.Value := 1
    }

    advancedCB.OnEvent("Click", (*) => UpdateTypeVisibility(advancedCB, typeDD, typeLabel, typeHint))
    UpdateTypeVisibility(advancedCB, typeDD, typeLabel, typeHint)

    dlg.Add("Text", "x14 y220 w500 cGray", "不勾选“高级类型”时固定为 Remap；需要文本、屏蔽、动作或运行才勾选。")

    dlg.Add("Button", "x330 y256 w80 h28", "保存").OnEvent("Click", (*) => SaveRuleDialog(dlg, index, app, fromEdit, toEdit, typeDD, advancedCB, enabledCB))
    dlg.Add("Button", "x420 y256 w80 h28", "取消").OnEvent("Click", (*) => dlg.Destroy())

    if showIt
        dlg.Show("w540 h310")
    else
        dlg.Destroy()
}

UpdateTypeVisibility(advancedCB, typeDD, typeLabel, typeHint) {
    showAdvanced := advancedCB.Value
    typeLabel.Visible := showAdvanced
    typeDD.Visible := showAdvanced
    typeHint.Visible := !showAdvanced
}

SaveRuleDialog(dlg, index, app, fromEdit, toEdit, typeDD, advancedCB, enabledCB, *) {
    global Rules

    app := Trim(app)
    if (app = "")
        app := "*"
    from := Trim(fromEdit.Value)
    to := Trim(toEdit.Value)
    type := advancedCB.Value ? typeDD.Text : "Remap"

    if (from = "") {
        MsgBox("输入不能为空。", "KeyMapper")
        return
    }
    if (type != "Block" && to = "") {
        MsgBox("当前类型需要填写输出。", "KeyMapper")
        return
    }
    if (type = "Block")
        to := ""

    ; 同应用同输入去重
    for i, r in Rules {
        if (i = index)
            continue
        if (r.Enabled && StrLower(r.App) = StrLower(app) && StrLower(r.From) = StrLower(from)) {
            MsgBox("同一应用下已存在输入 " from " 的规则。", "KeyMapper")
            return
        }
    }

    rule := {
        Enabled: enabledCB.Value ? true : false,
        App: app,
        From: from,
        To: to,
        Type: type
    }

    if index
        Rules[index] := rule
    else
        Rules.Push(rule)

    SaveConfig()
    BuildHotkeys()
    RefreshAppList()
    RefreshList()
    UpdateStatus()
    dlg.Destroy()
}

; ============================================================
; 开机自启
; ============================================================

ToggleStartup(*) {
    global StartupEnabled, StartupCheck
    StartupEnabled := StartupCheck.Value ? true : false
    if StartupEnabled
        InstallStartup()
    else
        RemoveStartup()
    SaveConfig()
    UpdateStatus()
}

InstallStartup() {
    cmd := A_IsCompiled ? Format('"{1}"', A_ScriptFullPath) : Format('"{1}" "{2}"', A_AhkPath, A_ScriptFullPath)
    RegWrite(cmd, "REG_SZ", "HKCU\Software\Microsoft\Windows\CurrentVersion\Run", "KeyMapper")
}

RemoveStartup() {
    try RegDelete("HKCU\Software\Microsoft\Windows\CurrentVersion\Run", "KeyMapper")
}

TakeOverOld(*) {
    global StartupEnabled, StartupCheck
    if MsgBox("将删除旧 wacom_key 的开机自启项，并让 KeyMapper 开机自启。`n`n请先退出正在运行的旧 wacom_key 脚本。继续？", "接管旧脚本", "YesNo") != "Yes"
        return

    try RegDelete("HKCU\Software\Microsoft\Windows\CurrentVersion\Run", "AutoHotkey-wacom_key")
    StartupEnabled := true
    StartupCheck.Value := 1
    InstallStartup()
    SaveConfig()
    UpdateStatus()
    MsgBox("已接管旧自启项。请退出旧 wacom_key 脚本后重启本工具。", "KeyMapper")
}

; ============================================================
; 旧 wacom_key 的动作型热键（映射类已迁到 KeyMapper.ini）
; ============================================================

#Include "%A_ScriptDir%\legacy_actions.ahk"
