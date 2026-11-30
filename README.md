# KeyMapper 键鼠映射工具（v4）

基于 AutoHotkey v2 的键鼠映射工具，按“应用”分组管理规则：一个应用下可以放多条映射，不再一行一个应用。

## 功能

- 按键替换、组合键、屏蔽
- 鼠标 5 键（左/右/中/X1/X2）与垂直/水平滚轮映射
- 按前台 exe 进程生效，`*` 表示全局
- 左侧应用列表，右侧显示该应用的全部规则
- 图形界面新增应用、增删改规则、启用/禁用、重载配置
- 开机自启
- 完整迁移旧 `wacom_key.ahk` 的动作型功能
- 迁移旧 `game.ahk` 的 SC2 连点、按住连击、快速退出功能

## 文件

- `KeyMapper.ahk`：主程序
- `legacy_actions.ahk`：旧脚本的动作函数（不再单独注册热键）
- `KeyMapper.ini`：规则配置，`Version=4`
- `KeyMapper.ico`：托盘图标；替换成自己的 `.ico` 后重启即可
- `README.md`：本说明
- `selftest.txt`：自检报告

## 界面

左侧是应用列表，括号里是该应用的规则条数：

- `* 全局`
- `maya.exe`
- `UnrealEditor.exe`
- `rizomuv.exe`
- `clarisse.exe`
- `explorer.exe`
- `houdinifx.exe`
- `DeepSeek Harness.exe`
- `SC2_x64.exe`

右侧只显示当前选中应用的规则。选中应用后点“添加规则”，新规则自动归到这个应用；点“新增应用”可以先建一个空应用，再往里加多条规则。

托盘图标默认读同目录的 `KeyMapper.ico`。想换图标，直接用自己的 `.ico` 覆盖它，然后重启 KeyMapper（或托盘右键“重载配置”）。

## 快速开始

1. 退出正在运行的旧 `wacom_key.ahk`（托盘右键 Exit）。
2. 双击 `KeyMapper.ahk` 运行。
3. 在左侧选应用，在右侧增删改规则。
4. 关闭窗口只会隐藏到托盘，热键继续生效；要真正退出，右键托盘图标选“退出”。
5. 验收后勾选“开机自启”，或点“接管旧脚本”删除旧自启项。

> 不要和旧 `wacom_key.ahk` 同时运行，两者会抢同一批热键。

## 规则写法

输入/输出使用 AHK 热键写法：

| 场景 | 输入 | 输出 | 类型 |
|---|---|---|---|
| CapsLock 改成右键 | `*CapsLock` | `RButton` | `Remap` |
| 侧键 X1 改成复制 | `XButton1` | `^c` | `Remap` |
| 中键改成回车 | `MButton` | `{Enter}` | `Remap` |
| Alt+左键改成滚轮下 | `!Left` | `WheelDown` | `Remap` |
| 屏蔽 Win 键 | `LWin` | 留空 | `Block` |
| 发一段固定文本 | `F2` | `你好` | `SendText` |
| 发组合键/鼠标序列 | `#w` | `{RButton}Wireframe{Return}` | `Send` |
| 运行一个旧脚本动作 | `#CapsLock` | `ToggleCaps` | `Action` |
| 打开一个路径 | `F3` | `notepad.exe` | `Run` |

支持的鼠标名：`LButton`、`RButton`、`MButton`、`XButton1`、`XButton2`、`WheelUp`、`WheelDown`、`WheelLeft`、`WheelRight`。

`*CapsLock` 前面的 `*` 是通配修饰符：按住 Shift/Ctrl/Alt 再按 CapsLock 也会触发右键映射，不会退回系统原生的“切换大小写”。`#CapsLock` 仍保留为 Win+CapsLock 切换大小写。按住 CapsLock 时保持右键按下，不会因为键盘自动重复而连续触发右键。

## 类型

规则编辑窗口默认不显示类型下拉框，新规则固定为 `Remap`，避免误选 `Block`/`Send` 之类导致键盘异常。需要文本、屏蔽、动作或运行时，勾选“高级类型（手动选择）”再选。

- `Remap`：按键/鼠标替换。输出是鼠标键时会按“按下/抬起”成对发送，可以按住拖动；键盘自动重复的多次 Down 会被过滤，按住只保持按下，不会连点。输出是单个特殊键（如 `F14`、`Insert`）时会自动补成 `{F14}`、`{Insert}`；写 `^v` 这类组合键保持原样。
- `Block`：屏蔽输入。
- `SendText`：原样发送一段文本，不解释 `{Enter}` 这类热键语法。
- `Send`：按 AHK 的 `Send` 语法发送，可包含 `{RButton}`、`{Enter}`、`{Text}` 等。
- `Action`：调用 `legacy_actions.ahk` 里的内置动作，输出填动作名。
- `Run`：运行命令或打开路径。

## 内置动作

