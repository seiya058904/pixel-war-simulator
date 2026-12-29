# PWS 4.1.0 maintenance

## What changed since 4.0.0

- A held defender no longer parries charges or hooks. Grabs cancel leftover vertical velocity. An unavailable shield guard releases its protection slot.
- Long director transitions pull back through a wider view. Following a fighter also protects the nearby opponent from the foreground fade. Two shields can still hide one another.
- Nearby light hits briefly lower the crowd mix in large battles. Output varies with the playback system.
- The launcher uses a multi-size crest and checks the latest engine log for known Vulkan device loss markers. There is no automatic restart or driver reset.
- Existing saves stay in %APPDATA%\PixelWarSimulator. Close the game and back up the entire folder before updating. Keep both generations. The v4_ format is unchanged. Five of 88 command matchups changed duration in regression testing, with no change of winner in that sample.

## Source map

Start at main.tscn and game/main.gd. The HUD owns input hit regions, while game/lens.gd and game/score.gd handle direction and audio. The rules live in sim/battle.gd. Keep generated state rows in sync with the unit and projectile fields. The roles and lands directories generate character and island geometry. assets holds runtime inputs. art contains design sources and reconstruction scripts. Do not redistribute locally archived recordings or raw QA logs.

## Rebuild and check

Use a fresh checkout and follow the root README. CI pins Godot editor and template downloads by SHA-256. Verify any new version against the official release before changing both pins. The engine, export settings, launcher resources, startup marker, player guide, package name and CI version check must agree. Use Python 3.10+ to run these source checks.

~~~powershell
python tests/frames.py --check
python tests/tune.py --check
~~~

Run regression.ps1 before the graphical suites. Its scratch project under qa/v41/temp preserves earlier evidence. The optional V3 comparison in stage4 and tests/check_delivery.py require private historical archives. The latter validates the old 4.0.0 local delivery only. The legacy HTML readers also depend on that archive. They are not part of the current build.

Run each graphical suite alone on an idle desktop. Use the launcher from a freshly extracted ZIP. The test runner writes logs to a unique subdirectory under qa/v41. Reject missing completion markers and inspect errors even if the process returned zero.

~~~powershell
$exe = (Resolve-Path ./unpacked/PixelWarSimulator.exe).Path
& ./tests/windows/verify.ps1 -Launcher $exe
& ./tests/windows/verify.ps1 -Launcher $exe -Suites lens,paths
& ./tests/windows/verify.ps1 -Launcher $exe -Suites bench,bench
& ./tests/windows/verify.ps1 -Launcher $exe -Suites endurance
~~~

The benchmark uses a 1600 × 900 window, dummy audio and disabled VSync. Compare the 1,000-unit quality 2 entry over the same 12 simulated seconds. Keep cold-start and map-change stalls separate. Endurance is a two-hour, 60 FPS run with three quality tiers, periodic replays and process counters every 15 seconds. Compare like-for-like presets and tiers. The release build may report zero static memory. Use the process CSV for private memory.

## Recovery and release

A historic Vulkan device loss has no confirmed root cause. If it recurs, save the logs subfolder immediately and note the driver, display mode, preset and time. Review logs for personal paths before sharing. Try Shift at launch. The lower preset still uses Vulkan. Neither a successful stress run nor a missing marker rules out a driver fault.

Archive the official ZIP and SHA-256 separately from the repository. Confirm a clean checkout builds, compare extracted files and test the released executable. PE timestamps and import metadata can change binary hashes. Never substitute a rebuilt ZIP under a published checksum. Tag only a tested main commit and attach files to the release. The public source does not contain local saves or the historical review footage.
