# 主屏 Win+D

一个用于多显示器环境的 AutoHotkey v2 脚本：按下 <kbd>Win</kbd> + <kbd>D</kbd> 时，只最小化主显示器上的普通应用窗口，再次按下时恢复这些窗口。

Windows 原生 <kbd>Win</kbd> + <kbd>D</kbd> 会影响所有显示器上的窗口。如果你希望副屏上的参考资料、视频、监控面板或聊天窗口保持不动，这个脚本可以让 <kbd>Win</kbd> + <kbd>D</kbd> 更适合多屏使用。

## 功能特性

- 仅处理主显示器上的窗口。
- 再次按下 <kbd>Win</kbd> + <kbd>D</kbd> 可恢复上一次由脚本最小化的窗口。
- 显示桌面后若打开新窗口或用 <kbd>Alt</kbd> + <kbd>Tab</kbd> 切出窗口，再按 <kbd>Win</kbd> + <kbd>D</kbd> 会先将其最小化；没有可见窗口时才恢复。
- 自动跳过桌面、任务栏、系统外壳窗口、隐藏窗口、工具窗口和已最小化窗口。
- 默认保留置顶窗口，避免影响悬浮窗、播放器小窗等常驻界面。
- 对跨屏窗口做面积判断，避免只碰到主屏边缘的副屏窗口被误最小化。
- 基于 AutoHotkey v2，脚本轻量，无需安装额外依赖。

## 使用要求

- Windows
- [AutoHotkey v2.0](https://www.autohotkey.com/)

> 注意：本脚本使用 AutoHotkey v2 语法，不兼容 AutoHotkey v1。

## 快速开始

1. 安装 AutoHotkey v2。
2. 下载或克隆本仓库。
3. 双击运行 `win + d.ahk`。
4. 按 <kbd>Win</kbd> + <kbd>D</kbd>：
   - 第一次按下：最小化主屏上的普通应用窗口。
   - 如果主屏又出现了新窗口：再次按下会继续最小化这些窗口。
   - 主屏没有可见的普通应用窗口时：再次按下会恢复由脚本最小化的所有窗口。

脚本中包含：

```ahk
#Requires AutoHotkey v2.0
#SingleInstance Force

#d::TogglePrimaryDesktop()
```

因此重复启动脚本时，会自动替换旧实例，不会同时运行多个副本。

## 开机自启

如果希望脚本随 Windows 启动：

1. 按 <kbd>Win</kbd> + <kbd>R</kbd>。
2. 输入 `shell:startup` 并回车。
3. 将 `win + d.ahk` 的快捷方式放入打开的启动文件夹。

下次登录 Windows 后，脚本会自动运行。

## 自定义忽略窗口

脚本默认会跳过一批系统窗口类名，例如桌面、任务栏、托盘溢出窗口等。相关配置位于 `GetIgnoredClasses()`：

```ahk
GetIgnoredClasses() {
    static classes := Map(
        "Progman", true,
        "WorkerW", true,
        "Shell_TrayWnd", true,
        "Shell_SecondaryTrayWnd", true
    )

    return classes
}
```

如果某个应用窗口仍然不应该被最小化，可以在 `GetIgnoredProcesses()` 中添加进程名。进程名需要使用小写：

```ahk
GetIgnoredProcesses() {
    static processes := Map(
        "your-floating-app.exe", true
    )
    return processes
}
```

## 行为说明

脚本会枚举当前窗口，并只最小化满足以下条件的窗口：

- 窗口可见；
- 不是子窗口或禁用窗口；
- 不是工具窗口或不可激活窗口；
- 不是 DWM cloaked 隐藏窗口；
- 不在忽略类名或忽略进程列表中；
- 窗口主要位于主显示器上。

对跨屏窗口，脚本会计算窗口与各显示器的重叠面积。只有当窗口最大重叠区域在主屏，且主屏覆盖面积不少于窗口面积的 45% 时，才会被最小化。

## 常见问题

### 为什么有些窗口不会被最小化？

脚本会主动跳过系统窗口、隐藏窗口、工具窗口、置顶窗口和已经最小化的窗口。这是为了避免影响任务栏、桌面、悬浮窗、小工具或系统组件。

### 为什么副屏窗口偶尔也会被处理？

如果一个窗口大部分区域位于主屏，脚本会认为它属于主屏窗口。你可以移动窗口位置，或将对应进程加入 `GetIgnoredProcesses()`。

### 如何退出脚本？

在系统托盘中找到 AutoHotkey 图标，右键选择退出即可。
