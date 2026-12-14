# Deja Mew

### [**Play in your browser**](https://ajs1597.github.io/deja-mew/)

A tiny, single-screen platformer with a Celeste-style cat, built in **Godot 4.7**
and rendered as a **pseudo-3D diorama**.

The core idea: **every death leaves a ghost of your past attempt.** Ghosts replay
alongside you — pressing buttons, holding doors, becoming platforms — so you can
solve each room by cooperating with your past selves. Level 1 gives you 0
ghosts, level 9 gives you 8: nine lives for a cat.

---

## Features

- **Nine hand-built levels**, each one 512×288 logical room (a 32×18 grid of 16 px tiles).
- **Pseudo-3D diorama** — the 2D level is extruded into real 3D geometry behind the
  crisp 2D gameplay (see below).
- **Celeste-style cat controller** — run, jump, 8-way dash, wall slide, wall jump,
  grab, two-tile scamper, and a wavedash.
- **Hand-drawn cat** — idle, walk, and a single-frame jump/leap pose.
- **Ghost replay system** with per-level budgets; ghosts are green-tinted and
  replay your exact pose and animation.
- **Real tiles** — a `TileMapLayer` + `TileSet` built from the artist's grass atlas,
  editable in the Godot GUI.
- **Spike tiles** that kill on contact.
- **Pressure buttons, sliding doors, and buildable moving platforms** (with spike
  undersides), all with hand-drawn stone art.
- **Per-level skies** with a **day → sunset → midnight** lighting ramp tinting the
  grass to match.
- **Paper Mario–style outlines** on every object.
- **Looping music**, menus, level select, options, and control rebinding, backed by
  a persistent save.
- **Runs in the browser** (Compatibility / WebGL2 renderer).

---

## Controls

| Action | Key |
| --- | --- |
| Move | **Arrow keys** |
| Jump | **C** |
| Dash (8-way) | **X** |
| Grab / wall-cling | **Z** (hold) |
| Scamper up a wall | **Z + Up** |
| Wall jump | **C** while airborne against a wall |
| Wavedash | Down-diagonal dash into the ground, then **C** during the dash |
| Give up / leave a ghost | **G** |
| Reset level & ghosts | **R** |
| Pause / menu | **Esc** |

All bindings are rebindable in **Options → Rebind Controls**.

> **Secret:** on any menu, enter the Konami directions
> **↑ ↑ ↓ ↓ ← → ← →** to unlock every level in Level Select.

---

## Running

Open `project.godot` in **Godot 4.7** and press **F5** to play the whole run, or
**F6** with a level scene open to test that level alone.

From a terminal:

```bash
godot --path .
```

The project targets the **Compatibility** renderer so it can ship to the web.
To build the browser version, install the web export templates and export the
included **Web** preset (output goes to `build/web/`). Pushing to `main` deploys
to GitHub Pages automatically via `.github/workflows/deploy.yml`.

---

## The ghost mechanic

- Every attempt is recorded at 60 Hz: position, the cat's sprite pose, and the
  animation frame that was playing.
- Ghosts replay those frames on the same clock, so a ghost visibly walks through
  exactly the part of the attempt where you were running, then freezes on its
  final pose.
- Pressing **G** (or dying) finalizes the recording at your exact current spot.
- If the level has ghost budget left, that recording becomes a ghost; you respawn
  at `Spawn` and **all ghosts restart their replays from frame 0** in sync with
  your new attempt.
- When a ghost's replay ends it **stays where it stopped** as a solid statue.
- **Death / G resets the world**: buttons release, doors close, permanent latches
  clear. Ghosts and their recordings remain, and their replays re-trigger the world.
- **R** reloads the level and clears every ghost.
- Ghost budgets are automatic: **level *N* → *N*−1 ghosts**.

### Collision layers

| Layer | Name | Used by |
| --- | --- | --- |
| 1 | World | Tiles, player, doors, hazards |
| 2 | Ghost Sensor | Ghosts (always active); buttons detect this |
| 3 | Ghost Solid | Ghosts after the solid delay |

- A ghost presses buttons the moment it touches them.
- After `ghost_solid_delay` (default 2 s) it becomes standable, wall-jumpable, and
  can push you.
- Ghosts ignore doors, hazards, exits, and each other.

---

## Level objects

All of these live in `scenes/objects/` and are placed by dragging them into a
level. Most are also instanced directly into the levels as examples.

