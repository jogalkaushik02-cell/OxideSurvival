# Ember Isle

An original, offline, single-player island survival prototype for **Godot 4.4–4.7**.
It is inspired by the *feel* of Oxide: Survival Island, but contains no code, assets,
names or data from `OXIDE.apk`. Everything is GDScript, the renderer is
**GL Compatibility**, and the game is designed for **landscape Android** with a
touch-first HUD.

The project is a complete vertical slice: gather, craft, build, cook, fight wolves,
survive hunger/thirst/warmth, save and continue.

> **Validation status:** all 16 scripts pass a Godot-aware static analyzer with
> 0 errors and 0 warnings, and a project audit confirms every `res://` reference,
> scene ID and autoload. It has **not** been play-tested inside Godot in this
> environment (no Godot binary was available), so first import on your device is
> the real runtime test.

---

## Requirements

- Godot **4.4 or newer** (4.7 recommended), standard GDScript build. C# is not used.
- Android 5.0+ device with OpenGL ES 3.0 / OpenGL 3.3 support.
- No plugins, no network access, no paid assets, no external services.
- Project size: about 1.7 MB.

The project already sets:

- `renderer/rendering_method="gl_compatibility"`
- `window/handheld/orientation=0` (landscape)
- `window/stretch/mode="canvas_items"`, `aspect="expand"`
- all required input actions, including `sprint`

---

## What is in the game

- Procedural island terrain, beaches, ocean, scattered trees/rocks/crystals, and a
  day–night cycle with a moving sun and moon.
- Third-person player with walk/sprint, jump, camera drag, attack and interact.
- Health, hunger, thirst and warmth; night and cold drain warmth, food and water
  restore it.
- Six-slot hotbar, stackable inventory and tool selection.
- Harvestable trees, rocks, bushes and crystal nodes with tool bonuses and respawn.
- Tabbed crafting: Tools, Survival and Build.
- Grid-snapped building: campfire, wall, door and floor; rotate, place, cancel,
  open/close doors, and upgrade walls/doors with a hammer.
- Wolves with wander/chase/attack/death behaviour and animated GLB support.
- Campfire light, warmth, crackling audio and raw-meat cooking.
- JSON save with atomic write, backup, autosave every 45 s, save on app pause/close,
  continue, respawn and full island reset.
- Touch HUD plus keyboard/mouse fallback.
- All sound effects and ambience are synthesised at runtime; there are no audio files.

---

## Run it on Android — tap by tap

The Android editor is usable on a phone, but its **editor UI** is not optimised for
touch. A Bluetooth keyboard/mouse helps while importing; the game itself is fully
touch-controlled.

### 1. Install the Godot Android editor

1. Open **https://godotengine.org/download/android/** in the device browser.
2. Download the **arm64** APK for Godot **4.4 or newer** (4.7 recommended).
3. Open **Downloads** in your file manager and tap the `Godot_v..._android_editor.apk`.
4. If Android blocks it, tap **Settings → Allow from this source**, then **Install**.
5. Open **Godot**.
6. When prompted, allow **All files access**. If the prompt does not appear:
   **Settings → Apps → Godot → Permissions → Files and media → Allow management of
   all files**.

### 2. Put the project on the device

Use either method:

**A. Folder (simplest)**

1. Copy the whole `OxideSurvival` folder to `Documents/OxideSurvival`.
2. Confirm that `Documents/OxideSurvival/project.godot` exists.

**B. ZIP**

1. Copy `OxideSurvival.zip` to `Downloads`.
2. Keep the ZIP in Downloads; the editor will unpack it.

### 3. Import the project

1. In the Godot **Project Manager**, tap **Import**.
2. Tap the **Browse** / folder icon.
3. Navigate to `Documents/OxideSurvival/project.godot` and select it.
   - For the ZIP: select `Download/OxideSurvival.zip` instead.
4. If you selected the ZIP, set **Install Path** to an empty folder such as
   `Documents/OxideSurvival`.
