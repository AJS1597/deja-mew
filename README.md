# Deja Mew
https://ajs1597.github.io/deja-mew/
A very small, single-screen 2D platformer built in **Godot 4.7**.

Levels and objects are **graybox**: flat, single-colour rectangles painted and
edited entirely with Godot's built-in GUI tools. The cat has hand-drawn idle and
walk cycles; jump, dash and wall states still reuse the idle frames, and ghosts
replay the very same frames in translucent blue.

The 2D game is presented as a slice of a **pseudo-3D world**: at runtime each
level's tilemap is extruded into boxes over a receding textured floor, lit and
dusted, and rendered behind the crisp 2D gameplay.

The core idea: every death leaves a **recorded ghost of your past attempt**.
Ghosts replay alongside you, press buttons, hold doors, and eventually become
solid platforms. Level 1 gives you 0 ghosts; level 9 gives you 8 — nine lives
for a cat.

## Features

- 16x16 tile grid with a real `TileMapLayer` + `TileSet` (paintable in the editor).
- Fixed camera: a 512x288 logical room (16:9), each level one 32x18 tile room.
  The window opens at 1920x1080 and the `canvas_items` stretch scales the canvas
  to fill it (a 16:9 window means no black bars).
- Celeste-inspired player controller:
  - Arrow-key movement
  - Jump with coyote time, jump buffering, and variable height
  - 8-directional dash (X), refills on the floor
  - Wall slide and wall jump
  - Grab (Z) and a two-tile wall scamper (Z + Up)
- Cat visual: a 9-frame idle cycle while standing still and a 10-frame walk
  cycle while running on the ground. Jump, dash and wall states reuse the idle
  frames until each gets its own animation. The sprite is horizontal on all fours
  by default, rotated toward the dash direction (including diagonals), and upright
  for scampering/up-dashes.
- Ghost replay system with per-level budgets (level number - 1). Ghosts replay
  the recorded animation frames too, tinted the same ghostly blue.
- Celeste-style **wavedash**: down-diagonal dash into the floor, then jump.
- Pressure buttons, sliding doors (momentary or permanent), moving platforms, and hazards.
- Nine independent level scenes; **level 2 showcases ghosts + doors**, and
  **level 3 showcases the keyframed ferry platform**.
- A **pseudo-3D backdrop**: every level is given depth at runtime — the tilemap
  is extruded into 3D boxes and a textured floor extends far past the room —
  lit with a key light, fill light, fog, glow and drifting dust. Rendered behind
  the 2D game, so gameplay is unchanged. Web-friendly and toggleable.
- HUD with level name, ghost counter, and per-level hint.
- Main menu, level select, in-level pause, options and control rebinding, backed
  by a persistent save (`user://save.cfg`).

## Controls

| Action | Key |
| --- | --- |
| Move | Arrow keys |
| Jump | C |
| Dash | X |
| Grab | Z (hold) |
| Scamper up a wall | Z + Up |
| Wall jump | C while airborne against a wall |
| Wavedash | Down-diagonal dash into the ground, then C during the dash |
| Give up / leave a ghost | G |
| Reset level and all ghosts | R |
| Pause / menu | Esc |

## Running

Open `project.godot` in Godot **4.7** and press **F5** to play the whole run, or
press **F6** while a level scene is open to test that level by itself.

From a terminal:

```bash
godot --path .
```

The project targets the **Compatibility** renderer so it can ship to the web.
To build the browser version, install the web export templates in Godot and
export the included **Web** preset (output goes to `build/web/`).

## Wavedash

A Celeste-style wavedash:

1. Dash **down-diagonally** into the floor (e.g. Down + Right + X).
2. Press **C** while the dash is still active and you are on the ground.

The dash is canceled into a jump with a horizontal boost (`wavedash_speed`,
default 320) and a short speed-carry window (`wavedash_carry_time`, default
0.22 s). Jump input is buffered through the dash freeze, so pressing C early
still works. Holding the dash direction preserves the boost; braking against it
reduces it.

Tune it on the Player under **Wavedash** in the Inspector.

## The ghost mechanic

- Every attempt is recorded at 60 Hz: position, the cat's sprite pose, and the
  animation frame that was playing.
