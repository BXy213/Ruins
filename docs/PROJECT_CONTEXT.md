# Project Context

Human-maintained handoff for this repository. Read alongside the generated `PROJECT_SNAPSHOT.md`.

## Project And Current Status

Godot 4.7.1, GDScript, 2D open-map combat prototype. The open map and XP-based skill progression are part of `master` as of `9f52d84`. They replace the generated room dungeon and key/chest rewards. The .NET assembly setting exists but gameplay is GDScript.

The 晴风草甸 map in 边境遗迹 spans 3840x3072 world units with nine resident 1280x1024 chunks, six authored encounter points, safe southwest spawn, southern/eastern route, central route and western ruins detour. There are no room transitions or combat-locked corridors.

Direction: an open-map roguelike with MOBA-style combat, free route choice and XP-driven builds. The default layout uses mouse orders and QWER. The pause menu switches to the original WASD layout for comparison. Difficulty and route pressure need playtesting.

## Entrypoints And Runtime Flow

- `project.godot` starts `Scenes/MainScene.tscn`. Start and Resume both launch `Scenes/GameScene.tscn` through `RunSession`. The menu asks before replacing a save.
- The main menu uses a transparent stone wordmark in `VBoxContainer/Title` (TextureRect). Its default texture is `art/ruins_title_en.png` (Ruins). Assign `art/ruins_title_zh.png` (边境遗迹) to the same Texture property for the Chinese variant. Both images use a 3:1 aspect ratio.
- F5 starts via the menu. In `Scenes/GameScene.tscn`, select GameManager and toggle **Start With All Skills** (`start_with_all_skills`). It is enabled for testing. Save and start a new run to apply changes. This scene setting also applies to exported builds. Disable it for the normal progression start.
- When enabled, GameManager supplies the full registry to SkillManager before the HUD initializes. All 18 skills are learned at level 1 at the safe camp. The first four registry entries (fireball, ice spike, heal, meteor) fill the slots. Use B to swap. Level-ups still grant stats and refills, with no choices when all skills are known.
- `Scenes/WorldTestScene.tscn` disables the full-skill start for F6 progression tests. Its `tests/ExplorationPlaytest.gd` prints `[自由探索]` to Godot Output on the first final encounter activation, each death and victory. It records unpaused time, level and current XP, HP/MP, equipped skills, distinct activated camps and clear order. Both counts exclude final objectives. Scouting alone does not count as a visit. Returning to the boss preserves the first report. Restart clears the history.
- `Scenes/CombatTestScene.tscn` forces all skills on via `tests/CombatPlaytest.gd`. Only this practice scene supports F1–F4 jumps to the crossroads, west ruins, elite pass and boss court. Respawn returns to the selected encounter there.
- GameScene composes Player, WorldManager/WorldMap, CombatFeedback, CombatEffects, SkillIndicator, UI/UIManager and GameManager.
- WorldMap builds authored terrain in the editor and at runtime. WorldManager builds AStarGrid2D navigation, registers placed encounters, assigns the safe spawn and whole-map camera bounds.
- WorldManager ticks encounter activation/discovery at 10 Hz. Enemy movement is still physics-driven.
- GameManager shares `UI/RunPanel` between pause, death, level-up choices, floor completion and victory. Direct F6 scenes have no RunSession, use a single map with camp respawn and never write the adventure slot. Restart in practice reloads the fixture.

## Adventure Lifecycle And Checkpoints

