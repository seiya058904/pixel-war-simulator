<a id="top"></a>

<p align="center">
  <a href="https://github.com/seiya058904/pixel-war-simulator/releases/latest">
    <img src="docs/images/home.png" width="100%" alt="Pixel War Simulator — the red and turquoise legions facing each other at the island gate" />
  </a>
</p>

<div align="center">

<h1>Pixel War Simulator · 像素战争模拟器</h1>
<p><strong>3D Physics-Based Battle Simulator</strong></p>

<p>
  Build two armies across an island, set their orders and watch a shield wall turn a throw into a counterattack.<br />
  Rewind to the moment a line breaks. Can a single wave reverse the result?
</p>

<p>
  <a href="https://github.com/seiya058904/pixel-war-simulator/releases/latest"><img alt="Windows x64 v4.1.0" src="https://img.shields.io/badge/Windows_x64-v4.1.0-146473?style=flat-square&amp;labelColor=132229" /></a>
  <a href="https://github.com/seiya058904/pixel-war-simulator/actions/workflows/windows.yml"><img alt="Windows CI" src="https://github.com/seiya058904/pixel-war-simulator/actions/workflows/windows.yml/badge.svg" /></a>
  <a href="https://godotengine.org/"><img alt="Godot 4.7.2" src="https://img.shields.io/badge/Godot-4.7.2-4779a6?style=flat-square&amp;labelColor=132229" /></a>
  <a href="LICENSE"><img alt="All rights reserved" src="https://img.shields.io/badge/License-All_Rights_Reserved-64748b?style=flat-square&amp;labelColor=132229" /></a>
</p>

<p>
  <a href="https://github.com/seiya058904/pixel-war-simulator/releases/download/v4.1.0/PixelWarSimulator-4.1.0-Windows-x64.zip"><strong>⬇ Download v4.1.0 (Windows x64)</strong></a>
  &nbsp;·&nbsp;
  <a href="#modes">Modes</a>
  &nbsp;·&nbsp;
  <a href="#showcase">Showcase</a>
  &nbsp;·&nbsp;
  <a href="#play-on-windows">Install &amp; Requirements</a>
  &nbsp;·&nbsp;
  <a href="#controls">Controls</a>
  &nbsp;·&nbsp;
  <a href="#verification">Build &amp; Verification</a>
  &nbsp;·&nbsp;
  <a href="#rights">Rights</a>
</p>

<p>
  <sub>V4.1.0 &nbsp;·&nbsp; 16 UNITS &nbsp;·&nbsp; 6 ARENAS &nbsp;·&nbsp; 30 HZ FIXED LOOP &nbsp;·&nbsp; UP TO 1,000 FIGHTERS &nbsp;·&nbsp; OFFLINE &nbsp;·&nbsp; 简体中文 UI</sub>
</p>

</div>

---

> **Single-player. Offline. No editor, account or installation.**
>
> Extract the Windows archive, keep the `engine/` folder beside the launcher and open **PixelWarSimulator.exe**. The executables are unsigned. Hold **Shift** at launch for a temporary windowed, low-detail 60 FPS session without changing your saved quality preset.

