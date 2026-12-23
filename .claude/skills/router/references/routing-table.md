# Full routing table — every authored skill

## Contents

- [Engine skills](#engine-skills): [Godot](#godot-skillsgodot-target-godot-48--read-after-projectgodot-is-detected)
- [Disciplines](#disciplines-skillsdisciplines--cross-engine-concepts)
- [Genres](#genres-skillsgenres--whole-game-templates)
- [Workflows](#workflows-skillsworkflows--process--shipping-engine-independent)
- [Keyword traps with no owner](#keyword-traps-with-no-owner)
- [Binding gaps](#binding-gaps-be-honest-do-not-fabricate-a-skill)

The exhaustive `task → category → skill` lookup the router body summarizes. Every name here is
a real folder at `skills/<category>/<name>/SKILL.md`. Trigger words (`says:`) and file signals
(`files:`) are the cues that should select each skill. `*` in a binding is filled with the
**target** engine. See "Binding gaps" if it lacks a specialist. When two skills match, start
with the current problem. The last column lists possible companions. Add one when its
part of the work comes up.

## Engine skills

### Godot (`skills/godot/`, target Godot 4.8) — read after `project.godot` is detected

| Skill | Pick it when the request says / file signal |
|-------|---------------------------------------------|
| `godot-gdscript` | "GDScript", static typing, "Cannot infer the type", `@export`/`@onready`, `await`, porting 3.x code; `*.gd` |
| `godot-nodes-scenes` | "scene", "instance a scene", spawning bullets/enemies, autoloads, "Node not found", "previously freed instance", broken `res://` paths or uids; `*.tscn` |
| `godot-signals-groups` | "signal", "emit", "connect", "already connected", handler fires twice, groups, `call_group`, event bus, porting `connect("sig", self, "method")` |
| `godot-2d-movement` | "2D movement", `CharacterBody2D`, `move_and_slide`, top-down 8-direction, slopes, one-way platforms, `is_on_floor()` always false |
| `godot-tilemap` | "tilemap", "tileset", terrain autotiling, `TileMapLayer`, "TileSet in code", `tile_map_data`, `set_cell`/`local_to_map`, porting `TileMap`; tileset `*.tres` |
| `godot-physics` | "RigidBody", "Area2D", `body_entered` never fires, "collision layer/mask", "raycast hits itself", Jolt (2D + 3D) |
| `godot-ui-control` | Godot UI, "Control node", anchors, Containers, Theme/StyleBox, focus neighbours, panel swallows clicks |
| `godot-animation` | `AnimationPlayer`, `AnimationTree`, `travel()` does nothing, `AnimatedSprite2D`, `Tween`, "Animation not found" |
| `godot-shaders` | "Godot shader", "gdshader", `SHADER ERROR`, "headless shader compile", ShaderMaterial uniforms from GDScript; `*.gdshader` |
| `godot-3d-essentials` | "3D", `Camera3D`, `WorldEnvironment`, scene renders black or washed out, invisible mesh, `GridMap`; `Node3D` |
| `godot-resources` | "custom Resource", items/stats as data, `.tres`, editing one enemy changes all (`duplicate_deep()`), `ResourceLoader` |
| `godot-audio` | Godot audio, `AudioStreamPlayer`, audio bus, volume slider in Godot, sound silent/cut off/not looping |
| `godot-multiplayer` | "multiplayer", ENet host/join, `@rpc`, `rpc_id()`, `MultiplayerSpawner`/`MultiplayerSynchronizer`, state not syncing |
| `godot-export` | "export Godot", export presets, "No export template found", blank web build, `SharedArrayBuffer`, export in CI; `export_presets.cfg` |
| `godot-csharp` | "Godot C#", "GodotSharp", `[Export]`/`[Signal]`, porting GDScript to C#; `*.cs` + `*.csproj` in a Godot project |
| `godot-gdscript-headless-testing` | "headless test", Godot tests in CI, GitHub Actions for `.gd` tests, `godot --headless --script`, run exits 0 despite `SCRIPT ERROR` |

## Disciplines (`skills/disciplines/`) — cross-engine concepts

| Concept skill | `says:` triggers | Pairs with (engine API skill) |
|---------------|------------------|-------------------------------|
| `create-game-assets` | art direction, style guide, sprite/sprite sheet, pixel art, tileset art, texture, icon, AI-generated art, fake transparency, Steam AI disclosure | engine importer/rendering skill; installed `imagegen` for raster generation when available |
| `game-visuals` | lighting, “make it sparkle”, wet streets, color bleeding between surfaces, ray tracing, soft shadows, atmospheric depth, realistic vs stylized rendering | `godot-3d-essentials` for a relevant API. For a known technical bug start with the matching specialist. |
| `game-ai` | enemy/NPC AI, FSM/state machine, patrol and chase, steering, A* pathfinding, perception ("sees through walls"), stuck on corners, FSM vs BT vs utility vs GOAP choice | Godot nav (`godot-nodes-scenes` + `godot-physics`) |
| `ai-behavior-trees-utility-ai` | behavior tree code (engine-neutral), blackboard, reactive composites, selector/sequence/parallel, decorator, utility AI, response curve, consideration, AI restarts its action every frame or flip-flops | `game-ai` (model choice) |
| `procedural-gen` | procedural generation, seeded RNG, dungeon generator, rooms and corridors, BSP, cellular caves, wave function collapse (WFC), Perlin/simplex noise terrain, loot tables, same seed gives different maps | engine tilemap/grid: `godot-tilemap` / `godot-3d-essentials` |
| `dialogue-systems` | dialogue system, branching dialogue, Yarn Spinner, Ink, conversation tree, bark triggers, dialogue dead-ends; `*.yarn`/`*.ink` | engine UI: `godot-ui-control` |
| `save-systems` | save/load (route here first), save slots, continue button, autosave, atomic writes, corrupt saves after a crash, saves broken after a patch, versioned migration; `save*.json`/`*.sav` | Godot IO / engine serialization |
| `audio-design` | mixing, bus layout, volume sliders in decibels, loudness, ducking, adaptive music, repetitive footsteps, beat sync design, mix clips or pumps | `godot-audio` / Unity AudioMixer / FMOD/Wwise |
| `shader-programming` | how an effect works (dissolve, outline, fresnel rim, post effects), GLSL ↔ HLSL porting, specks or mobile shimmer; `*.shader`/`*.hlsl`. One-engine shader work needs only the engine skill. | `godot-shaders` |
| `physics-tuning` | jitter, tunnelling, "objects pass through walls", fixed timestep and interpolation, CCD, damping, solver iterations, collision layer matrix, floaty physics | the engine physics skill: `godot-physics` |
| `level-design` | level layout, greybox/blockout a level, player metrics, key and ability gating, soft-lock check, metroidvania gates, pacing, players get lost | `godot-tilemap` / `godot-3d-essentials` (GridMap) |
| `input-systems` | input mapping, named actions, rebind menu with conflict checks, controller support, stick deadzone/drift, WASD on AZERTY, dropped press, generic input buffering | Godot InputMap |
| `game-feel` | game feel, juice, trauma screen shake, hit-stop, eased tweens, squash & stretch, knockback, "flat", "weightless", "make it punchy" | engine animation/tween (`godot-animation`) + `camera-systems` (follow) + `audio-design` |
| `camera-systems` | camera follow, deadzone, look-ahead, camera bounds, third-person orbit, first-person look, split-screen, Cinemachine 3, camera lag/jitter, clips through walls | `godot-2d-movement`/`godot-3d-essentials` / Unity Cinemachine 3 / Godot `Camera2D`/`Camera3D` |
| `game-ui-ux` | HUD, health bar, main/pause/settings menu, inventory screen layout, anchors, UI scaling, ultrawide/phone breakage, safe area, gamepad focus, event-driven HUD, accessibility minimums | `godot-ui-control`. For a single widget API fix, start with the engine guide. |
| `performance-optimization` | low FPS, stutter on first use, phone slows after minutes, CPU or GPU limits, draw calls, pooling, GC spikes, profiling | Profile in the target engine. Add `game-visuals` to preserve a look, `physics-tuning` for a simulation issue. |

## Genres (`skills/genres/`) — whole-game templates

| Genre skill | `says:` triggers | composes (bind `*` to the detected engine) |
|-------------|------------------|---------------------------------------------|
| `platformer` | platformer, Mario- or Celeste-like, jump feel, **coyote time, jump buffer, variable jump height** (owner), fall gravity, corner correction, wall jump, one-way platforms, checkpoints, teaching jumps and dashes, "floaty" or "laggy" jump | engine movement (`godot-2d-movement`) + `level-design` + `camera-systems` + `game-feel` |
| `roguelike` | roguelike, roguelite, NetHack- or Hades-style, run structure, permadeath, meta-progression, seeded/daily runs, turn order, field of view, runs feel cheap | `procedural-gen` (generation and loot tables) + `godot-tilemap` + `game-ai` + `save-systems` (run vs meta saves) |
| `rpg` | RPG, JRPG, Diablo-style looter, stats with modifiers, XP curve, damage formula, items, equipment slots, rarity, affixes, quests, stats wrong after unequipping | `godot-resources` + `dialogue-systems` + `save-systems` + `game-ui-ux` |
| `fps-shooter` | FPS, Doom- or Counter-Strike-like, hitscan vs projectiles, time-to-kill, damage falloff, recoil, ADS sensitivity, lag-compensated hits, guns feel weak, shots not registering | `godot-3d-essentials` + `input-systems` + `game-ai` + `camera-systems` + `game-feel` |
| `tower-defense` | tower defense, Bloons- or Kingdom Rush-like, lane/maze pathing, wave pacing, targeting priority, armoured/flying counters, gold economy, late waves impossible or trivial | `game-ai` + `godot-2d-movement`/engine movement + `level-design` + `game-ui-ux` |
| `card-game` | card game, deckbuilder, **roguelike deckbuilder** (owner), Slay the Spire- or Balatro-like, TCG, effect interpreter, trigger stack, seeded shuffle, cards duplicate | `godot-resources` + `game-ui-ux` + `godot-ui-control` (engine UI) |
| `visual-novel` | visual novel, VN, dating sim, routes and endings, save-anywhere, backlog, skip read-only, typewriter text, Ren'Py; `*.rpy` | `dialogue-systems` + `save-systems` + `game-ui-ux` |
| `survival-crafting` | survival game, Minecraft-, Valheim- or Don't Starve-like, gathering, crafting recipes, tech tree, carry weight, spoilage, hunger, temperature, base building | `save-systems` + `godot-resources` + `procedural-gen` + `game-ui-ux` |
| `puzzle` | puzzle game, match-3 cascades, Sokoban, nonogram/Picross, Sudoku, unique solution, exact undo, solver-checked levels, unsolvable level | `godot-tilemap` + `level-design` + `game-feel` |

Plain "inventory" belongs to neither genre alone: items, equipment and rarity go to `rpg`;
gathering, stacks, weight, spoilage and recipes go to `survival-crafting`. Ask if the request
gives no detail.

## Workflows (`skills/workflows/`) — process & shipping, engine-independent

| Workflow skill | `says:` / `files:` triggers |
|----------------|------------------------------|
| `game-jam` | game jam, 48-hour game, Ludum Dare, GMTK, Global Game Jam, Brackeys, itch.io jam, jam rules, "we're behind, what do we cut" |
| `game-loop` | "make me a game", "surprise me", "build and playtest it yourself", autonomous game iteration, Ultra effort. Leads whole-game delivery and calls specialists one phase at a time. Frame loops and single fixes stay with the engine. |
| `prototype-fast` | "prototype this", "just get something playable to test an idea", "rough it in", "is this fun", greybox a mechanic, keep or kill the prototype |
| `steam-publish` | publish on Steam, SteamPipe, depots, `app_build` `.vdf`, `steamcmd` upload, ContentBuilder, beta branch, SetLive, store review, Coming Soon, Steam Deck Verified, "Failed to get application info"; `steam_appid.txt` |
| `itch-publish` | upload to itch, `butler push`, channels, HTML5 game downloads instead of playing, blank or 403 web build, "invalid target", `--userversion`; `.itch.toml` |
| `game-docs` | GDD, game design doc, spec out / write up a feature, update or sync the GDD or design docs, record a design decision, split a GDD into features; an existing GDD (`GDD.md`, `features/*/design.md`). Only when asked for docs or a GDD already exists, never for a plain "make a game" |

## Keyword traps with no owner

Use project evidence and the relevant vendor documentation. Explain the gap when it matters.

- **Steamworks SDK in game code** (`SteamAPI_Init`, achievements, stats, overlay, lobbies, Steam
  Input): use the engine binding — GodotSteam. `steam-publish` covers uploads only.

## Binding gaps (be honest; do not fabricate a skill)

For a **custom, proprietary, in-house, or unsupported engine**, keep the engine and use the
router's `custom-engines.md` reference. Load the relevant genre/discipline skills; replace
catalog engine bindings with verified project APIs. Engine-specific names in composition
tables are examples, not mandatory dependencies for portable genre systems.

The collection does not yet have a skill for every engine × concept. Several cross-cutting
concerns are now covered **engine-neutrally** by disciplines that pair with any detected engine —
camera work (`camera-systems`), HUD/menus (`game-ui-ux`), juice/feedback (`game-feel`), and
performance (`performance-optimization`) — so those are no longer gaps; bind them on top of the
engine. The remaining true gaps are engine-specific primitives. When a genre binding names a slot
the detected engine lacks, load the closest skill(s) and **state the gap** plainly:

- **No Godot particles skill.** `GPUParticles2D/3D` node setup is not covered; `godot-shaders`
  covers particle shaders only.
