# Web build performance: findings (December 2026)

Lockdown's browser build was close to unplayable. The browser's movement was choppy, its inputs (shooting, generators) were ignored, and it saw events up to 15 s late. Desktop was fine. This file records what was measured, which tools gave reliable answers, what was changed, and what is still slow, so that nobody has to measure it all again.

Test setup: Chrome on the dev PC (Intel HD 630 via ANGLE/D3D11, 8 cores, canvas 1920x842 at device pixel ratio 1.25). The release web export is non-threaded (preset "Web"). A local headless server ran `--mode server --launch-server --transport webrtc`, and the browser played solo through Advanced, `127.0.0.1`, Create Lobby, Start. Cattle Town Showdown's web menu runs at 45 fps on the same PC, so the problem is specific to Lockdown.

## The short version

1. **Most of the browser's frame is drawing work on its one CPU thread, not game logic.** Per-frame scripts, netfox included, take about 11 ms. The network poll takes 0.5 ms. Built-in nodes' internal processing takes nothing. Rendering at a quarter of the resolution changed nothing, so the graphics chip is not the limit.
2. **`draw_circle` (and other polygon drawing) is very expensive in the browser.** The 4 door consoles drew 36 circles each and cost about 24 ms of every frame. Replacing the circles with one soft texture took the spawn screen from 8–13 to 19–21 fps.
3. **Below about 15 fps, netfox falls into a spiral.** It runs its cap of 8 ticks a frame (`max_ticks_per_frame`), and rollback re-simulates the whole 128-tick history (`rollback/history_limit=128`) every frame, 30–55 ms. That makes the frames slower still. This is the cause of the 15 s delays and the rejected inputs. Any fix has to get fps above about 20, or cap this.
4. **What remains slow in play is the HUD** (about 30 ms a frame in the deploy phase), and the minimap is about half of that.

## Numbers

| Screen | Before | After the console fix |
|---|---|---|
| Main menu | 4 fps for about 8 s (WarmUp loading game.tscn on the only thread), then about 16 fps | not re-measured |
| Waiting for players | 38 fps | 54 fps |
| Choose where to start (spawn map) | 8–13 fps | 19–21 fps |
| Waiting to deploy (HUD and minimap up) | about 10 fps | about 15 fps, much worse once the spiral starts |

The release and debug builds performed the same, so debug overhead is not the cause.

## Measurements that were wrong or misleading