- `scripts/run/RunState.gd` owns the phase, ordered floor catalog, current WorldState, character snapshot, skill offer IDs, pending choices, cumulative damage and previous floors' kills. The second floor is a temporary layout test. `Scenes/world/MeadowDepths.tscn` inherits WorldMap and swaps the boss and elite locations. Each map root must be named WorldMap and have Encounters. Give each catalog entry a stable ID. Only the current floor is resumable.
- `RunSession.launch()` builds the next scene off-tree, installs its map and floor state, then switches via `SceneTree.change_scene_to_node()`. GameManager shares the session's RunState. WorldManager emits `world_ready` after actor placement and camera setup. No singleton or scene instances are required to resume.
- Clear the court including all summons, splits and pending spawns to finish a floor. The intermediate floor grants queued skill choices before offering the next floor or Save and Return. Advancing creates a fresh WorldState and places the character at the safe spawn. Final victory takes priority over same-frame choices. Solo death and final victory end the adventure and remove its save. The death policy distinguishes revival and a surviving ally, but neither items nor multiplayer are wired up.
- `PlayerSnapshot.gd` supplies level, residual XP, current/max HP and MP and learned skill IDs before startup. It restores all four equipped slots (including gaps) and basic and learned skill cooldowns after SkillManager creates fresh instances. A resumed build overrides Start With All Skills. Position is checked against terrain and falls back to camp. Temporary effects, orders, camera gestures and projectiles do not transfer.
- `RunSave.gd` manages one versioned local checkpoint at `user://adventure.save`. It validates the data, writes a temporary file beside the slot and renames it after flushing. Loading disables object decoding. Only catalog IDs can select a map or skill. Invalid data disables Resume. Review the format version when changing the schema or stable IDs.
- Entering a floor, clearing it, changes to encounters and changes to skills trigger checkpoints. During play, saving waits for encounters to be dormant or cleared, pending spawns to finish, player buffs to expire and enemy shots to disappear. An eligible checkpoint preserves the exact open offer. Combat interruptions revert to the previous checkpoint. In pause, 保存并返回 saves before exiting. Leaving in combat warns that subsequent progress will be lost. Restart and starting over require confirmation while a run exists.

## World Responsibilities

- `scripts/world/WorldLayout.gd`: fixed dimensions, spawn, rock-shelf obstacle rectangles and three authored roads. Terrain and navigation derive from the same layout.
- `WorldMap.gd` builds nine terrain chunks, StaticBody2D world obstacles and the editor preview. It rasterizes a shared distance field from roads, spawn and placed encounter centers at load time. The `art/environment/meadow.gdshader` canvas shader blends grass and dirt in world coordinates across chunk seams.
- `MeadowScenery.gd` draws the forest perimeter, limestone terraces, flowers, tents and flags from the prop atlas using a local fixed seed. These decorations have no collision. Only layout obstacles block movement. Reload the scene to rebuild scenery after repositioning encounter points.
- `WorldManager.gd`: world orchestration, 64-unit AStarGrid2D with obstacle clearance, reachable spawn positions, safe blink landing positions, camera bounds, kill counts, kill/clear XP, final objective signal and UI queries.
- `ExplorationRules.gd` is the optional `WorldManager.exploration_rules` Resource. Leaving it empty enables free exploration. Players may backtrack or enter the court with zero camp clears. There is no action cost or time limit. `allows_entry(point)` gates activation and reactivation. `allows_rewards(point)` independently gates kill and clear XP. Movement, scouting and victory remain independent of rewards. Keep these repeated queries free of side effects and store per-run decisions in WorldState.
- `EncounterConfig.gd`: reusable Resource for name, threat, roster, activation/leash/reset radii, reset policy, clear XP and final objective flag.
- `EncounterSpawnGroup.gd`: typed Resource for group ID, factory type or custom PackedScene, count, offsets, spread and health/damage multipliers.
- `EncounterPoint.gd`: unique placed identity and DORMANT/ACTIVE/LEASHING/RESETTING/CLEARED state machine; owns enemy membership and pending summons.
- `WorldState.gd` stores floor-local discovery, kill count, dead member IDs, clear flags and per-member XP. Surviving dynamic children retain their factory IDs and home positions. NO_RESET records survivor HP. EncounterPoint rebuilds sleeping rosters on activation after load.
- `WorldHUD.gd`: world-coordinate minimap, discovered chunks, encounter threat/state, final objective and player position. In free view the minimap also tracks the visible camera rectangle and shows the Space shortcut. Encounter activation and discovery always use the player.

