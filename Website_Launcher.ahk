#Requires AutoHotkey v2.0
#SingleInstance Force

; Match screen coordinates used by Gui context menus (fixes menu offset on scaled displays).
try DllCall("SetProcessDpiAwarenessContext", "Int", -4, "Int")

; Modular includes (same folder) — order matters
#Include "FindBar.ahk"
#Include "IniUtf8.ahk"
#Include "LauncherStorage.ahk"
#Include "ImagePreview.ahk"
#Include "Comments.ahk"
#Include "BrowserLauncher.ahk"
#Include "Help.ahk"
#Include "HotkeyConfigurator.ahk"
#Include "SearchExplorer.ahk"
#Include "WebsiteConfigurator.ahk"
#Include "Descriptions.ahk"
#Include "WL_TrayMenu.ahk"


; ✅ Prepare startup shortcut variables
global scriptNameNoExt, startupShortcut

Launcher_IsStartupLaunch() {
    for , arg in A_Args {
        argLow := StrLower(Trim(arg))
        if (argLow = "/startup" || argLow = "-startup" || argLow = "--startup")
            return true
    }
    return false
}

global launcherStartupLaunch := Launcher_IsStartupLaunch()
; Jab tak false: stray ShowGUI() calls (race, tray, hooks) main window na kholein.
global launcherUiBootComplete := false

SplitPath(A_ScriptFullPath, , , , &scriptNameNoExt)
startupShortcut := A_Startup "\" scriptNameNoExt ".lnk"

; ✅ Tray icon lagayen — agar file missing ho to default par fallback
try {
    TraySetIcon("sys.ico")
} catch {
    TraySetIcon()  ; fallback to default icon
}

if !launcherStartupLaunch
    TrayTip("⭐ Website Launcher", "Right-click tray icon for options")

; ✅ 2 second baad TrayTip band + icon dobara apply (skip balloon wait on silent startup)
if !launcherStartupLaunch
    SetTimer(ReapplyTrayIcon, -2000)

ReapplyTrayIcon() {
    TrayTip()  ; hide balloon
    try {
        TraySetIcon("sys.ico")
    } catch {
        TraySetIcon()
    }
}

; ✅ Now safe to setup tray menu
SetupTrayMenu()



; 🔗 Browsers list
global browsers := [
    {name: "Google Chrome Portable 32bit", path: "C:\Users\ataul\PortableApps\GoogleChromePortable\GoogleChromePortable.exe"},
    {name: "Google Chrome Portable 64bit", path: "C:\Users\ataul\PortableApps\GoogleChromePortable64\GoogleChromePortable.exe"},
    {name: "Microsoft Edge", path: "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"},
    {name: "Google Chrome", path: "C:\Program Files\Google\Chrome\Application\chrome.exe"},
    {name: "Brave", path: "C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe"},
    {name: "Firefox", path: "C:\Program Files\Mozilla Firefox\firefox.exe"},
    {name: "Opera", path: "C:\Program Files\Opera\opera.exe"},
    {name: "Tor", path: "C:\Users\ataul\Tracing\Tor Browser\Browser\firefox.exe"}
]

; --- 🧷 Tooltip System Setup (Used by both Main GUI & Search Explorer) ---
global ToolTipData := Map()  ; Store HWND → tooltip text

global guiMenuOpen := false
global scriptNameNoExt := ""
global startupShortcut := ""
SplitPath(A_ScriptFullPath, , , , &scriptNameNoExt)
startupShortcut := A_Startup "\" scriptNameNoExt ".lnk"




OnMessage(0x200, WM_MOUSEMOVE)
OnMessage(0x0003, WM_MOVE_SyncPanel)

WM_MOUSEMOVE(wParam, lParam, msg, hwnd) {
    static lastHwnd := 0
    local x := 0, y := 0, winId := 0, ctrlHwnd := 0
    global guiMenuOpen, myGui, imageMenuPopupGui

    MouseGetPos(&x, &y, &winId, &ctrlHwnd, 2)

    ; ✅ Agar mouse myGui par nahi — tooltip band karo
    if (winId != myGui.Hwnd) {
        ToolTip()
        SetTimer(ShowDelayedToolTip, 0)
        lastHwnd := 0
        return
    }

    ; ✅ Menu open ho to tooltip band karo
    if guiMenuOpen {
        ToolTip()
        SetTimer(ShowDelayedToolTip, 0)
        lastHwnd := 0
        return
    }

    if (ctrlHwnd != lastHwnd) {
        lastHwnd := ctrlHwnd
        ToolTip()
        SetTimer(ShowDelayedToolTip, 0)

        ; ✅ Site label tooltip (existing)
        if (ToolTipData.Has(ctrlHwnd)) {
            SetTimer(ShowDelayedToolTip, -1000)
            return
        }

        ; ✅ Tab description tooltip — sirf selected tab par
        if (GetTabDescTooltip(ctrlHwnd) != "") {
            SetTimer(ShowDelayedToolTip, -1000)
            return
        }

        ; ✅ Page description tooltip — sirf selected page par
        if (GetPageDescTooltip(ctrlHwnd) != "")
            SetTimer(ShowDelayedToolTip, -1000)
    }
}

