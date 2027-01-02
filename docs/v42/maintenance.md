# PWS 4.2.2 maintenance

## What changed in 4.2.2

- **Simulation core & parallelism (`sim/battle.gd`, `sim/command.gd`):**
  - Replaced single-threaded contact hash with a two-tier `uid`-indexed spatial hash (1.02 m small / 1.66 m large cells) using lock-free Red-Black row and 4-stripe Large-Small `WorkerThreadPool` passes on pure `Packed*Array` data.
  - Replaced `Bucket` objects with a flat 4-quadrant CSR coarse grid (`Packed*Array` + `PackedVector2Array` centers for exact float32 tie-breaking) and added parallel pure-`Packed*Array` target pre-acquisition (`_pre_acquire()`).
  - Added a fused `step()` integration loop with a clean-march fast path for idle-FX units, O(1) per-tick live bounding/trail summaries, and `_cover()` protector fast-skip; hoisted allocations out of `Command.survey()`.
- **Replay & producer queue (`tests/frames.py`, `game/frame_rows.gd`, `game/chronicle.gd`, `game/undertow.gd`, `game/battle_queue.gd`):**
  - Replaced per-unit Variant-array checkpoints with lossless packed static + dynamic `Packed*Array` tables, shared frozen resting-corpse storage, binary-search `restore()`, denser adaptive anchor intervals (`MAX_FRAMES = 240`), and `fork_prefix()` for undertow branches.
  - Expanded `BattleQueue` ring buffer (`SIZE = 8`), added FX-dirty fast-skip copying, and populated pre-packed zero-copy `RenderSoA` arrays directly on the producer thread.
- **Rendering, terrain LUT & asset baking (`roles/army.gd`, `roles/motion.gdshaderinc`, `roles/shadow_distant.gdshader`, `lands/island.gd`, `lands/facets.gd`, `roles/sculpt.gd`, `game/depot.gd`, `game/particles.gd`, `game/lens.gd`, `game/main.gd`):**
  - Switched `Army.sync()` to contiguous `MultiMesh.buffer` bulk uploads with a 0.25 m bilinear `Island.height_grid()` LUT, parallel per-kind `WorkerThreadPool` pose filling (lower priority than simulation workers to avoid contention), and a stripped `shadow_distant.gdshader` (`#ifdef SHADOW_ONLY`).
  - Parallelized background island (`1..5`) and 48 figurine mesh bakes in `game/depot.gd` across `WorkerThreadPool` with exponential buffer growth in `facets.gd` / `sculpt.gd`.
  - Connected O(1) live summaries and height LUT to `lens.gd`, `particles.gd`, and `main.gd`.
- **Stability & regression guards (`tests/guard_fixes.gd`, `game/hud.gd`, `game/main.gd`, `game/battle_queue.gd`, `game/chronicle.gd`, `sim/battle.gd`):**
  - Fixed `BattleQueue.launch()` cleanup on thread-start failure, `BattleQueue.copy_visible()` SoA resize when `view.units` is pre-populated, missing `_u_fx_active` marks in `_touchdown()`/`_transfer()`, stale `_sx`/`_sy` separation clear on death and grab, `Chronicle.restore()` stale summary/`r_tick` clearing, `Hud.results()` empty-team null guard, and `main.gd::notice()` / war HUD redraw invalidation.
  - Expanded `tests/guard_fixes.gd` with LUT accuracy, packed Chronicle fork/restore, FX zero-reset, and direct-vs-queued `Army.sync()` parity checks.

## What changed in 4.2.1 (since 4.1.0)

- **Simulation core (`sim/battle.gd`, `game/battle_queue.gd`, `game/chronicle.gd`):** Replaced 9-array contact strips with an adaptive flat spatial hash (`PackedInt32Array` + SoA arrays) with cell-edge pruning; added exact 3×3 branch-and-bound + lazy 2×2 sub-quadrant AABB pruning in `_acquire()`; hoisted static damage/interval tables and precomputed rock AABBs; streamlined `BattleQueue.copy_visible()` to skip sim-only fields and copy immutable fields once per slot.
- **Rendering & pipeline (`roles/army.gd`, `roles/motion.gdshaderinc`, `game/particles.gd`, `game/score.gd`, `game/main.gd`, `game/depot.gd`):**
  - Added single-pass near/far + shadow-caster pose updates, scalar frustum culling with offscreen shadow-caster routing, hybrid sub-tick reuse for distant units, precomputed variation tables, fixed MultiMesh `custom_aabb`, and vertex/fragment early-exits in `motion.gdshaderinc`.
  - Extended `game/depot.gd` background worker to pre-bake all 48 procedural figurine near/far/shadow meshes after islands finish, eliminating first-battle/compendium stalls.
  - Added dirty-driven HUD redraws in battle mode and eliminated hot-path array/dictionary allocations in `main.gd::consume()`, `particles.gd`, and `score.gd`.
- **Bug fixes:**
  - Fixed `BattleQueue` ring-slot swap resetting `Army` animation/gait states 30×/sec in battles with ≥ 240 units (replaced `units[0].get_instance_id()` tracking with explicit `session_id` / `army_epoch`).
  - Fixed `float anchor` shadowing outer `vec2 anchor` in `roles/motion.gdshaderinc` (which caused cavalry hoof snaps every half-stride).
  - Fixed `Lens.reset()` state leak (`next_search`, `last_sample`), `undertow.gd` thread cleanup before replacing `BattleQueue`, `Vault.read("voyage")` float-to-int normalization, `focus`/index bounds checks across `main.gd`/`hud.gd`/`lens.gd`, zero-tick guards in `wave_ui.gd`/`undertow.gd`, and launcher handle cleanup on `CreateProcessW` failure in `tests/windows/gate.cpp`.
  - Eliminated duplicate `sim.setup()` on large-battle start in `main.gd`.
- **Testing & CI (`tests/regression.ps1`, `tests/guard_fixes.gd`, `.github/workflows/windows.yml`):** Parallelized headless regression suite with deterministic LPT scheduling and full-coverage sharding (`campaign` 4 shards, `field_stability` 3 shards); split CI into parallel jobs (`Headless Suite 1-3/3`, `Windows x64 Package`, plus the `Windows x64` status gate) with SHA-256-verified binary caching.

## Source map

Start at `main.tscn` and `game/main.gd`. The HUD owns input hit regions, while `game/lens.gd` and `game/score.gd` handle direction and audio. The rules live in `sim/battle.gd`. Keep generated state rows in sync with the unit and projectile fields. The `roles` and `lands` directories generate character and island geometry. `assets` holds runtime inputs. `art` contains design sources and reconstruction scripts.

## Rebuild and check

Use a fresh checkout and follow the root README. CI pins official Godot `4.8-stable` editor and Windows release template downloads and cached binaries by SHA-256. The engine, export settings, launcher resources, startup marker, player guide, package name and CI version check must agree.

~~~powershell
python tests/frames.py --check
python tests/tune.py --check
& ./tests/regression.ps1
& ./tests/windows/package.ps1
~~~

Run each graphical suite alone on an idle desktop using the launcher from a freshly extracted ZIP:

~~~powershell
$exe = (Resolve-Path ./unpacked/PixelWarSimulator.exe).Path
& ./tests/windows/verify.ps1 -Launcher $exe
& ./tests/windows/verify.ps1 -Launcher $exe -Suites lens,paths
& ./tests/windows/verify.ps1 -Launcher $exe -Suites bench,bench
& ./tests/windows/verify.ps1 -Launcher $exe -Suites soak
~~~