- Ghosts replay those frames on the same clock, so a ghost walks — visibly, in
  the usual translucent blue — through exactly the part of the attempt where
  you were running, then freezes on its final pose.
- Pressing **G** (or dying) finalizes the recording at your exact current spot.
- If the level has ghost budget left, that recording becomes a ghost.
- You respawn at `Spawn`, and **all ghosts restart their replays from frame 0**
  in sync with your new attempt.
- When a ghost's replay ends, it **stays at its final spot** as a solid statue.
- Fall deaths are clipped to the last on-screen frame, so the ghost ends at the
  room edge instead of below the floor.
- Ghost budgets are automatic: level 1 → 0, level 2 → 1, … level 9 → 8.
- Once the budget is full, further deaths/give-ups respawn you without adding a
  ghost; the existing ghosts still replay.
- **Death/G resets the world**: buttons release, doors close, permanent latches
  clear. Ghosts and their recordings remain. Their replays re-trigger the world.
- **R** reloads the level and clears every ghost and attempt.

### Ghost collision layers

| Layer | Name | Used by |
| --- | --- | --- |
| 1 | World | Tiles, player, doors, hazards |
| 2 | Ghost Sensor | Ghosts, always active; buttons detect this |
| 3 | Ghost Solid | Ghosts after `solid_delay` (default 2 s) |

- A ghost presses buttons from the moment it touches them.
- After the solid delay, it can be stood on, wall-jumped off, and can push you.
- Ghosts do not collide with doors, hazards, exits, or each other.
- `solid_delay` is exported on each level root (`ghost_solid_delay`) and on the
  Ghost scene.

## Buttons and doors

### PressureButton

- `scenes/objects/pressure_button.tscn`.
- An `Area2D` pad that detects the player and ghosts.
- Emits `pressed_changed(bool)`, plus `pressed` and `released`.
- Place it with its origin on the floor line so the pad sits on the surface.
- It can be connected to custom scripts through the Signals panel.

### Door

- `scenes/objects/door.tscn`.
- A sliding `AnimatableBody2D` (16x32 by default) that opens upward.
- Inspector options:
  - **Buttons** — drag one or more pressure button nodes into this array.
  - **Open Mode** — `While Pressed` or `Permanently`.
  - **Require All Buttons** — for multi-plate doors.
  - **Slide Distance / Slide Time**.
- A single button can drive multiple doors by adding it to each door's array.
- Place the door so its bottom sits on the floor and it fills the doorway.

Level 2 is already wired as an example: its `Door` node has the
`PressureButton` node in its **Buttons** array. Open the scene and select the
door to see the link.

## Moving platforms

- `scenes/objects/moving_platform.tscn`.
- The root is an `AnimationPlayer`; `PlatformBody` is an `AnimatableBody2D`
  carrying the visual and collision.
- The **Move** animation keyframes `PlatformBody:position`; the first keyframe
  is also the platform's resting position (shown in the editor by a small tool
  script).
- Inspector options:
  - **Buttons** — drag one or more pressure buttons here.
  - **Require All Buttons**.
  - **Rewind Delay** (default 2 s) and **Rewind Speed**.
- Behavior:
  - While the pad is held, the looping animation plays.
  - On release, the platform freezes, waits `rewind_delay`, then reverses along
    the animation back to time 0 and stops.
  - Pressing the pad during the wait/rewind resumes forward from the current
    position.
  - Death/G immediately resets the platform to its first keyframe; R reloads it.
- The platform is an `AnimatableBody2D`, so it carries the player while riding.

### Editing a platform path

1. Select the platform instance (an `AnimationPlayer`).
2. Open the **Animation** panel and choose **Move**.
3. Select `PlatformBody`, move it, and insert position keyframes at the desired
   times.
4. Adjust the animation length and loop mode. The first key is the resting spot.
5. Tune **Rewind Delay / Rewind Speed** on the platform.

### Per-instance animations

The reusable scene contains a sample **Move** animation. To give a new instance
its own path:

1. Instantiate `moving_platform.tscn`.
2. Select the instance (the `AnimationPlayer`).
3. Make its animation library unique:
   - **Animation** panel → **Manage Animations** (disk icon) → **Make Unique**, or
   - Inspector → **AnimationMixer → Libraries** → right-click → **Make Unique**.