<a id="modes"></a>
## Modes & Highlights

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>借潮翻盘 · Rewind &amp; Tide</h3>
      <p><sub>1 WAVE PER TRIAL &nbsp;·&nbsp; BOTH TEAMS AFFECTED &nbsp;·&nbsp; 3 TRIALS</sub></p>
      <p>Rewind the replay timeline to a breaking point, click the ground, switch between pushing outward or pulling inward (<strong>Tab</strong>) and unleash a single tide impulse. Lighter fighters fly farther. Your original result and saves stay untouched.</p>
    </td>
    <td width="50%" valign="top">
      <h3>同阵破局 · Orders &amp; Tactics</h3>
      <p><sub>4 ARMY ORDERS &nbsp;·&nbsp; MATCHUP MATRIX &nbsp;·&nbsp; IDENTICAL SEED</sub></p>
      <p>Test 自由交锋, 双翼合围, 诱敌反击 and 留兵应变 against mirrored armies with the same unit count, placement and seed. Press <strong>G</strong> in deployment or the report to swap orders and compare winners inside the matrix.</p>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>沙盒与远征 · Sandbox &amp; Expedition</h3>
      <p><sub>16 UNITS &nbsp;·&nbsp; 6 ARENAS &nbsp;·&nbsp; 12 BUDGET TRIALS &nbsp;·&nbsp; 5-ISLAND VOYAGE</sub></p>
      <p>Command two rosters (潮钟八将 and 海客八将) across six procedurally built arenas, from 3-on-3 drills in 练兵场 to 1,000-fighter clashes. Pick one of three reinforcements after each stop in 海路远征.</p>
    </td>
    <td width="50%" valign="top">
      <h3>复盘与镜头 · Director &amp; Replay</h3>
      <p><sub>CHECKPOINTED REPLAY &nbsp;·&nbsp; ¼×–4× SPEED &nbsp;·&nbsp; AUTO CAMERA</sub></p>
      <p>Jump straight from battle-report events to half-speed impact replays or scrub the full timeline. Follow any fighter with a click, toggle the director camera (<strong>C</strong>) or switch to a clean view (<strong>H</strong>).</p>
    </td>
  </tr>
</table>

<a id="showcase"></a>
## Showcase

<p align="center">
  <img src="docs/images/contact.png" width="100%" alt="A back throw meets the line of red shields in the training arena" />
  <br />
  <sub><strong>练兵场 · Training Arena</strong> &nbsp;·&nbsp; A back throw meets a line of red shields. Move the rear rank from eight to six metres to see how rebounds change.</sub>
</p>

<table>
  <tr>
    <td width="50%">
      <img src="docs/images/deploy.png" width="100%" alt="Island deployment formation editor" />
    </td>
    <td width="50%">
      <img src="docs/images/crossing.png" width="100%" alt="A fight at the waterfall crossing under the automatic camera" />
    </td>
  </tr>
  <tr>
    <td align="center"><sub><strong>Formation editor</strong> · Deploy single fighters, lines, squares or wedges across six arenas.</sub></td>
    <td align="center"><sub><strong>Automatic camera</strong> · A battle crossing beneath the waterfall. Click any fighter to follow.</sub></td>
  </tr>
</table>

<a id="play-on-windows"></a>
## Play on Windows

### Download (v4.1.0)