Configuration lives in `resources/encounters/*.tres`; point placement lives in `Scenes/world/WorldMap.tscn`. Copying a template should not require controller edits. `encounter_id` is unique per placed point, separate from its reusable config. Member IDs are `group_id/index`; summons/splits have deterministic child IDs.

## Combat And Reused Systems

### Characters, status effects and damage

- `scripts/characters/CharacterBase.gd` owns HP, mana, common attack cooldown, control states and the death guard. Set `base_speed`, `base_attack_damage` and `base_defense` on the actor. Their `current_*` counterparts are derived values. `CharacterStats.gd` caches modifiers, so changing a base value during an effect takes effect immediately.
- `scripts/buffs/BuffRegistry.gd` preloads the 12 shared `resources/buffs/<id>.tres` profiles. Each `BuffData` defines the name, category, stacking policy, tick amount and source grouping. Keep the serialized `BuffData.Type` values stable for projectiles and ring marks. `BuffSystem.BuffType` is the same enum.
- Every actor has a `BuffSystem` node. Each `BuffInstance` owns its ID, strength, remaining time and source ID. Reapplication returns the active ID and emits `buff_updated`. Apply, refresh and removal update modifiers before feedback. A half-second clock runs poison and recovery through the last tick. Pauses and sleeping encounters freeze the clock. Death or return clears effects.
- Strengthen and damage boost add against base attack with a single integer truncation. Speed uses `base_speed * max(0, 1 - slow) * (1 + haste)`. Repeated slows, haste and damage boosts refresh duration with the strongest value. Stun and silence extend duration. Recovery and same-caster poison add strength and keep the longer time. Different casters have separate poison ticks and one ring mark.
- `take_damage(amount, source, periodic)` is shared by players and enemies. `scripts/combat/DamageSystem.gd` resolves a `DamageInfo` into a `DamageResult` with defense, reduction, actual HP lost, overkill and lethality. Positive hits use at least 1 damage after defense, then the stronger of frost armor and damage reduction. Frost armor slows living direct attackers for 2 seconds at 80% of its strength. Periodic damage cannot trigger that counter. Poison outlives a freed caster.
- `CharacterBase` commits HP once and emits the attacker's `damage_dealt(result)` before lethal encounter callbacks. GameManager listens to the player for enemy HP lost, including poison and the winning blow. Life drain and damage numbers also use actual HP lost. Enemies reject damage during return via `can_receive_damage()`. Keep visual changes in `CharacterFeedback.gd` or the actor's `show_damage_effect(result)` override.

### Player and controls

