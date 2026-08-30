#Requires AutoHotkey v2.0
#SingleInstance Force

; 窗口筛选会连续调用多个 WinGet* 函数。0 会在每次调用后执行 Sleep(0)，
; 窗口较多时会因反复让出时间片产生可感知延迟；-1 可取消这层隐式等待。
SetWinDelay(-1)

#d::TogglePrimaryDesktop()

TogglePrimaryDesktop() {
    Critical("On")

    static toggled := false
    static minimizedList := []
    static restoreFrontHwnd := 0

    currentFrontHwnd := 0
    newlyMinimized := MinimizePrimaryWindows(&currentFrontHwnd)

    ; 显示桌面后可能又打开了新窗口，或通过 Alt+Tab 切出了已最小化窗口。
    ; 此时应继续隐藏可见窗口，而不是立即恢复上一批窗口。
    if (newlyMinimized.Length > 0) {
        AppendUniqueWindows(minimizedList, newlyMinimized)
        if currentFrontHwnd
            restoreFrontHwnd := currentFrontHwnd
        toggled := true
        return
    }

    if !toggled
        return

    RestoreWindows(minimizedList, restoreFrontHwnd)
    minimizedList := []
    restoreFrontHwnd := 0
    toggled := false
}

AppendUniqueWindows(target, source) {
    existing := Map()
    for hwnd in target
        existing[hwnd] := true

    for hwnd in source {
        if existing.Has(hwnd)
            continue

        target.Push(hwnd)
        existing[hwnd] := true
    }
}

MinimizePrimaryWindows(&restoreFrontHwnd) {
    monitorInfo := GetMonitorInfo()
    minimized := []
    activeHwnd := WinExist("A")
    restoreFrontHwnd := 0

    for hwnd in WinGetList() {
        try {
            if !ShouldMinimizeWindow(hwnd, monitorInfo)
                continue

            if (restoreFrontHwnd == 0 || hwnd == activeHwnd)
                restoreFrontHwnd := hwnd

            WinMinimize("ahk_id " hwnd)
            minimized.Push(hwnd)
        } catch {
            ; 窗口可能在枚举过程中关闭，安全跳过。
            continue
        }
    }

    return minimized
}

RestoreWindows(windows, restoreFrontHwnd := 0) {
    ; 逆序恢复，尽量保留按下 Win+D 前的窗口层级。
    Loop windows.Length {
        hwnd := windows[windows.Length - A_Index + 1]
        winTitle := "ahk_id " hwnd

        try {
            if (WinExist(winTitle) && WinGetMinMax(winTitle) == -1)
                WinRestore(winTitle)
        } catch {
            continue
        }
    }

    ActivateRestoredWindow(restoreFrontHwnd)
}

ActivateRestoredWindow(hwnd) {
    if !hwnd
        return

    winTitle := "ahk_id " hwnd
    try {
        if (WinExist(winTitle) && WinGetMinMax(winTitle) != -1)
            WinActivate(winTitle)
    } catch {
        ; 目标窗口可能已关闭或拒绝激活，恢复流程不因此失败。
    }
}

ShouldMinimizeWindow(hwnd, monitorInfo) {
    winTitle := "ahk_id " hwnd

    if !IsOrdinaryAppWindow(hwnd, winTitle)
        return false

    ignoredProcesses := GetIgnoredProcesses()
    if (ignoredProcesses.Count > 0) {
        processName := StrLower(WinGetProcessName(winTitle))
        if ignoredProcesses.Has(processName)
            return false
    }

    return WindowBelongsToPrimaryMonitor(winTitle, monitorInfo)
}

IsOrdinaryAppWindow(hwnd, winTitle) {
    static WS_CHILD := 0x40000000
    static WS_DISABLED := 0x08000000
    static WS_EX_NOACTIVATE := 0x08000000
    static WS_EX_TOOLWINDOW := 0x00000080
    static WS_EX_TOPMOST := 0x00000008
    static GA_ROOT := 2
    static keepTopmostWindows := true

    if !DllCall("IsWindowVisible", "ptr", hwnd, "int")
        return false

    if (DllCall("GetAncestor", "ptr", hwnd, "uint", GA_ROOT, "ptr") != hwnd)
        return false

    if (WinGetMinMax(winTitle) == -1)
        return false

    if (Trim(WinGetTitle(winTitle)) == "")
        return false

    if GetIgnoredClasses().Has(WinGetClass(winTitle))
        return false

    style := WinGetStyle(winTitle)
    if (style & WS_CHILD) || (style & WS_DISABLED)
        return false

    exStyle := WinGetExStyle(winTitle)
    if (exStyle & WS_EX_TOOLWINDOW) || (exStyle & WS_EX_NOACTIVATE)
        return false

    if (keepTopmostWindows && (exStyle & WS_EX_TOPMOST))
        return false

    return !IsDwmCloaked(hwnd)
}

WindowBelongsToPrimaryMonitor(winTitle, monitorInfo) {
    WinGetPos(&x, &y, &w, &h, winTitle)
    if (w <= 0 || h <= 0)
        return false

    windowRect := {left: x, top: y, right: x + w, bottom: y + h}
    windowArea := w * h
    primaryArea := 0
    largestArea := 0
    largestMonitor := 0

    for monitor in monitorInfo.monitors {
        area := RectOverlapArea(windowRect, monitor)
        if (monitor.index == monitorInfo.primaryIndex)
            primaryArea := area

        if (area > largestArea) {
            largestArea := area
            largestMonitor := monitor.index
        }
    }

    ; 避免把大部分在副屏、只蹭到主屏边缘的窗口最小化。
    return (largestMonitor == monitorInfo.primaryIndex && primaryArea >= windowArea * 0.45)
}

RectOverlapArea(a, b) {
    left := Max(a.left, b.left)
    top := Max(a.top, b.top)
    right := Min(a.right, b.right)
    bottom := Min(a.bottom, b.bottom)

    if (right <= left || bottom <= top)
        return 0

    return (right - left) * (bottom - top)
}

GetMonitorInfo() {
    primaryIndex := MonitorGetPrimary()
    monitors := []

    Loop MonitorGetCount() {
        MonitorGet(A_Index, &left, &top, &right, &bottom)
        monitors.Push({
            index: A_Index,
            left: left,
            top: top,
            right: right,
            bottom: bottom
        })
    }

    return {primaryIndex: primaryIndex, monitors: monitors}
}

GetIgnoredClasses() {
    static classes := Map(
        "Progman", true,
        "WorkerW", true,
        "Shell_TrayWnd", true,
        "Shell_SecondaryTrayWnd", true,
        "Windows.UI.Core.CoreWindow", true,
        "InputIndicatorWindow", true,
        "NotifyIconOverflowWindow", true,
        "DV2ControlHost", true
    )

    return classes
}

GetIgnoredProcesses() {
    ; 如果某个悬浮窗不是置顶/工具窗，把进程名小写后加到这里。
    ; 例：static processes := Map("your-floating-app.exe", true)
    static processes := Map()
    return processes
}

IsDwmCloaked(hwnd) {
    static DWMWA_CLOAKED := 14

    cloaked := 0
    result := DllCall(
        "dwmapi\DwmGetWindowAttribute",
        "ptr", hwnd,
        "uint", DWMWA_CLOAKED,
        "int*", &cloaked,
        "uint", 4,
        "int"
    )

    return (result == 0 && cloaked != 0)
}