4. Edit the **Move** animation.

Level 3's ferry instance already has a unique, local animation library, so you
can edit its path without affecting the template. You can also duplicate the
level 3 ferry node as a starting point.

## Level 2: “Hold the Button”

- A pressure pad sits on the floor near the start.
- A full-height pillar divides the room; a door blocks the only passage.
- Step on the pad and the door opens; step off and it closes.
- The pad is too far from the door to reach while standing on it.
- Press **G** on the pad: your ghost records the walk, respawns you, then
  replays the walk and stops on the pad, holding the door open.
- Follow it through the doorway to the exit.
- Level 2 has exactly one ghost. The HUD shows `Ghosts 0 / 1` and a hint.

## Level 3: “Ghost Ferry”

- The floor has an 11-tile pit; the exit is on the right ledge.
- A pressure pad on the left ledge is linked to the moving platform's
  **Buttons** array.
- Press **G** on the pad. Your ghost replays the walk, holds the pad down, and
  starts the ferry.
- Board during the platform's left-dock hold, ride across, and step off at the
  right ledge.
- The platform has a 6-second loop: 2 s hold left, 1 s move right, 2 s hold
  right, 1 s move back.
- Level 3 has **2 ghosts**; one is enough to solve it.
- Hint: *“Leave a ghost on the pad to power the ferry.”*

Levels 4–9 are still empty bordered rooms, ready to design.

## Editing levels

1. Open a level scene, e.g. `scenes/levels/level_02.tscn`.
2. Select the `Solid` node (a `TileMapLayer`).
3. Open the **TileMap** panel and paint with left-click / erase with right-click.
4. Move the `Spawn` marker to change where the player and ghosts start.
5. Move the `Exit` area to change where the level ends.
6. Select the level root to edit:
   - `level_number` — also determines the ghost budget.
   - `level_count` — default 9.
   - `level_name` — shown in the HUD.
   - `hint` — optional on-screen tutorial text.
   - `ghost_solid_delay` — seconds before ghosts become solid.
7. Drag `scenes/objects/pressure_button.tscn`, `door.tscn`,
   `moving_platform.tscn`, and `hazard.tscn` into a level as needed.
8. Link a door by selecting it and dragging the button node into its **Buttons**
   array in the Inspector. Link a moving platform the same way.

The nine levels are **independent copies**. `level_base.tscn` is a clean bordered
room to duplicate. The player and every ghost start at the `Spawn` marker at
runtime.

## Hazards and falling

- `scenes/objects/hazard.tscn` is a flat red hazard Area2D.
- It kills only the living player; ghosts ignore it.
- Touching a hazard leaves a ghost at the contact spot and respawns you.
- Falling below the room (y > 320) also counts as a death. The ghost recording is
  clipped to the last on-screen frame.
- Levels 2 and 3 do not use hazards; they are there for later levels.

## Adding a level

1. Duplicate an existing level scene and save it as `level_10.tscn` (or any name).
2. Set `level_number` and `level_count` on the root in the Inspector.
3. Open `scenes/main.tscn`, select `Main`, and add the new scene to the `levels`
   array in the Inspector. Reorder the array to change the order.
4. The completion overlay appears after the last entry in the array.

## Tuning

Select `Player` in `scenes/player/player.tscn` for the movement exports:

- **Run** - speed, acceleration, air control
- **Jump** - jump speed, gravity, fall speed, coyote/buffer times
- **Dash** - speed, duration, freeze frames, end speed, dashes per airtime
- **Wavedash** - horizontal boost speed and boost-carry time
- **Wall** - wall slide/grab speeds, wall jump, scamper speed and distance
- **Animation** - `walk_speed_threshold` (below it the idle cycle plays) and
  `idle_fps` (idle playback speed, default 6)

Ghost, door, and platform tuning:

- Level root: `ghost_solid_delay`.
- Door: `slide_distance`, `slide_time`, `open_mode`, `require_all_buttons`.
- Ghost scene: default `solid_delay`.
- Moving platform: `buttons`, `require_all_buttons`, `rewind_delay`,
  `rewind_speed`, `animation_name`.