ShowDelayedToolTip() {
    global guiMenuOpen

    ; ✅ Agar menu open ho to tooltip bilkul mat dikhaao
    if guiMenuOpen
        return

    local x := 0, y := 0, winId := 0, ctrlHwnd := 0
    MouseGetPos(&x, &y, &winId, &ctrlHwnd, 2)

    ; ✅ Site label tooltip (existing)
    if (ToolTipData.Has(ctrlHwnd)) {
        ToolTip(ToolTipData[ctrlHwnd])
        return
    }

    ; ✅ Tab description tooltip — sirf selected tab par
    tabTip := GetTabDescTooltip(ctrlHwnd)
    if (tabTip != "") {
        ToolTip(tabTip)
        return
    }

    ; ✅ Page description tooltip — sirf selected page par
    pageTip := GetPageDescTooltip(ctrlHwnd)
    if (pageTip != "")
        ToolTip(pageTip)
}

global lastSavedTerm := ""
global notepadPath := "C:\Program Files\Notepad++\notepad++.exe"

; --- Search Panel Sync Handler ---
WM_MOVE_SyncPanel(wParam, lParam, msg, hwnd) {
    global myGui, searchPanelGui, searchPanelVisible
    if (hwnd != myGui.Hwnd || !searchPanelVisible || !IsObject(searchPanelGui))
        return
    SyncPanelPosition()
}

; 🧠 Stores full site objects per tab
global tabSites := Map()



global hotkeyKeyMap := Map("Alt", "SC038", "Ctrl", "SC01D", "Shift", "SC02A", "Win", "SC05B")






; 🎨 Main GUI creation
global myGui := Gui("", "Website Launcher")
global guiIsVisible := false
global guiReady := false
global guiShowPending := false
myGui.Opt("-ToolWindow -MaximizeBox")
myGui.OnEvent("Close", LauncherGui_OnClose)
myGui.MarginX := 20
myGui.MarginY := 20
myGui.BackColor := "0x090A0F"
myGui.SetFont("s14", "Segoe UI")



; ☰ Panel toggle button (top-left corner — opens/closes integrated Search Explorer panel)
global panelToggleBtn := myGui.Add("Text", "x10 y12 w30 h28 +Border +Background0x1A2744 +c0x4FC3F7 +Center", "☰")
panelToggleBtn.SetFont("s14", "Segoe UI")
panelToggleBtn.OnEvent("Click", ToggleSearchPanel)

; 🖼️ GUI header (clickable)
global headerText := myGui.Add("Text", "x300 y10 w220 h35 +Border +Background0x101010 +cGray +Center", "⚡ Website Launcher ⚡")
headerText.OnEvent("Click", (*) => ShowAbout())  ; ⚡ Click to open About popup

SetTimer(ShowTooltipForButtons, 100)

ShowTooltipForButtons() {
    global myGui, TabCommentsBtn, exportBtn, hotkeyBtn, searchExplorerBtn, configBtn, helpBtn, panelToggleBtn, guiMenuOpen
    static tipShown := false
    static currentTip := ""

    ; ✅ Menu open ho to kuch mat karo
    if guiMenuOpen {
        if tipShown {
            ToolTip()
            tipShown := false
            currentTip := ""
        }
        return
    }

    if WinActive("ahk_id " myGui.Hwnd) {
        MouseGetPos , , , &ctrlClassNN
        try ctrlHwnd := ControlGetHwnd(ctrlClassNN, "ahk_id " myGui.Hwnd)
        catch {
            if tipShown {
                ToolTip()
                tipShown := false
                currentTip := ""
            }
            return
        }

        tipMap := Map(
            panelToggleBtn.hwnd,     "Toggle Search Panel (Integrated)",
            TabCommentsBtn.hwnd,     "Edit Tab Comments",
            exportBtn.hwnd,          "Export All Tab Comments to a File",
            hotkeyBtn.hwnd,          "Edit Global Hotkeys",
            searchExplorerBtn.hwnd,  "Search Explorer (Search in Depth)",
            configBtn.hwnd,          "Website Configurator",
            helpBtn.hwnd,            "Open Help"
        )

        if tipMap.Has(ctrlHwnd) {
            tip := tipMap[ctrlHwnd]
            if (!tipShown || tip != currentTip) {
                ToolTip(tip)
                tipShown := true
                currentTip := tip
            }
        } else {
            if tipShown {
                ToolTip()
                tipShown := false
                currentTip := ""
            }
        }
    } else {
        if tipShown {
            ToolTip()
            tipShown := false
            currentTip := ""
        }
    }
}



