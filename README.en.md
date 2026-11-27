# VILauncher-CN

Unofficial, lightweight Simplified Chinese runtime localization for VILauncher.

[简体中文](README.md) · [Download ZIP](https://github.com/ALittleLov/VILauncher-CN/archive/refs/heads/main.zip) · [Original project](https://github.com/dazacode/vilauncher)

## Usage

1. Download the original VILauncher and close all running instances.
2. Download and extract this repository.
3. Double-click `launch.cmd` as a standard user, not administrator. Select the official `VILauncher.exe`, not the installer; alternatively put the tool files alongside the portable executable.
4. The command window closes automatically after successful localization; it stays open on failure to show the error.
5. Official updates remain unchanged. If the UI returns to English after an update or full reload, close the app and run `launch.cmd` again.

To restore English, close the app and launch the original EXE directly.

## Features

- No changes to the original executable, update mechanism, settings, saves or registry.
- No recompilation, online translation or extra runtime required. Uses Windows PowerShell 5.1 and the existing WebView2 runtime.
- 254 Chinese dictionary entries and selected dynamic status templates. Edit `translations.json` to extend coverage.
- External descriptions, user input, paths and raw build logs are not intended to be translated. Some English remains.

## Security and compatibility

This tool uses the local WebView2 DevTools interface to replace DOM text, requests a dynamic port, and checks loopback address, process ownership and page origin. **CDP does not authenticate local processes**; other processes on the same computer may access the debug interface until VILauncher exits. Use only on trusted computers; never expose the port. The launch script uses ExecutionPolicy Bypass for its PowerShell process only, not system-wide. Run only trusted source and official executables.

If connection fails, close VILauncher normally and inspect `diagnostic.log`. Do not downgrade WebView2 or disable security policies. Review logs for personal information before sharing.

Based on VILauncher 1.0.1. Runtime access was verified by a Windows user with preview 0.3; preview 0.4 was reported working. Full functionality and restart-after-update behavior have not been independently verified on Windows. Future upstream and WebView2 changes may affect compatibility.

## Files

- `launch.cmd`: entry point
- `launch.ps1`: launch and debug connection
- `translate.js`: DOM translation
- `translations.json`: dictionary
- `test_dom.py`: developer DOM test (Python is not needed to use the tool)

## License and credits

GPL-3.0-or-later. No original executable or game files are included. Thanks to the [VILauncher](https://github.com/dazacode/vilauncher) developers (VIPortLive team) and Zettrox (Mandyhub). This independent project is not affiliated with the original authors or game publishers.