5. Tap **Import & Edit**.
6. Wait for the import bar to finish. Godot imports 21 `.glb` models the first time;
   this can take a minute on a phone.
7. If the editor opens an empty screen, open the **FileSystem** dock, go to
   `scenes/`, and double-tap `Main.tscn`.

### 4. Play

1. Tap the **Play** button (▶) at the top-right.
2. If asked which scene to run, choose **Main.tscn** / **Select Current**.
3. Turn the device to **landscape**.
4. On the title screen tap **NEW GAME**.
5. The first seconds are safe: gather wood and stone, craft a hatchet, then a spear
   before night.

### 5. Stop / resume

- **MENU** pauses, saves, offers **SAVE**, **RESET ISLAND**, **TITLE** and **QUIT**.
- Closing the app or backgrounding it triggers a save automatically.
- On the title screen, **CONTINUE** is enabled when a save exists.

---

## Run it on desktop (quick check)

1. Open Godot 4.4+ → **Import** → select `project.godot` → **Import & Edit**.
2. Press **F5**.
3. Use the keyboard/mouse controls below.

---

## Controls

### Touch

| Control | Action |
| --- | --- |
| Left virtual stick | Move |
| Drag anywhere on the 3D view | Look / turn camera |
| **ATTACK** | Swing the held tool |
| **USE** | Interact (harvest, cook, door, upgrade) |
| **JUMP** | Jump |
| Hotbar buttons / **1–6** | Select hotbar slot |
| **CRAFT** | Open crafting tabs |
| **BUILD** | Open the build palette |
| **EAT** | Consume the best food |
| **HEAL** | Use a bandage |
| **MENU** | Pause / save / reset / quit |
| **ROTATE** | Rotate the build ghost 90° |
| **PLACE** | Place the current build piece |
| **CANCEL** | Leave build mode |

### Keyboard and mouse

| Input | Action |
| --- | --- |
| **W A S D** | Move |
| **Shift** | Sprint |
| **Space** | Jump |
| **F** or left click | Attack |
| **E** | Interact |
| **C** | Crafting |
| **B** | Build palette |
| **1–6** | Hotbar slot |
| **Right mouse drag** | Look / turn camera |
| **Esc** | Close modal / pause |

---

## First-session tips

1. Punch trees and rocks with your hands until you can craft a **Stone Hatchet**
   (3 wood, 2 stone, 2 fiber).
2. Craft a **Stone Pickaxe** (3 wood, 3 stone, 2 flint, 1 fiber) for rock and crystal.
3. Craft a **Hunting Spear** (4 wood, 2 stone, 2 flint, 2 fiber) before the first night.
   Wolves hit hard at melee range.
4. Build a **Campfire** (6 wood, 8 stone) for warmth and light. Kill a wolf, then
   **USE** the campfire with raw meat to cook it.
5. Drink and eat before the bars empty. Warmth falls at night; stand near a fire.
6. A **Builder's Hammer** (4 wood, 3 stone) upgrades placed walls and doors with stone.

---

## Project layout

```text
project.godot                 Autoloads, input map, renderer, Android settings
icon.svg                      Original project icon
default_bus_layout.tres       Master / SFX / Ambient buses
scenes/
  Main.tscn                   Root: World, Player, BuildSystem, HUD
  World.tscn                  World generator host
  Player.tscn                 CharacterBody3D + camera rig + hand
  HUD.tscn                    HUD host (UI is built in hud.gd)
  Enemy.tscn                  Wolf host
  ResourceNode.tscn           Harvestable node host
  Campfire.tscn               Placeable fire host
  BuildPiece.tscn             Wall / door / floor host
scripts/
  main.gd                     Session flow, save/load, autosave, death, reset
  player.gd                   Movement, camera, needs, combat, interaction
  world_generator.gd          Island mesh, ocean, sky, scatter, wolves
  hud.gd                      Touch HUD, crafting, pause, death, title, build UI
  inventory.gd                Items, stacks, hotbar
  crafting.gd                 Recipe database
  building_system.gd          Ghost, snapping, costs, persistence
  resource_node.gd            Trees, rocks, bushes, crystals, respawn
  enemy_ai.gd                 Wolf state machine and combat
  save_manager.gd             Atomic JSON save / backup / clear
  audio_manager.gd            Runtime-synthesised AudioStreamWAV sounds
  model_library.gd            GLB registry, caching, fit/centre helpers
  build_piece.gd              Wall/door/floor behaviour and upgrades
  campfire.gd                 Fire, warmth, cooking
  touch_input.gd              Touch action queue and look delta
  touch_joystick.gd           Virtual stick control
shaders/water.gdshader        Animated ocean with material fallback
assets/models/                21 CC0 GLB models
```