global TabCommentsBtn := myGui.Add("Text", "x+40 y+-27 w30 h22 +Border +Background0x101010 +cSilver +Center", "💬")
TabCommentsBtn.SetFont("s10", "Segoe UI")
TabCommentsBtn.OnEvent("Click", (*) => GenerateEditHandler(GetLauncherLogicalTabName()))

global exportBtn := myGui.Add("Text", "x+10 w30 h22 +Border +Background0x101010 +cSilver +Center", "💾")
exportBtn.SetFont("s10", "Segoe UI")
exportBtn.OnEvent("Click", ExportPrompt)

global hotkeyBtn := myGui.Add("Text", "x+10 w30 h22 +Border +Background0x101010 +cSilver +Center", "⌨️")
hotkeyBtn.SetFont("s12", "Segoe UI")
hotkeyBtn.OnEvent("Click", ShowHotkeyEditor)

global searchExplorerBtn := myGui.Add("Text", "x+10 w30 h22 +Border +Background0x101010 +cSilver +Center", "🔍")
searchExplorerBtn.SetFont("s12", "Segoe UI")
searchExplorerBtn.OnEvent("Click", (*) => ShowSearchExplorer())

global configBtn := myGui.Add("Text", "x+10 w30 h22 +Border +Background0x101010 +cSilver +Center", "🛠️")
configBtn.SetFont("s12", "Segoe UI")
configBtn.OnEvent("Click", (*) => ShowSiteConfigurator())

global helpBtn := myGui.Add("Text", "x+10 w30 h22 +Border +Background0x101010 +cSilver +Center", "❓")
helpBtn.SetFont("s12", "Segoe UI")
helpBtn.OnEvent("Click", (*) => ShowHelp())



global activeAboutGui := ""

ShowAbout(*) {
    global activeAboutGui

    if IsObject(activeAboutGui)
        DestroyAboutGui()

    aboutGui := Gui("+Owner" . myGui.Hwnd . " -Caption +AlwaysOnTop +ToolWindow +Border", "About This Script")
    aboutGui.BackColor := "0x090A0F"
    aboutGui.MarginX := 32
    aboutGui.MarginY := 28
    activeAboutGui := aboutGui

    aboutGui.OnEvent("Escape", (*) => DestroyAboutGui())
    aboutGui.OnEvent("Close", (*) => DestroyAboutGui())

    aboutGui.SetFont("s20 bold", "Segoe UI")
    aboutGui.Add("Text", "w400 +Center +cWhite +BackgroundTrans", "Website Launcher v2.6.5")

    aboutGui.Add("Text", "y+20 xm w400 h2 +Background0x263238")

    aboutGui.SetFont("s12 norm", "Segoe UI")
    aboutGui.Add("Text", "y+22 w400 +Center +c0xECEFF1 +BackgroundTrans", "⚡ Developed by: Munim")

    aboutGui.SetFont("s11", "Segoe UI")
    aboutGui.Add("Text", "y+10 w400 +Center +c0x4FC3F7 +BackgroundTrans", "👋✍️ munimenglish@gmail.com")

    aboutGui.SetFont("s10 norm", "Segoe UI")
    aboutGui.Add("Text", "y+24 w400 +Center +c0x90A4AE +BackgroundTrans", "• Developed with assistance from")
    aboutGui.Add("Text", "y+6 w400 +Center +c0x78909C +BackgroundTrans", "  Artificial Intelligence")

    aboutGui.SetFont("s9", "Segoe UI")
    aboutGui.Add("Text", "y+26 w400 +Center +c0x455A64 +BackgroundTrans", "Click anywhere to close")

    OnMessage(0x201, AboutGuiLButtonDown)
    aboutGui.Show("AutoSize Center")
}

DestroyAboutGui() {
    global activeAboutGui
    OnMessage(0x201, AboutGuiLButtonDown, 0)
    if !IsObject(activeAboutGui)
        return
    gui := activeAboutGui
    activeAboutGui := ""
    try gui.Destroy()
}

AboutGuiLButtonDown(wParam, lParam, msg, hwnd) {
    global activeAboutGui
    if !IsObject(activeAboutGui)
        return
    aboutId := activeAboutGui.Hwnd
    root := DllCall("GetAncestor", "Ptr", hwnd, "UInt", 2, "Ptr")
    if (hwnd = aboutId || root = aboutId)
        DestroyAboutGui()
}






