# VILauncher-CN

VILauncher 的轻量级简体中文运行时汉化工具。非官方项目。

[English](README.en.md) · [下载 ZIP](https://github.com/ALittleLov/VILauncher-CN/archive/refs/heads/main.zip) · [原版 VILauncher](https://github.com/dazacode/vilauncher)

## 使用方法

1. 从原版项目下载并安装 VILauncher，关闭所有正在运行的 VILauncher 窗口。
2. 下载本仓库 ZIP 并完整解压。
3. 普通权限双击 `launch.cmd`（不要以管理员身份运行），选择官方 `VILauncher.exe`，不是安装程序。也可以将汉化工具文件与便携版 EXE 放在同一目录。
4. 保留命令窗口，直到关闭启动器。出现 Translation connected 后即可使用。
5. 官方更新照常进行。更新重启或页面完全重载后，如果恢复英文，关闭启动器再运行 `launch.cmd`。

恢复英文：关闭 VILauncher，直接运行原版 EXE 即可。无需卸载汉化工具。

## 特点

- 不修改原版 EXE、更新地址、配置、存档或注册表。
- 不需要重新编译、额外运行库、联网翻译或 AI API。使用 Windows 自带 PowerShell 5.1 及原版所需的 WebView2。
- 254 条简体中文词条，支持常用菜单、设置、部分动态状态文字。词库为独立的 `translations.json`。
- 不翻译外部项目说明、用户输入、路径和原始编译日志；仍可能存在英文。

## 安全与兼容性

本工具通过 WebView2 的本地 DevTools 调试接口进行 DOM 文本替换，使用动态端口并核验监听地址、进程归属与页面来源。**CDP 没有本机进程身份认证**，同一电脑上的其他进程仍可能访问调试接口；端口可能持续到启动器退出。仅在可信电脑上使用，不要手工开放端口。启动脚本仅为当前 PowerShell 进程使用 ExecutionPolicy Bypass，不更改系统策略。请仅运行可信源码和官方 EXE。

如果连接失败，请正常关闭 VILauncher，查看工具目录中的 `diagnostic.log`。不要为汉化降级 WebView2 或关闭安全策略。分享日志前请检查是否含个人信息。

基于 VILauncher 1.0.1 的界面。运行时接入已通过 Windows 用户实测（0.3），0.4 用户反馈可用；完整功能及更新重启行为未进行独立实机验收。未来 WebView2 或上游界面变化可能影响兼容性。

## 文件

- `launch.cmd`：双击入口
- `launch.ps1`：启动及调试连接
- `translate.js`：运行时文本替换
- `translations.json`：汉化词库
- `test_dom.py`：开发用 DOM 模拟测试（运行工具不需要 Python）

## 许可与致谢

GPL-3.0-or-later。汉化工具独立运行，不包含原版 EXE 或游戏文件。原版 [VILauncher](https://github.com/dazacode/vilauncher) 由 VIPortLive 团队开发，基于 Zettrox 的 Mandyhub；感谢原作者。本项目不隶属于原作者或游戏发行商。