| 动作名 | 作用 |
|---|---|
| `ToggleCaps` | 切换 CapsLock 状态 |
| `UnrealMMB` | Unreal 里 Ctrl+中键拖动 = Ctrl+左键+右键 |
| `ExplorerPath` | 复制资源管理器选中项路径 |
| `ExplorerPaths` | 复制正斜杠路径 |
| `ExplorerName` | 复制选中项文件名 |
| `ExplorerNavPane` | 显示/隐藏资源管理器导航窗格 |
| `HoudiniUSD` | 复制 Houdini 选中节点 USD 名 |
| `SC2Exit` | SC2 中 Space+Esc：发 F12、等待、最小化窗口 |
| `SC2Click10:q` | SC2 中 Space+Q：连发 10 次 Q，并补 3 次 Space 抬起 |
| `SC2Hold:q` | SC2 中按住 Q 且左键按下时：按住 Q 并每 100ms 点击一次 |

## 对标 wacom_key.ahk

| 旧功能 | KeyMapper 实现 |
|---|---|
| 全局 CapsLock → 右键 | 全局规则 `*CapsLock → RButton` |
| Win+CapsLock 切换大小写 | 全局 `Action: ToggleCaps` |
| Maya / Unreal / RizomUV 的 Alt+左/右键滚轮 | 每个应用两条 `Remap` 规则 |
| Unreal Ctrl+中键拖动 | Unreal `Action: UnrealMMB` |
| Clarisse F1 → Insert | Clarisse `f1 → {Insert}` |
| Clarisse `#w/#s/#e/#r/#d` 视图菜单 | Clarisse 五条 `Send` 序列 |
| Explorer 复制路径 / 正斜杠 / 文件名 | Explorer 三个 `Action` |
| Explorer `#s` 导航窗格 | Explorer `Action: ExplorerNavPane` |
| Houdini 复制 USD 节点名 | Houdini `Action: HoudiniUSD` |
| DeepSeek `^+/` 输入 `/plan` | DeepSeek `Send` 序列 |
| DeepSeek `^!/` 输入提示语 | DeepSeek `SendText` |

旧脚本里被注释掉的 `Space & 1/2` 连续滚动、`#2` 双击、`#x` 删除等没有启用，也未迁移。

## 对标 game.ahk

| 旧功能 | KeyMapper 实现 |
|---|---|
| SC2 `Space & Esc` 快速退出 | SC2 应用规则 `~space & Esc → Action: SC2Exit` |
| SC2 `Space & Q/W/E/R/T/A/S/D/F/G/Z/X/C/V/B` 连点 10 次 | SC2 15 条 `Action: SC2Click10:q` 等 |
| SC2 `~Q/W/E/R/T/A/S/D/F/G/Z/X/C/V/B` 按住连击 | SC2 15 条 `Action: SC2Hold:q` 等 |

连击只在 `SC2_x64.exe` 前台时生效，不会影响其他程序。

## 默认规则

共 53 条，按应用分组：

- `*`：`*CapsLock → RButton`；`#CapsLock → 切换 CapsLock`
- `maya.exe`：Alt+左/右 → 滚轮下/上
- `UnrealEditor.exe`：Alt+左/右 → 滚轮下/上；Ctrl+中键拖动
- `rizomuv.exe`：Alt+左/右 → 滚轮下/上
- `clarisse.exe`：F1、#w、#s、#e、#r、#d
- `explorer.exe`：复制路径、正斜杠路径、文件名、导航窗格
- `houdinifx.exe`：复制 USD 节点名
- `DeepSeek Harness.exe`：`/plan`、确认提示语
- `SC2_x64.exe`：Space+Esc 快速退出；Space+15 个按键连点 10 次；15 个按键按住连击

## 限制

- 登录界面、UAC 安全桌面不生效。
- 目标程序以管理员运行时，KeyMapper 也要以管理员运行。
- 部分游戏用 Raw Input/反作弊，会绕过软件映射。
- 超过 5 键的鼠标额外键通常走厂商私有 HID，AHK 看不到，需要厂商驱动先映射成标准键。
- 按 exe 是“前台窗口”判断，不是鼠标悬停窗口。
- 高分辨率滚轮可能一次滚动触发多次，必要时在驱动里降低回报率。

## 已验证

- `/validate` 语法检查通过。
- `--selftest`：GUI、规则对话框、53 条规则、9 个应用分组、分组行数、5 键+四向滚轮热键、发送目标规范化全部通过，`group_errors=0`、`hotkey_errors=0`。
- 中文输出检查：DeepSeek `^!/` 的 `SendText` 内容在配置和右侧列表中均为“等确认反馈再开工”。
- 隔离端到端：注入 F13，KeyMapper 命中规则并发出 F14，探针成功收到。
- 旧版 7 条配置可自动迁移到 22 条；配置改为 UTF-8 文本解析，修复了 BOM 和中文乱码问题。
- 旧版 22 条配置会自动补齐 `game.ahk` 的 31 条 SC2 规则，升级为 53 条。
- v4 会把旧配置里的 `CapsLock → RButton` 自动改成 `*CapsLock → RButton`，修复 Shift+CapsLock 被系统抢去切换大小写的问题。

## 自检

```powershell
& "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" "E:\XC_Tools\App\appTools\KeyMapper\KeyMapper.ahk" --selftest
```

会生成 `selftest.txt`，包含规则数、应用分组检查和热键注册错误。