; ✅ Toast-style popup for warnings, preview info, or status messages
ShowToast(text) {
    toast := Gui("+ToolWindow +AlwaysOnTop -Caption", "Toast")
    toast.BackColor := "0x9E9E9E"
    toast.MarginX := 20
    toast.MarginY := 10
    toast.SetFont("s16", "Segoe UI")
    toast.Add("Text", "cBlack", text)
    toast.Show("AutoSize Center")
    SetTimer(() => toast.Destroy(), -2000)
}




; ✅ Dark title bar apply karein (Windows 10 1809+ / Windows 11)
ApplyDarkTitleBar(hwnd) {
    value := 1
    DllCall("dwmapi\DwmSetWindowAttribute",
        "Ptr",  hwnd,
        "UInt", 20,
        "Ptr*", &value,
        "UInt", 4)
    if (A_LastError != 0) {
        DllCall("dwmapi\DwmSetWindowAttribute",
            "Ptr",  hwnd,
            "UInt", 19,
            "Ptr*", &value,
            "UInt", 4)
    }
}

; 🔄 Reload-safe visibility toggling (waits until all tabs/sites are built)
LauncherGui_SetRedraw(enable) {
    global myGui
    if !IsObject(myGui) || !myGui.Hwnd
        return
    hwnd := myGui.Hwnd
    DllCall("SendMessage", "Ptr", hwnd, "UInt", 0x000B, "Ptr", enable, "Ptr", 0, "Ptr")
    if enable
        DllCall("RedrawWindow", "Ptr", hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0105, "Ptr", 0)
}

LauncherGui_PaintBackground() {
    global myGui
    hwnd := myGui.Hwnd
    if !hwnd
        return
    hdc := DllCall("GetDC", "Ptr", hwnd, "Ptr")
    if !hdc
        return
    rect := Buffer(16, 0)
    DllCall("GetClientRect", "Ptr", hwnd, "Ptr", rect)
    brush := DllCall("CreateSolidBrush", "UInt", 0x0F0A09, "Ptr")  ; BGR for BackColor 0x090A0F
    DllCall("FillRect", "Ptr", hdc, "Ptr", rect, "Ptr", brush)
    DllCall("DeleteObject", "Ptr", brush)
    DllCall("ReleaseDC", "Ptr", hwnd, "Ptr", hdc)
}

; fromUser: true = user ne tray / saved hotkey se explicitly maanga (startup queue ke liye).
ShowGUI(fromUser := false) {
    global myGui, guiIsVisible, guiReady, guiShowPending, launcherPage, currentLocalTab, launcherUiBootComplete
    if !launcherUiBootComplete {
        if fromUser
            guiShowPending := true
        return
    }
    if !guiReady {
        if fromUser
            guiShowPending := true
        return
    }
    guiShowPending := false

    if !WinExist("ahk_id " myGui.Hwnd) {
        ; ✅ Pehli baar: hidden banao, dark apply karo, phir show
        myGui.Show("Hide")
        ApplyDarkTitleBar(myGui.Hwnd)
        LauncherGui_SetRedraw(false)
        LauncherGui_PaintBackground()
        LauncherTab_UpdateSelBar(currentLocalTab)
        LauncherPage_UpdateSelBar(launcherPage)
        LauncherGui_SetRedraw(true)
        myGui.Show()
        guiIsVisible := true
        ShowPanelIfActive()
        return
    }

    if guiIsVisible
        return

    ; ✅ Hide ke baad dobara show: SetRedraw band karo, content taaza karo,
    ;    background paint karo, phir ek hi baar show karo
    LauncherGui_SetRedraw(false)
    LauncherRefreshPageContent(launcherPage)
    LauncherGui_PaintBackground()
    LauncherTab_UpdateSelBar(currentLocalTab)
    LauncherPage_UpdateSelBar(launcherPage)

    ; ✅ SWP_SHOWWINDOW | SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE
    ;    Yeh Windows ko white flash wala repaint cycle bypass karta hai
    DllCall("SetWindowPos", "Ptr", myGui.Hwnd, "Ptr", 0,
        "Int", 0, "Int", 0, "Int", 0, "Int", 0,
        "UInt", 0x0043)  ; SWP_SHOWWINDOW(0x40) | SWP_NOMOVE(0x02) | SWP_NOSIZE(0x01)

    guiIsVisible := true
    ShowPanelIfActive()
    LauncherGui_SetRedraw(true)
}