- `scripts/player/PlayerCharacter.gd` coordinates the player and launches basic attacks. `PlayerMovement.gd` drives the body. `PlayerVisual.gd` handles the foot ring, walk, recoil, buff art, level pulse and death tint. The four rows in `art/traveler_walk.png` face down, left, up and right, each with four poses. Sprite scale is independent of the player collision box.
- `PlayerInput.gd` routes world clicks after GUI handling in `_unhandled_input`. Keep UIManager on Ignore and WorldHUD limited to its two visible panels. `GameManager.gd` offers a layout switch only on the ordinary pause panel. The choice is held in memory for this session. A switch clears outstanding orders and previews without refreshing cooldowns.
- `PlayerCamera.gd` on Player/Camera2D starts in smooth follow in both layouts. Drag the world with the middle button or scroll at the edges and outside the focused window to park the view independently of the player. The Inspector exposes `edge_width` and `edge_speed`. WorldManager sets map limits. Camera2D.offset is reserved for combat shake.
- Space restores follow before a focused HUD button can consume it. If the pointer is at the edge, bring it inward to re-enable scrolling. Panning and recentering preserve orders and skill selection. Pause, focus loss and the skill library stop camera gestures. Respawn and F6 practice travel restore follow.
- In mouse mode, right-click terrain to walk or a targetable enemy to approach and keep shooting it. Click another enemy to retarget. Left-click inspects independently. Left-click empty ground clears inspection. A then left-click confirms attack move. S stops. Q/W/E/R and the HUD slots share cast selection. For aimed skills, left-click confirms and right-click cancels and issues the clicked order immediately. Escape dismisses a preview while preserving the underlying order, then closes the library or pauses. B manages skills.
- Hold right-click on terrain to steer. The first order is immediate. After 0.10 s, `PlayerInput.gd` samples the pointer at 30 Hz using the current camera transform, even without new mouse motion. Changes under 3 world units are ignored. `PlayerCommandController.steer_to()` replaces the route only for reachable points, preserving the walk and click animation. Crossing enemies keeps moving. Hovering over UI skips updates. Release, window exit, focus loss, pause or entering an aiming mode ends steering and keeps the last valid route. S cancels it.
- The alternate layout uses WASD movement, right-click single shots and 1–4 skills. While aiming, right-click only cancels. Neither layout sends GUI clicks to the world. Opening the library clears mouse orders and previews, blocks combat input and leaves WASD movement available.
- `PlayerCommandController.gd` maintains one order per actor. Direct attack pursues for at most 640 units of travel and stops on loss, return or death. Attack move acquires the nearest target in range with a clear shot and resumes the original path after combat. It never chases enemies out of range. AI, enemy targeting and projectile collision rules are shared across layouts.
- `PlayerNavigation.gd` checks the character shape for direct movement, uses WorldManager's grid for detours, smooths clear segments, then finishes at the requested world point. Invalid or stalled routes stop with feedback. Shot clearance uses the basic projectile radius. Recheck this query if changing the projectile collider. Pursuit refreshes a moving destination at 0.22 s intervals.
- Mouse attacks have a cancellable 0.16 s windup and sample the target again at release. Only release launches a straight shot and starts the 0.8 s cooldown. The next windup may overlap the last part of cooldown. `PlayerStateManager.gd` owns the 0.30 s recovery pose and skill selection. New movement can interrupt recovery without cancelling an airborne shot or resetting cooldown. Committed skills interrupt windup but keep the current order unless they displaced the caster, as with blink.
- Stun, death and practice travel clear orders and targeting. Pause freezes movement, attack progress and cooldowns. Silence or unequipping a selected skill cancels its preview. Death stops the attack cooldown timer. WorldManager listens for `character_respawned` to place the player at camp.
- `PlayerOrderView.gd` draws the route, destination, invalid ground, attack range, windup, cooldown and target markers outside the enemy status ring. `PlayerCursor.gd` uses four 32px SVGs under `art/cursors/` and restores the default arrow on GUI, pause and exit. `scripts/ui/PlayerCommandHUD.gd` owns the order hints, action buttons and live enemy inspection. The library and skill strip display the current layout's keys.
- `PlayerProgression.gd` carries overflow XP, applies stat growth and refills, and signals each earned level. PlayerCharacter forwards `player_leveled_up` to GameManager for queued choices.

### Enemies

