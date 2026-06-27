#Requires AutoHotkey v2.0

#d:: {
    Critical("On")  ; 禁止其他热键/线程中断当前执行

    static toggled := false
    static minimizedList := []
    static skipClasses := Map(
        "Progman", 0,
        "WorkerW", 0,
        "Shell_TrayWnd", 0,
        "Shell_SecondaryTrayWnd", 0,
        "Windows.UI.Core.CoreWindow", 0,
        "InputIndicatorWindow", 0
    )

    if !toggled {
        minimizedList := []
        
        primaryMon := MonitorGetPrimary()
        MonitorGetWorkArea(primaryMon, &Left, &Top, &Right, &Bottom)
        
        ids := WinGetList(,, "Program Manager")
        
        for this_id in ids {
            try {
                ; 1) 类名黑名单过滤（最快：简单字符串查询）
                if skipClasses.Has(WinGetClass(this_id))
                    continue

                ; 2) 最小化状态检查（次快：仅读 GWL_STYLE 位，不发消息）
                if (WinGetMinMax(this_id) == -1)
                    continue

                ; 3) 标题检查（较慢：需通过 WM_GETTEXT 获取窗口文本）
                if (WinGetTitle(this_id) == "")
                    continue

                ; 4) 坐标过滤（最慢：GetWindowRect DllCall，放在最后）
                WinGetPos(&X, &Y, &W, &H, this_id)

                centerX := X + (W >> 1)
                centerY := Y + (H >> 1)

                if (centerX >= Left && centerX <= Right && centerY >= Top && centerY <= Bottom) {
                    WinMinimize(this_id)
                    minimizedList.Push(this_id)
                }
            } catch
                continue   ; 窗口在检查过程中被销毁，安全跳过
        }
        
        if (minimizedList.Length > 0)
            toggled := true
    } else {
        for this_id in minimizedList {
            try if WinExist(this_id)
                WinRestore(this_id)
        }
        minimizedList := []   ; 释放引用
        toggled := false
    }
}