; --- Panel re-show helper (re-displays panel when main GUI becomes visible again) ---
ShowPanelIfActive() {
    global searchPanelGui, searchPanelVisible
    if (searchPanelVisible && IsObject(searchPanelGui)) {
        SyncPanelPosition()
        try searchPanelGui.Show("NoActivate")
    }
}

LauncherGui_SyncVisible() {
    global myGui, guiIsVisible
    guiIsVisible := IsObject(myGui) && WinExist("ahk_id " myGui.Hwnd)
        && DllCall("IsWindowVisible", "Ptr", myGui.Hwnd)
}

LauncherGui_OnClose(*) {
    HideLauncherGui()
}

HideLauncherGui() {
    global myGui, guiIsVisible, searchPanelGui, searchPanelVisible
    CloseAllImagePopups()
    ; Hide search panel along with main GUI (keep searchPanelVisible state)
    if (searchPanelVisible && IsObject(searchPanelGui))
        try searchPanelGui.Hide()
    if IsObject(myGui) && WinExist("ahk_id " myGui.Hwnd) {
        myGui.Hide()
        guiIsVisible := false
    }
}



MarkGuiReady() {
    global guiReady
    guiReady := true
    ; Do not call myGui.Show() here — even Show("Hide") creates the native window and
    ; flashes on screen for ~1s on first run. Window is created only in ShowGUI(true).
}



; 🧩 Menu item handlers
LaunchMainGui(*)      => ShowGUI(true)
LaunchSearch(*)       => ShowSearchExplorer()
LaunchHotkeys(*)      => ShowHotkeyEditor()
ShowAboutWindow(*)    => ShowAbout()
PauseScript(*)        => Pause -1
SuspendHotkeys(*)     => Suspend -1
ReloadScript(*)       => Reload()


#HotIf WinActive("About This Script")
Esc::WinClose("About This Script")
#HotIf



; 📐 Page + tab setup (custom tab labels; site panels toggled by visibility)
global launcherPage := 1
global currentLocalTab := 1
global pageBtns := []
global siteSlotCtrls := []
global pageLastTab := Map()

Loop LAUNCHER_PAGE_COUNT
    pageLastTab[A_Index] := 1

GetLauncherTabIndex() {
    global launcherPage, currentLocalTab, LAUNCHER_TABS_PER_PAGE
    return (launcherPage - 1) * LAUNCHER_TABS_PER_PAGE + currentLocalTab
}

LauncherTab_ShowPanel(localTab) {
    global siteSlotCtrls, LAUNCHER_TABS_PER_PAGE, currentLocalTab
    Loop LAUNCHER_TABS_PER_PAGE {
        t := A_Index
        Loop siteSlotCtrls[t].Length
            siteSlotCtrls[t][A_Index].Visible := (t = localTab)
    }
    currentLocalTab := localTab
}

LauncherTab_UpdateLocalLabels() {
    global tabBtns, LAUNCHER_TABS_PER_PAGE
    Loop LAUNCHER_TABS_PER_PAGE
        tabBtns[A_Index].Text := GetLocalTabLabel(A_Index)
}

LauncherTab_UpdateColors(selectedLocalTab) {
    global tabBtns, LAUNCHER_TABS_PER_PAGE
    Loop LAUNCHER_TABS_PER_PAGE
        tabBtns[A_Index].Opt(A_Index = selectedLocalTab ? "cWhite" : "cGray")
}

LauncherSwitchTab(localTab, *) {
    global currentLocalTab
    if (currentLocalTab = localTab)
        return
    LauncherTab_ShowPanel(localTab)
    LauncherTab_UpdateSelBar(localTab)
}

LauncherRefreshPageContent(pageNum) {
    global tabSites, siteSlotCtrls, LAUNCHER_TABS_PER_PAGE, ToolTipData
    Loop LAUNCHER_TABS_PER_PAGE {
        localTab := A_Index
        tabName := GetLogicalTabName(pageNum, localTab)
        sites := tabSites[tabName]
        Loop 10 {
            siteIdx := A_Index
            ctrl := siteSlotCtrls[localTab][siteIdx]
            ctrl.Text := (siteIdx <= sites.Length) ? sites[siteIdx].name : "empty"
            if (siteIdx <= sites.Length && sites[siteIdx].name != "")
                ToolTipData[ctrl.Hwnd] := sites[siteIdx].name
            else
                ToolTipData.Delete(ctrl.Hwnd)
        }
    }
    LauncherTab_UpdateLocalLabels()
}

LauncherSiteClick(localTab, siteIdx, *) {
    global tabSites, launcherPage
    tabName := GetLogicalTabName(launcherPage, localTab)
    sites := tabSites[tabName]
    if (siteIdx > sites.Length)
        return
    url := sites[siteIdx].url
    if (url != "")
        LaunchSiteWithBrowserChoice(url)
}