### Pressure button
An `Area2D` pad (stone art) that detects the player **and ghosts** and emits
`pressed_changed(bool)`. The pad depresses when pressed.

### Door
A sliding `AnimatableBody2D` (16×32, stone art) that opens upward.
Inspector options: **Buttons**, **Open Mode** (`While Pressed` / `Permanently`),
**Require All Buttons**, **Slide Distance / Slide Time**.

### Moving platform — *buildable*
`scenes/objects/moving_platform.tscn` is an `AnimatableBody2D` you build from
scratch:

- **Paint its shape** in the child `Tiles` `TileMapLayer` (the level's grass atlas).
  Collision is generated automatically from the painted tiles — no hand-placed
  shapes.
- **Set a path** with the `waypoints` array (pixel offsets) and `travel_time`.
  No per-instance `AnimationLibrary` needed.
- **Trigger** with `buttons` (held = powered) or `auto_start`.
- **Optional `Spikes` layer** — a child `TileMapLayer` of spike tiles (typically
  on the platform's underside). Its tiles render flat in 3D and the platform
  spawns a kill area per tile, so the spikes travel with it while the top stays
  walkable.

In 3D the platform's painted tiles are extruded into a grass box that follows it.

### Spikes
A `resources/spike_tileset.tres` tile, painted on a `Hazards` `TileMapLayer`
(a 16 px tile that can be rotated/flipped like any tile). Spikes kill the living
player; ghosts ignore them. The level builds a kill area per spike tile, and
Pseudo3D draws each as a flat, camera-facing sprite using a hi-res texture.

---

## Levels

| # | Name | Notes |
| --- | --- | --- |
| 1 | Movement Test | Open room to learn running, jumping and dashing. |
| 2 | Hold the Button | Leave a ghost on the pad to hold the door. |
| 3 | Ghost Ferry | Leave a ghost on the pad to power the ferry across a pit. |
| 4 | Room 04 | Buttons, doors and moving platforms; ghosts do more than hold buttons. |
| 5 | Room 05 | |
| 6 | Room 06 | |
| 7 | Room 07 | Moving spike platforms you raise with a ghost-held button. |
| 8 | Room 08 | |
| 9 | Room 09 | |

The nine levels are **independent scenes**; `level_base.tscn` is a clean bordered
room to duplicate. Each level root exposes `level_number`, `level_count`,
`level_name`, `hint`, and `ghost_solid_delay`.

---

## The pseudo-3D diorama

Every level instances `scenes/world3d/pseudo_3d.tscn`, which renders a 3D scene
into a `SubViewport` shown **behind** the 2D canvas. Gameplay stays 2D and
unchanged — the 3D is purely depth, lighting, and atmosphere.

- **Terrain** — the level's `Solid` `TileMapLayer` is greedy-merged and extruded
  into textured grass boxes. Front faces show the crisp high-res tile atlas; the
  floor, ceiling and inner walls use the pure grass texture.
- **Camera** — a fixed **perspective** camera; its field of view auto-frames the
  room, and `camera_zoom_out` pulls back for a little margin without extra
  distortion.
- **Back wall + clouds** — the sky plane is built from the level's corners
  projected along the camera rays, so it lines up with the level exactly and
  nothing spills outside (black outside). Clouds scroll slowly.
- **Per-level skies** — levels 2–8 use their own `sky_<n>.jpg` + `Clouds_<n>.png`;
  level 9 is a starfield with no clouds; level 1 uses the default sky.
- **Time of day** — a `day → sunset → midnight` ramp keyed to the level number
  tints the sun, ambient and fill lights **and the grass albedo**, so the tiles
  take on each sky's mood (green by day, orange at sunset, moonlit blue at night).
- **Outlines** — every 2D object gets a white stamped silhouette for a Paper
  Mario look.
- **Particles** — `CPUParticles3D` only: ambient dust plus dash and death bursts.

Everything is exported on the `Pseudo3D` node, so you can tune or disable it in
the Inspector (or with the project setting `pseudo_3d/enabled`). The 3D renders
at 4× the room size and scales back down to stay crisp.

> **Web note:** the whole effect is built for the **Compatibility** renderer (the
> only one that exports to the web) — CPU particles only, few lights, and no
> SSAO/SSR/GI/volumetric fog.

---

## Audio

A single looping track, `assets/music/deja_mew.ogg`, plays across the whole game
(menus and levels) via a global `Music` player on the **Master** bus, so the
Options **Volume** slider controls it. The OGG must be real **Ogg Vorbis** —
Godot cannot decode Opus-in-Ogg.

---

## Menus, saving & secrets

The game opens on a **main menu**. Screens are plain Godot `Control`s in
`scenes/ui/`:

- **Main menu** — New Game · Load Game · Level Select · Options · Quit (hidden on web).
- **Pause menu** (Esc in a level) — Resume · Rebind Controls · Reset Level ·
  Quit to Level Select · Quit to Main Menu · Quit Game.
- **Options** — Fullscreen · V-Sync · Volume · Rebind Controls · Reset Keybinds ·
  Reset Save.
- **Level Select** — every level listed; already-played levels are enabled.
  (Enter the **Konami code** to unlock them all.)

**Saving** is handled by the `GameState` autoload (`scripts/game_state.gd`):
played levels, the current level, display/audio options and keybindings live in
`user://save.cfg` (the browser's IndexedDB on the web).

**Pausing** freezes the player, the recording, and every ghost, so time in the
pause menu never affects ghost timing.

---

## Project layout

```
assets/
  background/        Sky + cloud art (per level) and the default sky
  fonts/             Drybrush title font
  music/             deja_mew.ogg (Ogg Vorbis)
  sprites/           Cat frames, spike, door/button art
  tiles/             Grass atlas + pure-grass texture, spike tile
resources/
  grass_tileset.tres       3x3 grass atlas with terrain peering + collision
  spike_tileset.tres       spike tile (kills the player)
  cat_sprite_frames.tres   idle / walk / jump animations
scenes/
  main.tscn                Shell: menus, level routing, pause
  player/player.tscn
  objects/
    exit.tscn  ghost.tscn  pressure_button.tscn  door.tscn
    moving_platform.tscn   Buildable button-powered platform
    hazard.tscn            Generic hazard area
  ui/                      hud, main_menu, pause_menu, level_select,
                           options_menu, keybinds_menu
  world3d/
    pseudo_3d.tscn         The 3D backdrop (SubViewport + camera + lights)
    tile_terrain.gdshader  Front-atlas / inner-grass terrain shader
    floor.gdshader         World-tiled, distance-faded ground shader
  levels/
    level_base.tscn        Bordered template room
    level_01..09.tscn      The nine levels
scripts/
  game_state.gd            Autoload: save, progress, options, keybinds
  main.gd                  Menus, level routing, pause, Konami code
  level.gd                 Recording, ghosts, death, world reset, HUD, spikes
  player.gd                Movement, respawn, landed/dashed signals
  ghost.gd                 Playback, solid delay, statue
  moving_platform.gd       Waypoint motion + tile collision + spike hazards
  pressure_button.gd  door.gd  hazard.gd  hud.gd
  pseudo_3d.gd             Builds the 3D terrain, sky, lights, outlines, particles
  main_menu.gd / pause_menu.gd / level_select.gd
  options_menu.gd / keybinds_menu.gd
tools/
  prepare_cat_animation.py  Trim/scale hand-drawn cat frames into a canvas
```

---

## Assets & tools

**Tiles.** `resources/grass_tileset.tres` uses the artist's 3×3 grass atlas
(`assets/tiles/grass/tile_atlas.jpg`) with terrain peering, so painting a shape
auto-selects the right grass/dirt edges. Front faces sample the full-res atlas;
the floor and inner faces use the pure grass texture.

**Cat frames.** The cat is hand-drawn, so its frames are prepared at **4×**
(80×64) and the sprite is scaled by **0.25** to keep the 20×16 logical footprint.
To replace or add frames:

```bash
python3 tools/prepare_cat_animation.py walk --scale 4
python3 tools/prepare_cat_animation.py idle --align shared --scale 4
python3 tools/prepare_cat_animation.py jump --scale 4
```

It crops the transparent padding, scales every frame by the same factor, and
writes 80×64 frames with 8 px under the paws so the feet line up. Then add them
to the animation in the SpriteFrames editor.

**Music.** Re-encode the track to real Ogg Vorbis before importing:

```bash
ffmpeg -i input -vn -c:a libvorbis -q:a 5 -ar 44100 assets/music/deja_mew.ogg
```

---

## Credits

- **Art & music:** Lucette
- **Font:** *Drybrush* by **GGBotNet** (public domain)

---

## Repository

- **Play:** https://ajs1597.github.io/deja-mew/
- **Source:** https://github.com/AJS1597/deja-mew