- The seven built-in enemy scripts in `scripts/enemies/` directly extend `EnemyCharacter`. Splitter and mini splitter share a script. Classes supply their default profile in `_init()`. The eight `resources/enemies/<id>.tres` files use `EnemyData.gd` for base stats, texture, body size, pose, targeting, attack timing and projectile references. These resources are shared. Apply multipliers and buffs to the actor. `EncounterPoint` applies multipliers and zeroes reinforcement XP before adding the actor to the tree. Reapplying defaults in `_ready()` would overwrite these values.
- `scripts/enemies/EnemyCharacter.gd` creates missing body nodes, attaches visuals and the foot ring, starts one targeting timer, gates AI, runs the physics loop and manages return. `EnemyTargeting.gd` finds the player with separate acquisition and loss ranges, or an injured ally. `EnemyMovement.gd` holds each actor's path and performs clearance checks. `move_towards()` sets velocity and the base moves the actor once per tick.
- Implement `decide(distance, delta)` to choose movement or call `perform_attack(position, target)`. Use `on_scan()` for periodic support decisions and `update_passive(delta)` for independent actions such as summons. `accepts_target()` defines valid targets. The healer retains the player as its movement target while treating an injured ally in the same encounter within 300 units every 4 s.
- `CharacterBase.perform_attack()` checks range, starts cooldown and enters the attack state. `EnemyCharacter.execute_attack()` prepares the actor's `EnemyAttackController`, calls the subclass hook `configure_attack()` and starts the clock. The controller calls `release_attack()` once through its release signal. A release time of zero resolves synchronously. Positive cooldowns survive cancellation. Actor stun, return, death and target death interrupt the action. Pause freezes it. The finish signal clears the pose, charge and warning.
- Override `on_death()` for effects that must run exactly once after the death guard and before `character_died`. The splitter reserves its children there. A completed bomber fuse calls `die()`, so lethal damage and fuse expiry use one detonation path. A cancelled fuse may restart immediately. Each enemy owns its action and movement state.
- `scripts/enemies/EnemyFootRing.gd` draws the ground shadow and coral ring for every `EnemyCharacter` after `setup_visuals()`. It sizes the ring once from the resting sprite. The encounter marker and rings render beneath enemy bodies. Returning and dormant enemies use a muted dashed ring. Death hides it immediately.
- The ring listens for BuffSystem additions and removals. The front arc shows up to three distinct status marks in `COLORS` order. Reapplying a status retains its mark. Add new buff types to that palette and choose a glyph in `_draw_mark()`. The ring has no gameplay collision or independent timers.
- `MeleeStrike.gd` shares pursuit, sector geometry and the contact query between ordinary and elite swordsmen. The melee attack locks at 0.20 s and tests the player's collider once at 0.45 s against the same 90-unit sector drawn on the ground. Cover blocks the hit. Archers lock at 0.35 s and release a straight arrow at 0.55 s. A released arrow can outlive its archer.
- In `scripts/combat/`, `EnemyVisual.gd` owns health bars, pose sampling, warning fields, hit feedback and animation. Pose selection uses `EnemyData.Pose`. `SoldierPose.gd` draws hands and weapons over the body region of the 64px infantry and 80px elite sprites. Check its body UVs when replacing those sprites. `AttackWarning.gd` draws the sector or wall-limited aim line. Both the pose and foot ring sample the attack clock. Damage shake moves the sprite independently from collision and camera.
- Elites predict movement and use a heavy 150-unit sweep (0.35 s lock, 0.75 s contact, 0.40 s recovery). Within 40 units they roll once per eligible swing for a green poison blade. The extra damage and poison require close contact, with an 8 s poison cooldown.
- Bombers stop within 80 units and show a 100-unit, 0.70 s fuse that follows displacement. Killing a bomber still detonates it immediately. At or below half HP, the boss alternates an attack on a fixed ground position (110 units, 0.90 s) with a straight orb. The boss summons on engagement and every 15 s of active AI time. Physics drives both enemies' warning rings and damage. Stun or retreat cancels pending casts. Death clears warnings.
- `scripts/factories/EnemyFactory.gd`: factory for eight canonical string IDs. Legacy room IDs, integer mappings and room-specific static constructors were removed.

### Skills, projectiles and presentation