- Player: `scamper_distance` defaults to 34 px (about two 16 px tiles).

## Project layout

```
assets/                 Flat-colour PNGs and the prepared cat walk/idle frames
resources/              graybox_tileset.tres, cat_sprite_frames.tres
scenes/
  main.tscn             Level loader / progression
  player/player.tscn
  objects/
    exit.tscn
    ghost.tscn          Recorded replay body (AnimatedSprite2D, blue tint)
    pressure_button.tscn
    door.tscn
    moving_platform.tscn Keyframed button-powered platform
    hazard.tscn
  ui/hud.tscn           Level / ghost / hint labels
  ui/main_menu.tscn     Title screen
  ui/pause_menu.tscn    In-level pause
  ui/level_select.tscn  Played-level picker
  ui/options_menu.tscn  Display/audio + resets
  ui/keybinds_menu.tscn Rebinding screen
  world3d/
    pseudo_3d.tscn      Reusable 3D backdrop (SubViewport + camera + light)
    floor.gdshader      World-tiled, distance-faded ground shader
  levels/
    level_base.tscn     Bordered template room
    level_01..09.tscn   Independent levels; 02 and 03 are showcases
scripts/
  game_state.gd         Autoload: save, progress, options, keybinds
  player.gd             Movement, respawn, landed/dashed signals
  level.gd              Recording, ghosts, death, world reset, HUD
  ghost.gd              Playback, solid delay, statue
  pressure_button.gd
  door.gd
  moving_platform.gd    Button-driven animation, rewind, reset
  hazard.gd
  pseudo_3d.gd          Builds the 3D terrain/floor, lights, particles
  main.gd               Shell: menus, level routing, pause
  hud.gd                Level / ghost / hint labels
  main_menu.gd / pause_menu.gd / level_select.gd
  options_menu.gd / keybinds_menu.gd
tools/
  make_graybox_assets.py
  prepare_cat_animation.py  Trims/scales hand-drawn cat animation frames
```

## Graybox assets

`tools/make_graybox_assets.py` regenerates the flat-colour textures with Pillow:

```bash
python3 tools/make_graybox_assets.py
```