- **The desktop editor profiler.** It put `Turret._draw` / `Turret.is_destroyed` at the top, at about 95 s in total. Timed directly, `is_destroyed()` takes 0.29 µs a call. Turrets cost the browser almost nothing (switching off all 12: no change). Don't trust the desktop profiler's per-function numbers for web problems.
- **`Performance.TIME_PROCESS` (the overlay's "process").** In Godot 4 it includes the frame's render submission, and in the browser it can read higher than the real frame time. Use the real frame time instead: `Time.get_ticks_usec()` between `process_frame`s, or count `requestAnimationFrame` calls from the page.
- **`Time.get_ticks_usec()` in the browser only ticks in steps of about 0.1 ms.** Keeping the quickest of several timed calls reads short functions as 0. Average many calls instead.
- **Timing things switched on and off by turns is noisy (±20 ms),** and the match phase can change partway through a test. Only large differences can be trusted. Keep each test inside one phase.
- **A node's own `visible` flag.** It says nothing when its parent is already hidden. (The online menu really is hidden during a match: `online_menu.gd` `_on_game_starting`.)
- **`Viewport.disable_2d` doesn't exist in 4.7.** It returned null.
- **Resizing the browser window or canvas doesn't work for testing.** Godot sets the canvas size itself, and the window was maximized. To test resolution, switch `Window.content_scale_mode` to VIEWPORT with half the size instead.
- **Through the Chrome extension, F5 reloads the page.** Use F8/F9 for test keys, and click the canvas first so it has focus.

## Methods that gave reliable answers

They were all temporary code in `multiplayer_template/rollback/rollback_diagnostics.gd`, since removed. See the git history of this file around the commit that adds this document, or rewrite them.

- **Pausing the whole tree** (`get_tree().paused`). The spawn screen went from 9.6 to 40 fps. That proved the cost is in work the tree does, not the engine's fixed per-frame cost.
- **Switching branches off one at a time** (`process_mode = PROCESS_MODE_DISABLED` on each branch of the scene, at least 15 nodes deep enough, measuring real frame time for about 1 s off and on). This found MatchPhases (the spawn map), Props (then the door consoles), PlayerHud, and the minimap.
- **Switching off one kind of thing at a time inside a branch.** By scene file under Props: only `door_control_panel.tscn` mattered. Within the consoles: hiding the console saved 22 ms, and stopping its script (no redraws) saved 12 ms. Hiding its light, shadow or occluder: nothing.
- **Per-redraw timing.** `CanvasItem.draw` fires just before `_draw()`, so the gap from one item's signal to the next item's (or to `RenderingServer.frame_pre_draw`) is roughly that item's draw time. This is useful for ranking, but it misses render-side costs that come later.
- **Calling each `_process` directly with a stopwatch,** averaged over 10 calls. Total: about 11 ms; `network-time.gd` 6–8 ms, `player_sight.gd` 0.6 ms, the minimap 0.5 ms, everything else under 0.5 ms.
- **Timing the network poll by hand.** Set `get_tree().multiplayer_poll = false` and call `poll()` yourself: 0.5 ms.
- **Timing built-in nodes' internal process** (`notification(NOTIFICATION_INTERNAL_PROCESS)`): only 6 nodes, about 0 ms.
- **The overlay's netfox line** (kept). It times `NetworkTime.before_tick_loop`/`after_tick_loop` and `NetworkRollback.before_loop`/`after_loop`. Rollback runs inside `after_tick_loop`, so the tick-loop time includes it.

## Costs found, by place

| Where | Cost in the browser | Status |
|---|---|---|
| Door consoles (`control_panel.gd` `_draw`, 4 instances, 36 `draw_circle` each) | about 24 ms a frame | **Fixed**: glows drawn with one shared radial `GradientTexture2D` (`_glow_texture()`), rectangles first, then all glows |
| netfox rollback spiral (below about 15 fps) | 30–55 ms a frame | Open. Consider lowering `rollback/history_limit` (128) in `project.godot` |
| PlayerHud in the deploy phase and in play | about 30 ms a frame | Open |
| Minimap (part of the HUD; `player_hud.tscn`, `redraw_hz = 10`) | about 15 ms a frame | Open. Its layers draw the **whole facility** on each redraw, though it shows a small area. `minimap.gd` also redraws the player dot every frame |
| Map layers on the spawn map (doors, rooms, turrets, pings) | about 1–3 ms each per frame | Partly done: layers that don't animate now redraw 4 times a second |
| WarmUp autoload (`game/warm_up.gd`) | about 8 s at 4 fps on the menu | Open. On web, `load_threaded_request` runs on the main thread. Consider skipping it on web |
| Menu `NightBackdrop` (redraws every frame) | probably part of the menu's 16 fps | Not measured in detail |
| Turrets, generators, furniture (1,197 nodes), walls, doors, room lights, audio (49 players), the sight SubViewport (512x512), Light2D shadows | each about 0 to a few ms | Not worth optimizing for this problem |

Other `draw_circle` / `draw_arc` / polygon users worth converting if they're drawn every frame: `shift_ui.gd` (9, HUD lamps), `blood_splat.gd` (8), `turrets_layer.gd` (6), `turret.gd` (6), `shoulder_lamp.gd` (5), `portable_generator_visual.gd` (5), `ping_overlay.gd`, `pings_layer.gd`, `radar_display.gd`, `muzzle_flash.gd`, `shot_tracer.gd`, `regions_layer.gd` (`draw_multiline`), `player_dot_layer.gd`.

To list them again: `grep -rc "draw_circle\|draw_arc\|draw_colored_polygon\|draw_polygon\|draw_polyline\|draw_multiline" --include=*.gd game`.

## Changes made (branch `template-webrtc`)

- **`game/utility/control_panel.gd`:** the texture glows (the big win), and redraws plus the light flicker capped at 15 a second.
- **`game/turrets/turret.gd`:** redraws only when its aim, flash, spark or health changes. The laser redraws only while it shows.
- **`game/ui/kit/hud_dressing.gd`:** redraws capped at 30 a second.
- **`game/ui/map_view/map_layer.gd`, `facility_map_view.gd` and 8 layers:** a new `animates()` function, false for rooms, regions, region names, relic rooms, vents, consoles, generators and spawn. A live view redraws those 4 times a second, and every layer straight away when the view moves.
- **`game/player/player_sight.gd`:** the view cone (120 rays) and the room-light sight (120 rays) are traced again only when the player moves or turns, and at least every 0.1 s (`RETRACE_SECONDS`).
- **`multiplayer_template/rollback/rollback_diagnostics.gd`** (the F3 overlay): now also shows fps, netfox loop time and ticks with the rollback share, process/physics/nav time, draw calls, canvas items and nodes. This is a template file; port it to the template if wanted.

Except for the consoles, these changes measured as small. They are still correct, and they matter more once fps is higher, because rate caps only save work when the frame rate is above the cap.

## Suggested next steps

1. Cap the spiral: lower netfox `rollback/history_limit` (for example 32) and test with desktop and browser together.
2. Minimap: draw only what's near the player, or cache the static layers (render them once into a texture or SubViewport and scroll it). Lower its redraw rate.
3. Convert the remaining per-frame circle and polygon drawing in the HUD (`shift_ui.gd` lamps first) to textures.
4. Skip or defer WarmUp's background load on web.
5. Measure on a faster machine to see how far the typical player is from 60 fps.

## How to reproduce

1. Add `rollback_diagnostics = true` to `game/game_configuration.tres` temporarily, under `game_scene`.
2. Export: `Godot_v4.7.1-stable_win64_console.exe --headless --path . --export-release "Web" exports/web-release/index.html`. Then remove the line again.
3. Serve `exports/web-release` over http (any static server; the browser needs http, not file://).
4. Run a local server: `--headless --path . "--mode server" "--launch-server" "--transport webrtc"`. Stop any editor run first: it uses the same ports (3000/4000/5000), and lobby processes it launched can outlive it.
5. In Chrome: Advanced → `127.0.0.1` → Connect → Create Lobby → Start. Press F3 to show or hide the overlay.