---

## Assets, sources and fallbacks

All models are **CC0-1.0** low-poly assets by **Quaternius**
(https://quaternius.com), downloaded from the public Quaternius showcase mirror:
`https://github.com/trebeljahr/quaternius-showcase/tree/main/public/glb`.
Local filenames were normalised for the project.

| Local file | Source file / pack | Used for |
| --- | --- | --- |
| `tree_oak.glb` | `nature_pack/CommonTree_1.glb` | Oak trees |
| `tree_pine.glb` | `nature_pack/PineTree_1.glb` | Pine trees |
| `tree_palm.glb` | `nature_pack/PalmTree_1.glb` | Palm trees |
| `tree_stump.glb` | `nature_pack/TreeStump.glb` | Spare prop |
| `rock_stone.glb` | `nature_pack/Rock_1.glb` | Stone nodes |
| `rock_moss.glb` | `nature_pack/Rock_Moss_1.glb` | Mossy rock nodes |
| `rock_dark.glb` | `nature_pack/Rock_4.glb` | Dark rock nodes |
| `ore_crystal.glb` | `rpg_items_pack/Crystal2.glb` | Blue crystal nodes |
| `ore_crystal_b.glb` | `rpg_items_pack/Crystal3.glb` | Violet crystal nodes |
| `wolf.glb` | `animals_pack/Wolf.glb` | Wolves (Idle/Walk/Gallop/Attack/HitReact/Death clips) |
| `campfire.glb` | `survival_pack/Bonfire_Fire.glb` | Campfire |
| `tool_hatchet.glb` | `medieval_weapons_pack/Axe_Small.glb` | Held hatchet |
| `tool_pickaxe.glb` | Quaternius Tools Pack `Pickaxe_Stone` | Held pickaxe |
| `tool_spear.glb` | `medieval_weapons_pack/Spear.glb` | Held spear |
| `tool_hammer.glb` | `medieval_weapons_pack/Hammer_Small.glb` | Held hammer |
| `torch.glb` | `survival_pack/WoodenTorch_Fire.glb` | Held torch |
| `wood_log.glb` | `survival_pack/WoodLog.glb` | Spare prop |
| `barrel.glb` | `medieval_village_pack/Barrel.glb` | Spare prop |
| `crate.glb` | `medieval_village_pack/Crate.glb` | Spare prop |
| `bandage.glb` | `survival_pack/Bandages.glb` | Spare prop |
| `held_rock.glb` | `nature_pack/Rock_2.glb` | Spare prop |

The stone pickaxe was fetched from:
`https://static.poly.pizza/da91e155-332b-459d-86c2-66149fd05604.glb`
(Quaternius Tools Pack, CC0).

### Restoring an asset

1. Download the source `.glb` from the mirror path above.
2. Rename it to the **local file** name in the table.
3. Put it in `assets/models/`.
4. In Godot: **Project → Reload Current Project** (or reopen the project) and wait
   for the import to finish.

`scripts/model_library.gd` holds the complete `PATHS` registry if you add or rename
models.

### Fallback behaviour (important)

Every model lookup is optional:

- `Models.instance_model()` returns `null` if the file is missing, failed to import,
  or is not a `PackedScene`.
- Trees, rocks, bushes, crystals, the wolf, the campfire and every held tool then
  build themselves from procedural primitives (cylinders, spheres, boxes).
- A missing `.glb` can never crash the game or block a save.
- The water shader falls back to a translucent `StandardMaterial3D` if the shader
  cannot compile.
- There are **no audio files**: all SFX/ambience are generated into
  `AudioStreamWAV` buffers at startup.

The six spare props are registered but not currently spawned; they are safe to keep
for future content or delete.

---

## Saves

- Path: `user://savegame.json` (app-private storage on Android).
- Temp/backup: `savegame.tmp` and `savegame.bak`.
- Autosave every **45 seconds** while a session is active.
- Also saves when the app is paused/backgrounded or the window is closed.
- A dead player is not autosaved, so reloading a save cannot trap you in a death loop.
- **RESET ISLAND** in the pause menu clears the save and generates a fresh island.

To back up on Android, use the editor's **FileSystem** dock or a file manager with
access to the app's private folder. The exact `user://` path depends on whether you
run from the editor or from an exported APK.

---

## Building a standalone APK

### Recommended: export from desktop Godot

1. Install Godot 4.4+ (standard, not .NET) and its **Export Templates**.
2. Open the project, then **Project → Export → Add… → Android**.
3. Set a unique **Package Name**, for example `com.example.emberisle`.
4. Keep **Use Gradle Build** off for the simplest debug APK; Godot creates a debug
   keystore automatically.
5. **Export Project…**, choose a path, then install the APK on the device.
6. The game requests no permissions and uses no network.

### On-device Android editor

The Android editor can run the project without any export setup. For a standalone
APK, use **Project → Export**; a Gradle build additionally needs the **Godot Android
Build Environment (GABE)** app and export templates. Exporting from desktop is more
reliable on a phone-only workflow.

---

## Validation performed

- `@gdscript-analyzer/wasm` 0.6.1 with the Godot 4 extension API:
  **0 errors, 0 warnings** across all 16 gameplay scripts.
- Custom audit:
  - balanced brackets/parentheses in every script;
  - 48 `res://` references all exist;
  - all 8 scene `load_steps` and node IDs valid;
  - 6 autoloads resolve;
  - 18/18 required files present.
- All 21 GLBs have valid glTF 2.0 headers and matching chunk lengths.
- Wolf GLB contains `Idle`, `Walk`, `Gallop`, `Attack`, `HitReact`, `Death`.

Not validated here: Godot's actual import pipeline, shader compilation and a live
playthrough. Those require the Godot editor on a device or desktop.

---

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| Models are pink or invisible | Wait for the import bar; then **Project → Reload Current Project**. Check **Output** for import errors. |
| Every model is missing | The game still runs on procedural fallbacks. Re-import `assets/models/`. |
| Touch buttons do not respond | Start a game first; the title/pause overlays intentionally block gameplay input. |
| Build ghost stays red | Aim at flatter ground, keep clear of trees/wolves, and make sure you can afford the piece. |
| Wolves kill you at night | Craft a spear early, fight near a campfire, and use **EAT/HEAL** before engaging. |
| `CONTINUE` is greyed out | No valid save exists yet; start **NEW GAME**. |
| Android editor cannot see the folder | Move the project under `Documents` or `Downloads` and grant **All files access**. |
| Editor is slow | Use the Compatibility renderer (already set), close background apps, and prefer 4.4/4.5 stable on low-end phones. |

---

## Credits and licence

- **Game code, UI, procedural audio and design:** original work for this project.
- **3D models:** Quaternius, CC0-1.0 — https://quaternius.com — sourced via
  https://github.com/trebeljahr/quaternius-showcase (CC0 pack licences listed in
  that repository's `LICENSES.md`).
- **Engine:** Godot Engine, MIT — https://godotengine.org.
- **Inspiration:** Oxide: Survival Island. This is an original homage; no assets or
  code from `OXIDE.apk` are used.

Personal, offline use. Do not redistribute the Quaternius models under a different
licence; CC0 permits commercial and non-commercial use, but credit is appreciated.