The TileSet points at `assets/tiles/tile_gray.png`. If you replace that image,
Godot reimports it and the tiles update automatically. Keep the 16x16 size (or
update the TileSet's texture region size) if you change it.

The flat cat texture (`assets/sprites/cat_graybox.png`) is drawn facing right and
is 20x12. The player no longer draws it, but it is still the footprint the
animations are prepared against: a 90-degree rotation makes it exactly match the
12x20 collision box, and the animation frames keep their paws on the same line.

The cat is hand-drawn, so its frames are prepared at **4x** (80x64) to stay crisp
on high-resolution displays. The `AnimatedSprite2D` on the player and ghosts is
scaled by **0.25** so the footprint is still the 20x16 logical size. If you push
the display resolution much higher, regenerate at a larger `--scale` and update
the sprite scale to match.

### Cat animation frames

Both cycles live in `resources/cat_sprite_frames.tres`: `idle` is the 9-frame
idle cycle and `walk` is the 10 hand-drawn walk frames. To replace or add frames:

1. Put the source PNGs in `assets/sprites/cat_<state>_anim/`, drawn facing right.
2. Run `python3 tools/prepare_cat_animation.py <state> --scale 4` (e.g. `walk`).
   It crops the transparent padding, scales every frame by the same factor, and
   writes **80x64** frames to `assets/sprites/cat_<state>/` with 8 px under the
   paws so the feet line up with the graybox sprite.
   Add `--align shared` when the body stays put and only a limb moves (the idle
   cycle swishes the tail): every frame is then cropped with one common window,
   so the body cannot drift sideways as the limb changes the frame's width.
3. Add them to the animation in the SpriteFrames editor, or edit
   `cat_sprite_frames.tres`.

`scripts/player.gd` plays `walk` only while the cat is on the ground and moving;
every other state uses `idle` until it gets its own animation. The idle playback
speed is the Player's `idle_fps` export (default 6, in **Animation**), applied to
the shared SpriteFrames when the player is ready.

## Pseudo-3D backdrop

Each level instances `scenes/world3d/pseudo_3d.tscn`. At runtime it:

1. Reads the level's `Solid` `TileMapLayer`, greedily merges the tiles into
   rectangles, and extrudes each into a 3D slab.
2. Places a large textured **floor** plane at the ground line, extending far
   behind and to the sides of the room, and fades it out with distance so the
   orthographic camera has a soft horizon.
3. Renders the result into a `SubViewport` shown *behind* the 2D canvas.

Because the camera is tilted, the 3D floor projects a few pixels higher than the
2D floor line. `Pseudo3D` lifts the cat by that amount (`Player.ground_offset_px`)
so it stands on the floor rather than the extruded wall face, and restores the
flush offset when the 3D is turned off.

By default the terrain slabs extrude **straight back** (`Pseudo3D.terrain_skew`
= `(0, 0)`). A non-zero `terrain_skew` leans them diagonally for a fake 3/4
effect — their front faces stay aligned with the 2D tile art. There is also a
`camera_yaw_degrees` knob, but a yaw tilts the flat play area, so it is left at
`0` by default.

The 2D game — player, ghosts, buttons, doors, platforms, hazards, HUD — is drawn
on top and is completely unchanged, so the 3D is purely visual depth, lighting
and atmosphere. Edit a level's tilemap in the GUI as always; the 3D rebuilds on
run.

### Lighting, fog and particles

- A warm **key** `DirectionalLight3D` (shadows optional), a cool **fill**
  `DirectionalLight3D`, and a warm `OmniLight3D` that follows the player.
- Depth **fog**, **glow** and ACES tonemapping.
- Ambient **dust** motes (`CPUParticles3D`) across the room, plus one-shot bursts
  when the player lands or dashes (driven by the player's `landed` / `dashed`
  signals).

Everything is exported on the `Pseudo3D` node, so tune it in the Inspector:
camera pitch/distance, terrain depth/colour, floor size/tint/fade, noise,
ambient, sun, fill light, player light and particles.

The 3D is rendered at **4x** the room size (`Pseudo3D.render_scale`) and scaled
back down, so it stays crisp at the 1920x1080 window; lower it for weaker
hardware.

### Floor texture

The floor uses a grayscale noise texture generated at runtime
(`FastNoiseLite` → `NoiseTexture2D`, random seed). To use a real grass texture
later, drop it into the **Floor Texture** slot on the `Pseudo3D` node — no code
change needed.

### Turning it off / web notes

- Uncheck **Enabled** on the `Pseudo3D` node, or set the project setting
  `pseudo_3d/enabled` to `false`, to fall back to plain 2D (useful on low-end
  browsers).
- The whole effect is built for the **Compatibility** renderer (the only one that
  exports to the web): CPU particles only, few lights, and no
  SSAO/SSR/GI/volumetric fog. A `Web` export preset is included; install the web
  export templates in Godot to build it.

## Menus, saving and controls

The game opens on a **main menu**. Screens are plain default Godot `Control`s
with no background or theme, in `scenes/ui/`:

- **Main menu** — New Game (clears progress, starts at level 1) · Load Game
  (resumes the saved level) · Level Select · Options · Quit (hidden on the web
  build).
- **Pause menu** (Esc while in a level) — Resume · Rebind Controls · Reset Level
  · Quit to Level Select · Quit to Main Menu · Quit Game.
- **Options** — Fullscreen · V-Sync · Volume · Rebind Controls · Reset Keybinds ·
  Reset Save.
- **Rebind Controls** — one row per action; click a row, then press a key.
  **Reset Keybinds** restores the project defaults.
- **Level Select** — every level is listed; already-played levels are enabled,
  the rest are disabled.

**Saving** is handled by the `GameState` autoload (`scripts/game_state.gd`):
played levels, the current level, display/audio options and keybindings all live
in `user://save.cfg`. On the web that file lives in the browser's IndexedDB.

**Pausing** sets `get_tree().paused`, which freezes the player, the level
recording and every ghost (replay frame, elapsed time and solid delay), so time
spent in the pause menu does not affect ghost timing. `Main` and the menus run
with `PROCESS_MODE_ALWAYS`; the level subtree is `PROCESS_MODE_PAUSABLE`.

## Repository

https://github.com/AJS1597/deja-mew
