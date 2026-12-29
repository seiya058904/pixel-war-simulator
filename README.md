<p align="center">
  <a href="https://github.com/seiya058904/pixel-war-simulator/releases/latest"><img src="docs/images/home.png" width="100%" alt="Pixel War Simulator — the red and turquoise legions at the island gate"></a>
</p>

<h1 align="center">Pixel War Simulator · 像素战争模拟器</h1>
<p align="center"><strong>3D Physics-Based Battle Simulator</strong></p>
<p align="center">
  <a href="https://github.com/seiya058904/pixel-war-simulator/releases/latest"><img alt="Download for Windows x64" src="https://img.shields.io/badge/Windows_x64-4.1.0-146473"></a>
  <a href="https://github.com/seiya058904/pixel-war-simulator/actions/workflows/windows.yml"><img alt="Windows CI" src="https://github.com/seiya058904/pixel-war-simulator/actions/workflows/windows.yml/badge.svg"></a>
  <a href="https://godotengine.org/"><img alt="Godot 4.7.2" src="https://img.shields.io/badge/Godot-4.7.2-4779a6"></a>
</p>

Build two armies across an island, set their orders and watch a shield wall turn a throw into a counterattack. Rewind to the moment a line breaks. Can a single wave reverse the result?

**PWS** is a single-player, offline sandbox with a Simplified Chinese interface. Choose from 16 unit types and six arenas. Try a three-on-three drill, command up to 1,000 fighters, or carry your survivors through an expedition.

## Play on Windows

[Download the Windows x64 ZIP](https://github.com/seiya058904/pixel-war-simulator/releases/download/v4.1.0/PixelWarSimulator-4.1.0-Windows-x64.zip). Extract everything and open **PixelWarSimulator.exe**. Keep the engine folder beside it. No editor, account or installation is required. The executables are unsigned.

Use 64-bit Windows with Vulkan support for Godot Forward+, current graphics drivers, Chinese system fonts and a mouse and keyboard. The minimum window is 960 × 540. Tested on a Ryzen 7 9700X and Radeon RX 7900 XT. Minimum hardware has not been established. Hold Shift at launch for a temporary windowed, low-detail 60 FPS session.

<p align="center"><img src="docs/images/contact.png" width="100%" alt="A back throw meets the line of red shields in the training arena"></p>

**First battle.** Open 练兵场, press Space and watch where the thrown guard lands. Move the rear line from eight to six metres and try again. In 借潮翻盘, move the replay cursor, click a point on the ground and press Space to unleash your one wave. Both teams feel it.

| Action | Controls |
| --- | --- |
| Deploy or erase | Left or right drag |
| Switch army or tactics | Tab or T |
| Change orders | G, then 1–4 and Enter |
| Start, pause or resume | Space |
| Move, rotate or zoom | WASD, Q/E and mouse wheel |
| Follow a fighter or reset | Click a fighter or press R |
| Director, clean view, fullscreen | C, H, F11 |
| Help or menu | F1, Esc |

[中文操作指南](docs/v41/操作指南.txt) · [素材与许可](docs/v41/素材与许可.md) · [Release and maintenance notes](docs/v41/maintenance.md)

| Formation editor | Automatic camera |
| --- | --- |
| ![Island deployment](docs/images/deploy.png) | ![A fight at the waterfall crossing](docs/images/crossing.png) |

## Build from source

Use Godot **4.7.2 stable** with matching Windows export templates, PowerShell 7, Visual Studio 2022 C++ x64 tools and the Windows SDK. Set GODOT to the full path of the Godot console executable. Run these commands at the repository root in a clean checkout.

~~~powershell
& $env:GODOT --headless --path . --import
& ./tests/regression.ps1
& ./tests/windows/package.ps1
& ./tests/windows/verify.ps1
~~~

Open project.godot to develop in the editor. The release ZIP is written to build/. The graphical tests need an interactive Windows desktop. CI runs the headless checks and builds the Windows package. Read the [maintenance guide](docs/v41/maintenance.md) before collecting performance data.

## Inside the simulation

A fixed 30 Hz combat loop resolves contact, throws, shield rebounds and tide impulses. Large armies use a producer queue. Replays reconstruct the battle from initial conditions and checkpoints, so a rules update can change an older outcome. Procedural meshes, instanced fighters and distance-based detail keep the battlefield readable as the camera moves between individual duels and formations.

## Rights

[All rights reserved](LICENSE). Personal play and private evaluation are permitted. Do not redistribute the game or its assets. The project uses generated illustrations and instrumental tracks alongside procedural geometry and sound. See the [asset inventory](docs/v41/素材与许可.md), [Godot license](docs/Godot-LICENSE.txt) and [third-party notices](docs/Godot-THIRDPARTY.txt).