- `scripts/skills/SkillManager.gd` rolls up to three unlearned skills. It auto-equips the first four and stores overflow in the library. Slots reference learned instances, preserving cooldowns across swaps. `SkillRegistry.CATALOG` preloads the 18 shared `resources/skills/<id>.tres` definitions in practice slot order. Each `SkillData` links a behavior script under `scripts/skills/active/`, an atlas index, targeting rules, costs and effect defaults. Add a definition to the catalog when adding a skill. Construct skills via `SkillRegistry.create_skill(id, player, manager)`.
- `PlayerStateManager.gd` routes HUD and key input to the same cast path. `SkillIndicator.gd` previews the result of `SkillBase.resolve_target()`. At click time `SkillBase.cast_skill()` resolves again from the current cursor and world state. `SkillTargeting.gd` returns a `SkillCastContext` with the point, targets and validity. After validation, spend mana once, start the instance cooldown and run `execute_skill_effect(cast)`. Keep per-cast state off shared resources.
- Snipe, chain lightning and life drain search near the raw cursor and check the actual first target against caster range. Split shot requires a nearby enemy. Invalid casts clear selection without spending mana or cooldown. Directional shots may miss. Area spells accept empty ground and clamp the center to cast range. Blink uses WorldManager for safe preview and landing, rejecting a zero-distance teleport.
- `scripts/projectiles/` is shared by player basic attacks, seven active skills and four enemy shots. `ProjectileSpawner.launch()` configures `Scenes/projectiles/Projectile.tscn` before adding it to GameScene's `CombatEffects` layer. Keep the projectile independent of the shooter's lifetime. Non-projectile effects use the same layer for rendering.
- The twelve `resources/projectiles/<id>.tres` definitions use `ProjectileData` for flight, shape, status, knockback and separate wall and unit piercing. Zero distance derives range from the attacker's current attack range and the profile multiplier. A zero box size keeps the circular shape. `Projectile.gd` tracks each shot's damage, travel, lifetime and hit history. Piercing shots hit each eligible victim once. `ProjectileArt.gd` uses `visual_id` to draw the flight and trigger `CombatFX.gd` accents. Only the primary split arrow triggers recoil and launch audio.
- `FieldArt.gd` draws ground areas, warnings, impacts, summon and split animations without colliders. Meteor snapshots damage on cast and samples victims at impact after 0.42 s. Void prison resolves once at 0.50 s and stun remains visible on foot rings. Flame storm pulses at its 0.50 s tick interval. Blink marks departure and validated arrival.
- `SpellLink.gd` draws lightning and snipe at contact positions. Life drain and ally healing follow moving endpoints. `BuffArt.gd` follows regeneration, mana regeneration, speed and frost armor via BuffSystem signals. Damage boost retains caster embers.
- The scene's `CombatFeedback.gd` plays six positional WAV cues from `art/audio/`, with a 65 ms per-sound retrigger interval and at most ten voices. Nearby heavy impacts animate the player camera offset for 0.14 s without moving physics bodies or changing game speed.
- `UIManager.gd` handles the skill/status HUD, B-key library, pause input and `WorldHUD` refresh. `scripts/ui/SkillButton.gd` renders each quick slot including targeting, affordability and cooldown. `FloatingLabel` draws combat text below the HUD.
- `scripts/ui/UIStyleFactory.gd` supplies the shared meadow theme and maps skill IDs to `art/skill_icons.png` using the definition's `icon_index`. Keep each index aligned with its atlas tile when adding skills. The main and help menus share `art/environment/frontier.png`.

## State And Gameplay Contracts

- Radii must satisfy `0 < activation < leash < reset`; measured from the point, not from chunk edges.
- PARTIAL_PERSIST retains dead members and heals surviving returned members; FULL_RESET rebuilds the roster after return/reset; NO_RESET retains survivors' health.
- Return clears buffs and suppresses damage/AI until enemies are home. Reset requires all surviving members home and the player outside reset_radius for reset_delay.
- Cleared encounters never respawn on that floor. FULL_RESET preserves the per-member XP ledger, preventing repeated XP farming. Different floors can reuse encounter IDs and grant their own rewards.
- Dynamic summons/splits count toward encounter completion but grant no XP. Pending member reservations prevent a parent death from prematurely clearing the camp.
- Threat level is UI metadata. Actual difficulty comes from roster, health/damage multipliers and terrain, not automatic threat scaling.
- `EncounterPoint` emits `activated(point)` once per transition to ACTIVE, including returns. It listens for `character_died` and emits `enemy_killed(xp)` and `completed(point)`. WorldManager adds the configured `clear_experience` once when eligible. The first camp grants 3 x 30 + 60 = 150 XP.
- Every 150 XP gives +20 max HP, +15 max MP, a refill and one skill choice. Overflow carries. Multiple level-ups queue choices; an exhausted skill pool grants only stats. Selecting a skill resumes play after the last choice. Cooldowns, projectiles and delayed effects pause during selection.
- WorldMap/WorldManager currently assume world origin zero and unscaled placement. Encounter points support translation only.
- All nine chunks remain resident; distant unvisited encounters have no enemy instances, returned encounters sleep. Profile before adding streaming.