LauncherSiteContext(localTab, siteIdx, guiCtrl, item, isRightClick, menuX, menuY) {
    global tabSites, launcherPage, siteSlotCtrls
    tabName := GetLogicalTabName(launcherPage, localTab)
    site := tabSites[tabName][siteIdx]
    ctrl := siteSlotCtrls[localTab][siteIdx]
    ShowContextMenu(site, tabName, ctrl, siteIdx, menuX, menuY)
}

LauncherPage_UpdateSelBar(pageNum) {
    global pageBtns, pageSelBar, myGui, LAUNCHER_PAGE_COUNT
    pageBtn := pageBtns[pageNum]
    pageBtn.GetPos(&x, &y, &w, &h)
    barY := y + h - 4
    if (w < 8)
        return
    if !IsObject(pageSelBar) {
        pageSelBar := myGui.Add("Text", "w" w " h4 +BackgroundWhite -Border")
    } else {
        pageSelBar.Move(, , w, 4)
    }
    pageSelBar.Move(x, barY)
    pageSelBar.Visible := true
    Loop LAUNCHER_PAGE_COUNT
        pageBtns[A_Index].Opt(A_Index = pageNum ? "cWhite" : "cGray")
}

LauncherSwitchPage(pageNum, *) {
    global launcherPage, currentLocalTab, pageLastTab
    if (pageNum = launcherPage)
        return
    pageLastTab[launcherPage] := currentLocalTab
    launcherPage := pageNum
    LauncherGui_SetRedraw(false)
    LauncherRefreshPageContent(pageNum)
    LauncherTab_ShowPanel(pageLastTab[pageNum])
    LauncherTab_UpdateSelBar(pageLastTab[pageNum])
    LauncherPage_UpdateSelBar(pageNum)
    LauncherGui_SetRedraw(true)
}

pageBtnW := 75
myGui.SetFont("s12 bold", "Segoe UI")
myGui.Add("Text", "x18 y+-1")
Loop LAUNCHER_PAGE_COUNT {
    pageOpts := (A_Index = 1)
        ? "x20 w" pageBtnW " h30 +Center +BackgroundTrans cWhite"
        : "x+4 w" pageBtnW " h30 +Center +BackgroundTrans cGray"
    pageBtns.Push(myGui.Add("Text", pageOpts, "Page " A_Index))
    pageBtns[A_Index].OnEvent("Click", LauncherSwitchPage.Bind(A_Index))
    pageBtns[A_Index].OnEvent("ContextMenu", PageContextMenu)
}
global pageSelBar := ""

global tabBtns := []
tabBtnW := 75
myGui.SetFont("s12 bold", "Segoe UI")
myGui.Add("Text", "x25 y+-1")
Loop LAUNCHER_TABS_PER_PAGE {
    tabOpts := (A_Index = 1)
        ? "x20 w" tabBtnW " h30 +Center +BackgroundTrans cWhite"
        : "x+4 w" tabBtnW " h30 +Center +BackgroundTrans cGray"
    tabBtns.Push(myGui.Add("Text", tabOpts, "Tab " A_Index))
    tabBtns[A_Index].OnEvent("Click", LauncherSwitchTab.Bind(A_Index))
    tabBtns[A_Index].OnEvent("ContextMenu", TabContextMenu)
}
global tabSelBar := ""

LauncherTab_UpdateSelBar(selectedTab) {
    global tabSelBar, myGui, tabBtns
    if (selectedTab < 1 || selectedTab > tabBtns.Length)
        return
    tabBtn := tabBtns[selectedTab]
    tabBtn.GetPos(&x, &y, &w, &h)
    barY := y + h - 4
    if (w < 8)
        return
    if !IsObject(tabSelBar) {
        tabSelBar := myGui.Add("Text", "w" w " h4 +BackgroundWhite -Border")
    } else {
        tabSelBar.Move(, , w, 4)
    }
    tabSelBar.Move(x, barY)
    tabSelBar.Visible := true
    LauncherTab_UpdateColors(selectedTab)
}

EnsureWebsitesIniUtf8()
MigrateLauncherStorage()
global websitesIniPath := A_ScriptDir "\websites.ini"

GetParsedIni(websitesIniPath)
Loop tabNames.Length {
    tabName := tabNames[A_Index]
    tabSites[tabName] := LoadSitesFromIni(websitesIniPath, tabName)
}

