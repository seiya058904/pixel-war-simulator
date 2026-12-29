# Pixel War Simulator · 像素战争模拟器 4.0.0

Borrow the Tide is an offline Windows x64 battle sandbox built in Godot 4.7.2 (Forward+, Vulkan). The game and design report are in Simplified Chinese. A regular Windows build is self-contained. Extract the entire folder and open 像素战争模拟器.exe at its root. Keep engine/PixelWar.exe next to the launcher in that subdirectory. Hold Shift while opening the launcher to try the low-detail windowed preset.

- [Player guide](docs/v4/操作指南.txt) and [asset notices](docs/v4/素材与许可.md)
- [Offline report and interactive comparisons](docs/v4/开发报告与验收.html) and [acceptance ledger](docs/v4/40项验收.md)
- [Engineering notes](docs/v4/工程说明.md) and [release verification](qa/v4/windows/报告.md)

## Build on Windows

Use the matching Godot Windows export templates, PowerShell 7, Visual Studio 2022 C++ x64 tools and the Windows SDK. Set GODOT to the full path of the Godot console executable. Run from a fresh working copy. A development build can also be run from project.godot in the editor.

```powershell
$engine = $env:GODOT
& $engine --headless --path . --import
& $engine --headless --path . --script res://tests/catalog.gd
& $engine --headless --path . --script res://tests/experiments.gd
& $engine --headless --path . --script res://tests/replay.gd
New-Item -ItemType Directory -Force -Path build/PixelWarSimulator4/engine | Out-Null
& $engine --headless --path . --export-release "Windows Desktop" "build/PixelWarSimulator4/engine/PixelWar.exe"
& ./tests/windows/build.ps1
Copy-Item -LiteralPath docs/v4/操作指南.txt,docs/v4/素材与许可.md,docs/Godot-LICENSE.txt,docs/Godot-THIRDPARTY.txt -Destination build/PixelWarSimulator4
& ./tests/windows/verify.ps1
```

Run graphical checks one at a time and confirm the final QA_END PASS marker in addition to the exit status. The verification script uses a separate log directory per run. The actual game test paths use isolated saves. Some research scripts regenerate evidence under qa/v4, so use a copy for experiments.

Use Python 3.10+ for optional checks with `python tests/frames.py --check` and `python tests/tune.py --check`. The playable game has no Python dependency. Regenerate the offline report with `./tests/v4_reader.ps1` in PowerShell 7. Keep the source archive structure intact for local links.

Back up %APPDATA%\PixelWarSimulator with the game closed. Version 4 reads previous saves per key and writes v4_ keys. Replayed battles use the current rules. Replays record initial conditions and checkpoints instead of storing a movie.