## Commands And Verification

Use Godot 4.7.1. Installed Windows executable:

`D:/Program Files/Godot_v4.7.1-stable_win64.exe/Godot_v4.7.1-stable_win64_console.exe`

Commands below use `godot` as an alias for that executable:

```powershell
godot --editor --path .
godot --headless --editor --path . --import --quit
godot --headless --path . --script tests/world_integration.gd
godot --headless --path . --script tests/run_integration.gd --fixed-fps 60
godot --headless --path . --script tests/combat.gd --fixed-fps 60
godot --headless --path . --script tests/character_contract.gd --fixed-fps 60
godot --headless --path . --script tests/orders.gd --fixed-fps 60
godot --headless --path . --script tests/camera.gd --fixed-fps 60
godot --path . --script tests/camera.gd --fixed-fps 60 --resolution 1280x720
godot --path . --script tests/orders.gd --fixed-fps 60 --resolution 1280x720
godot --headless --path . --script tests/enemy_contract.gd --fixed-fps 60
godot --headless --path . --script tests/skill_contract.gd --fixed-fps 60
godot --path . --script tests/combat.gd --fixed-fps 60 --resolution 1280x720
godot --headless --path . --script tests/showcase.gd --fixed-fps 60
godot --path . --script tests/showcase.gd --fixed-fps 60 --resolution 800x450 -- --record
godot --path . --script tests/world_visual.gd --rendering-method forward_plus --resolution 1280x720
godot --path . --script tests/world_visual.gd --rendering-method gl_compatibility --resolution 1280x720
godot --path . --script tests/world_visual.gd --rendering-method gl_compatibility --resolution 1024x576
python "C:/Users/yangbo.ran/.codex/skills/project-context-maintainer/scripts/update_project_snapshot.py" --project .
```

Integration tests cover 246 assertions with the full-skill menu start enabled, including both start modes, starting slots and HUD, directional walk frames, skill icon coverage, enemy ring positioning and status changes, world navigation, activation, retreat, reset policies, per-member XP, queued skill choices, the exhausted pool, swapping, cooldowns, paused effects, custom PackedScene, summons/splits, final victory damage totals, death, restart and menu navigation. Exploration checks use accelerated movement and scripted kills to verify the direct and western routes, the F6 reports and independent entry and reward rules. Use live play for pacing and difficulty.

`tests/run_integration.gd` runs 68 checks across both maps, save failure, cancellation, invalid data, exact skill offers, cooldowns, restored split children, XP, restart, solo death and victory. Tests that launch adventures redirect `RunSave.path` to a process-specific test slot before loading the menu. Keep that isolation when adding tests.

The separate combat suite runs 36 checks at 60 ticks per second. It covers strike timing, evasion, interruption, cover, projectile behavior, buff feedback and the F6 fixture. A rendered run writes key frames to ignored `.godot/world-qa/combat/`. Append `-- --record` to also capture every other frame of the five attacks.

The combat suites use `tests/CombatArena.gd`. `tests/enemy_contract.gd` runs 57 checks covering profiles, node setup, stat isolation, interruption, same-frame duplicate input, one-shot detonation, healing, instant fire and audio cleanup.

`tests/orders.gd` runs 80 checks with real key and mouse events. It covers cursor resources, pathing around rock shelves, steering with held right-click, inspection, pursuit, timing, interruptions, attack move, skill transitions and switching layouts. A fresh normal run with active enemies reaches the first skill choice and checks continuous movement under a stationary cursor as the camera follows. Rendered stills go to ignored `.godot/world-qa/orders/`.