myGui.SetFont("s16 bold", "Segoe UI")
Loop LAUNCHER_TABS_PER_PAGE {
    localTab := A_Index
    siteSlotCtrls.Push([])
    Loop 10 {
        siteIdx := A_Index
        if (localTab = 1) {
            txt := myGui.Add("Text", "x40 y+25 w760 h35 +Border +Background0x141B20 +cWhite +Center", "")
        } else {
            ref := siteSlotCtrls[1][siteIdx]
            ref.GetPos(&sx, &sy, &sw, &sh)
            txt := myGui.Add("Text", "x" sx " y" sy " w" sw " h" sh " +Border +Background0x141B20 +cWhite +Center Hidden", "")
        }
        txt.SetFont("s16 bold", "Segoe UI")
        siteSlotCtrls[localTab].Push(txt)
        txt.OnEvent("Click", LauncherSiteClick.Bind(localTab, siteIdx))
        txt.OnEvent("ContextMenu", LauncherSiteContext.Bind(localTab, siteIdx))
    }
}

LauncherTab_ShowPanel(1)
LauncherRefreshPageContent(1)
MarkGuiReady()



ShowContextMenu(site, tabName, control, siteIndex, menuX, menuY) {
    savePath := GetSiteImagePath(tabName, siteIndex)
    viewPath := ResolveSiteImagePath(tabName, siteIndex)
    hasImage := FileExist(viewPath)
    imageRows := ImageMenu_BuildRows(
        "Site: " site.name,
        viewPath,
        hasImage,
        SiteImageViewClick.Bind(viewPath, site.name),
        SiteImageSelectClick.Bind(savePath),
        RemoveSiteImage.Bind(viewPath, site.name))

    menuItems := [
        {
            label: "Edit Site Name",
            hoverKind: "action",
            click: (*) => EditSiteField(tabName, site, "name", control, siteIndex)
        },
        {
            label: "Edit Site URL",
            hoverKind: "action",
            click: (*) => EditSiteField(tabName, site, "url", control, siteIndex)
        },
        {
            label: "Comments",
            hoverKind: "action",
            click: (*) => ShowCommentEditor(tabName, site, siteIndex)
        }
    ]
    for row in imageRows
        menuItems.Push(row)
    ShowGuiActionMenu(menuItems, "", menuX, menuY)
}



OpenTabImage(tabName, *) {
    OpenAttachedImage(ResolveTabImagePath(tabName), GetTabDisplayLabelFromLogicalName(tabName))
}

RemoveTabImage(tabName, imagePath, *) {
    label := GetTabDisplayLabelFromLogicalName(tabName)
    if ConfirmAndRemoveAttachedImage(imagePath, label) {
        CleanupExtraTabImages(tabName)
        ShowToast("🗑️ Tab image removed.")
    }
}

SiteImageViewClick(viewPath, siteName, *) {
    OpenAttachedImage(viewPath, siteName)
}

SiteImageSelectClick(savePath, *) {
    path := FileSelect(1, , "Select Image File", "*.png;*.jpg;*.jpeg;*.bmp")
    if (path != "")
        FileCopy(path, savePath, true)
}

RemoveSiteImage(imagePath, siteName, *) {
    if ConfirmAndRemoveAttachedImage(imagePath, "Site: " siteName)
        ShowToast("🗑️ Site image removed.")
}



EditSiteField(tabName, site, field, control, siteIndex) {
    ; 🖼️ Create edit popup GUI
    editGui := Gui("+Owner" . myGui.Hwnd)
    editGui.Title := "Edit " field " (" GetTabDisplayLabelFromLogicalName(tabName) ")"
    editGui.Opt("+AlwaysOnTop +ToolWindow")
    editGui.MarginX := 20
    editGui.MarginY := 20
    editGui.BackColor := "0x0F111A"
    editGui.SetFont("s14", "Segoe UI")

    ; 📝 Fetch current value (name or URL)
    value := (field = "name") ? site.name : site.url
    editGui.Add("Text", "cWhite", "Edit site " field ":")
    input := editGui.Add("Edit", "w300 +Background0x1E1E1E +cWhite", value)

    ; 💾 Save changes → update memory, label, and INI
    editGui.Add("Button", "w80 h30", "Save").OnEvent("Click", (*) => (
    (field = "name")
        ? (site.name := input.Text, control.Text := site.name,
           ToolTipData[control.Hwnd] := site.name)  ; ✅ Tooltip foran update
        : (site.url := input.Text),
    SaveSingleSite(tabName, site, siteIndex),
    editGui.Destroy()
	))

    ; ❌ Cancel button → close without saving
    editGui.Add("Button", "x+10 w80 h30", "Cancel").OnEvent("Click", (*) => editGui.Destroy())

    editGui.Show()
}