| File | Size | SHA-256 |
| --- | --- | --- |
| [PixelWarSimulator-4.1.0-Windows-x64.zip](https://github.com/seiya058904/pixel-war-simulator/releases/download/v4.1.0/PixelWarSimulator-4.1.0-Windows-x64.zip) | 51,444,711 bytes | `63F225D16947D7B012D76C3EA1BDD2EE07C29383A85EE80FE3290003FB3B32AF` |
| [SHA256SUMS-4.1.0.txt](https://github.com/seiya058904/pixel-war-simulator/releases/download/v4.1.0/SHA256SUMS-4.1.0.txt) | 107 bytes | Release checksum file |

Extract the entire archive and run **`PixelWarSimulator.exe`** at the top level. Keep the **`engine/`** folder beside it and do not launch the executable inside `engine/` directly. The launcher prevents duplicate instances and checks the latest engine log for known Vulkan device-loss markers.

### First Battle

1. Open **练兵场**, press **Space** and watch where the thrown guard lands against the red shield wall.
2. Return to the setup, pull the rear line from **8 m** to **6 m** and compare the rebounds.
3. Open **借潮翻盘**, scrub the replay cursor to a turning point, click the ground and press **Space** to release your one wave. Both teams feel it.

### Requirements & Saves

- **OS & Graphics:** 64-bit Windows with Vulkan support for Godot Forward+ and up-to-date graphics drivers.
- **Display & Input:** Chinese system fonts, mouse and keyboard; minimum window size is **960 × 540**.
- **Tested Hardware:** Ryzen 7 9700X and Radeon RX 7900 XT. Minimum hardware has not been established.
- **Safe Launch:** Hold **Shift** at launch for a temporary windowed, low-detail **60 FPS** session.
- **Saves & Backups:** Stored in `%APPDATA%\PixelWarSimulator` (`v4_` format, two generations per slot). Close the game and back up the entire folder before updating.

<a id="controls"></a>
## Controls

| Phase | Action | Input |
| --- | --- | --- |
| **Deploy** | Place or erase units | Left / right drag |
| **Deploy** | Switch army / roster page / unit | **Tab** / **V** / **1–8** |
| **Deploy** | Switch formation / tactics | **F** / **T** |
| **Deploy** | Undo / redo (up to 48 steps) | **Ctrl+Z** / **Ctrl+Y** or **Ctrl+Shift+Z** |
| **Orders** | Change army orders | **G**, then **1–4** and **Enter** |
| **Battle** | Start, pause or resume | **Space** |
| **Battle** | Playback speed (¼×–4×) | **[ / ]** or **- / =** |
| **Camera** | Move, rotate or zoom | **WASD** (**Shift** faster), **Q/E**, mouse wheel |
| **Camera** | Follow a fighter / reset view | Click a fighter / **R** |
| **View & UI** | Director / clean view / fullscreen | **C** / **H** / **F11** |
| **System** | Help / menu | **F1** / **Esc** |

Full player documentation: [中文操作指南](docs/v41/操作指南.txt) · [素材与许可](docs/v41/素材与许可.md) · [Release and maintenance notes](docs/v41/maintenance.md)

<a id="verification"></a>
## Inside the Simulation & Verification

A fixed **30 Hz** combat loop resolves contact, throws, shield rebounds and tide impulses. Large armies use a producer queue. Replays reconstruct battles from initial conditions and checkpoints, so a rules update can change an older outcome. Procedural meshes, instanced fighters and distance-based detail keep formations readable from wide panoramas down to individual duels.

### Build from Source

Requires **Godot 4.7.2 stable** with matching Windows export templates, **PowerShell 7**, **Visual Studio 2022 C++ x64 tools** and the **Windows SDK**. Set `GODOT` to the full path of the Godot console executable and run at the repository root in a clean checkout:

```powershell
& $env:GODOT --headless --path . --import
& ./tests/regression.ps1
& ./tests/windows/package.ps1
& ./tests/windows/verify.ps1
```

Open `project.godot` to develop in the editor. Source layout and performance-capture notes live in the [maintenance guide](docs/v41/maintenance.md).

### Checks & CI

- **GitHub Actions (`windows.yml`):** Pins official Godot `4.7.2-stable` editor and export template downloads by SHA-256, verifies `tests/frames.py --check` and `tests/tune.py --check`, rejects tracked binaries or private files, runs the isolated headless simulation suite (`tests/regression.ps1`), exports the Windows x64 package and asserts `ProductVersion` `4.1.0.0` on both executables.
- **Release Baseline:** The `v4.1.0` tag targets commit `56521a2239da966bc43781a7b74db27a2298b550` (CI run [`52559384709`](https://github.com/seiya058904/pixel-war-simulator/actions/runs/52559384709) passed). The packaged `engine/PixelWar.exe` (121,864,896 bytes) matches the CI build SHA-256: `F39AA7AD32F53ECC3C5BCEB09108E1663F741ED9BDFE4A353F4F7590F6A78BEF`.
- **Graphical Suites:** `tests/windows/verify.ps1` requires an interactive Windows desktop and runs one suite at a time (`trial4`, `v4`, `verify`, `v2`, `v3`, `lens`, `paths`, `bench`, `endurance`).

<a id="rights"></a>
## Rights

[All rights reserved](LICENSE). Personal play and private evaluation are permitted. Do not redistribute the game or its assets. The project uses generated illustrations and instrumental tracks alongside procedural geometry and synthesized sound.

See the [asset inventory](docs/v41/素材与许可.md), [Godot license](docs/Godot-LICENSE.txt) and [third-party notices](docs/Godot-THIRDPARTY.txt).

<p align="center"><sub><a href="#top">Back to top</a></sub></p>