`tests/camera.gd` runs 34 checks covering drag, edge and outside scrolling, map limits, minimap framing, orders and targeting while detached, Space, interruption and respawn, WASD and practice travel. Rendered stills go to ignored `.godot/world-qa/camera/`.

`tests/character_contract.gd` uses the original WASD layout for its input regression and runs 80 checks covering buff profiles, stacking, removal, pauses, damage credit, caster lifetime, counters, real HUD and ground clicks, attack recovery, control priority, respawn and multi-level growth.

`tests/skill_contract.gd` runs 107 checks covering catalog and projectile bindings, input and direct casts, target selection and cancellation, mana, cooldowns, pauses, cover, piercing, repeated contact and projectile lifetime.

The showcase runs 88 checks across the remaining 16 spells, support and split variants, elite and bomber timing, boss phases, evasion, interruption, feedback cleanup and F6 shortcuts. Its rendered mode writes stills under ignored `.godot/world-qa/showcase/`. Add `-- --record` for a 20 fps sequence. The arena uses fixed targets, refills mana and hides the HUD for capture.

Visual checks write thirteen screenshots under ignored `.godot/world-qa/` and sample canvas colors. They click a level-up choice, check that combat resumes, fill the library, select a targeting skill and exercise the menu and help screens. Compare `spawn` (progression fixture) with `menu-start` (current GameScene setting). The aiming capture fixes the reticle position after selection. The `enemy-status` capture stages all eight enemy variants with example effects at 2.5× zoom. The `enemy-crowd` capture checks overlap alongside the player at normal zoom. Review screenshots at 1280x720 and 1024x576. Gameplay balance and long-duration performance still require playtesting.

The current host blocks some native executables in the default sandbox; Godot, Git and Python commands may need tool approval. Do not interpret that as a project parse error.

## Documentation And Change Guidelines

- Optional local references include `docs/GAME_DESIGN.md` for design goals, alternatives and open decisions, `docs/ROADMAP.md` for proposed priorities and playtests, and `docs/ENCOUNTER_AUTHORING.md` for Inspector workflows, camp XP, resource sharing and custom enemies. These files may be absent in a fresh clone.
- Keep stable behavior and verification commands here. Do not treat tentative design ideas as implemented features.
- `docs/PROJECT_SNAPSHOT.md`: generated inventory, never edit by hand.
- AGENTS.md opts this repository into project-context-maintainer. Read AGENTS, maintenance config, this file and the snapshot before architecture-sensitive work.
- Update this context and regenerate the snapshot after structural/behavioral changes.
- Preserve existing unrelated edits. No automatic commit/push.
- Git tracks `AGENTS.md`, `docs/PROJECT_CONTEXT.md` and `docs/PROJECT_SNAPSHOT.md`. Keep `.codex/`, plans, checklists and the authoring guide local. Put local Markdown files directly under `docs/` so the existing `/docs/*.md` ignore rule applies.
- Do not manually edit Godot-generated .uid/.import files. Several existing files contain Unicode comments or BOMs; preserve encoding.

## Known Limitations

- No mid-combat snapshot, save migration, backtracking across floors, streaming, patrol/ambush event system, automatic threat scaling or procedural world generation. Both floors share the current terrain, navigation and spawn layout.
- The 150 XP threshold, attribute growth and route balance are provisional. Encounter difficulty does not multiply XP.
- Custom static monsters use enemy_scene; new dynamic reinforcement types still need a factory registration/API extension.
- Removed runtime modules: DungeonGenerator, Room, Room.tscn, EnemySpawnPlanner, RoomSaveCodec, room minimap/corridor display, room enemy ownership and obsolete key/chest progression. Legacy Obstacle and duplicate DamageNumber were removed; art assets remain. Recover historical behavior through Git, not a parallel legacy runtime.