#HotIf (WinActive("Edit name") or WinActive("Edit url"))
Esc::WinClose("A")
#HotIf



SaveSingleSite(section, site, index) {
    ; 🔐 Persist site name and URL to INI (UTF-8 — supports Urdu and all languages)
    filePath := A_ScriptDir "\websites.ini"
    WriteIniUtf8(filePath, section, "Site" index "_Name", site.name)
    WriteIniUtf8(filePath, section, "Site" index "_URL", site.url)
}


; 🧩 Selects image from local drive, saves to the tab's single image slot
SelectTabImage(tabName, *) {
    file := GetTabImagePath(tabName)
    path := FileSelect(1, , "Select Image", "*.png;*.jpg;*.jpeg;*.bmp")
    if (path != "") {
        FileCopy(path, file, true)
        CleanupExtraTabImages(tabName)
    }
}



; 🧩 Handles tab right-click — description editor + image menu with hover preview
TabContextMenu(guiCtrl, item, isRightClick, menuX, menuY) {
    global launcherPage, currentLocalTab, tabBtns

    tabName := GetLauncherLogicalTabName()
    display := GetTabDisplayLabelFromLogicalName(tabName)
    imagePath := ResolveTabImagePath(tabName)
    hasImage := FileExist(imagePath)
    imageRows := ImageMenu_BuildRows(
        display,
        imagePath,
        hasImage,
        OpenTabImage.Bind(tabName),
        SelectTabImage.Bind(tabName),
        RemoveTabImage.Bind(tabName, imagePath))

    ; ✅ Find which local tab was right-clicked
    clickedLocalTab := 0
    Loop tabBtns.Length {
        if (tabBtns[A_Index].Hwnd = guiCtrl.Hwnd) {
            clickedLocalTab := A_Index
            break
        }
    }

    menuItems := []

    ; ✅ "Add Description" sirf selected tab par dikhao
    if (clickedLocalTab = currentLocalTab) {
        descPath := GetTabDescriptionPath(launcherPage, currentLocalTab)
        menuItems.Push({
            label:     "Add Description for this Tab",
            hoverKind: "action",
            click:     (*) => ShowDescriptionEditor(display, descPath)
        })
    }

    for row in imageRows
        menuItems.Push(row)

    ShowGuiActionMenu(menuItems, "", menuX, menuY)
}



; 🧩 Styled warning when no image found
ShowImageWarning(title) {
    imageAlert := Gui("+Owner" . myGui.Hwnd, "Image Not Found")
    imageAlert.Opt("+AlwaysOnTop +ToolWindow")
    imageAlert.BackColor := "0x0F111A"
    imageAlert.SetFont("s10", "Segoe UI")
    imageAlert.Add("Text", "w300 cWhite", "⚠️ No image attached: " title)
    imageAlert.Add("Button", "y+10 w80 h25", "OK").OnEvent("Click", (*) => imageAlert.Destroy())
    imageAlert.Show()
}



; 🧩 Handles page right-click — description editor (sirf selected page par)
PageContextMenu(guiCtrl, item, isRightClick, menuX, menuY) {
    global launcherPage, pageBtns

    ; Which page was right-clicked?
    clickedPage := 0
    Loop pageBtns.Length {
        if (pageBtns[A_Index].Hwnd = guiCtrl.Hwnd) {
            clickedPage := A_Index
            break
        }
    }
    if !clickedPage
        return

    ; ✅ Sirf selected page par context menu dikhao
    if (clickedPage != launcherPage)
        return

    display  := "Page " clickedPage
    descPath := GetPageDescriptionPath(clickedPage)
    menuItems := [{
        label:     "Add Description for this Page",
        hoverKind: "action",
        click:     (*) => ShowDescriptionEditor(display, descPath)
    }]
    ShowGuiActionMenu(menuItems, "", menuX, menuY)
}










LauncherEscHandler(*) {
    if ImagePopupsAreOpen() {
        CloseAllImagePopups()
        return
    }
    LauncherGui_SyncVisible()
    global guiIsVisible
    if guiIsVisible
        HideLauncherGui()
}

#HotIf WinActive("Website Launcher")
Esc::LauncherEscHandler()
#HotIf

#HotIf ImagePopupsAreOpen()
Esc::CloseAllImagePopups()
#HotIf







Esc::LauncherEscHandler()




; 🧠 Invoke saved hotkey binding on script startup (after main GUI is ready + hidden).
LoadHotkeyFromIni()
launcherUiBootComplete := true
SetupTrayMenu()         ; create tray menu
HideLauncherGui()
try A_TrayMenu.Default := "⚡ Open Launcher"
if guiShowPending
    ShowGUI(true)
