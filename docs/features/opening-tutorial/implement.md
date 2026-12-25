# Opening Slime Ambush, Global Prompt System & Dash Unlock — Phase-by-Phase Implementation Plan

> **Status:** Done (Verified via Godot MCP — `0` errors)

## 1. Overview & Player Flow

When a new game begins (and `DevTools` `F2` quest/tutorial bypass is **OFF**), instead of spawning directly in Oakhaven's Town Square, the player awakens unarmed in the **northeast corner of Oakhaven Village** just south of `DungeonPortal` (`(1184, 114)`), surrounded by weak slimes and sealed off from both the portal and Town Square.

All on-screen keycap hints, skill-unlock banners, world callouts, and UI slot highlights will be powered by a single reusable global **`PromptManager`** autoload (`core/prompts/prompt_manager.gd`) so future features never have to draw prompt badges, keycaps, or highlight frames from scratch.

### Complete Player Journey
1. **Spawn & Ambush Lock-In (No Dash Yet):**
   - Player starts **unarmed** (`Basic Fist`) and **without `dash` unlocked** (`SkillHotbar` slot 1 starts empty).
   - Player spawns at `TutorialStart` (`~(1136, 252)`) in the northeast clearing of `world/village/village.tscn`.
   - `MainBridge` (`(832, 352)`), `ShrineBridge` (`(856, 609)`), and `DungeonPortal` (`(1184, 114)`) are sealed by visible `TutorialBarrier` nodes (`StaticBody2D` + pulsing barrier visuals) so the player cannot cross into Town Square or enter the dungeon before fighting.
   - `PromptManager` displays **live `InputMap` control hints** at the bottom-center of the screen: **Move** (`WASD`/Arrows) + **Attack** (`J`/`LMB`).
   - **3 weak tutorial slimes** (`max_hp = 15`, `contact_damage = 3`, lowered move speed) surround the player so unarmed fists defeat them cleanly.
2. **Portal Camera Pan & Wave 2 Slime Emergence:**
   - Defeating Wave 1 briefly locks player input (`set_input_enabled(false)`).
   - `Main.camera` smoothly pans up to `DungeonPortal` (`(1184, 114)`).
   - Portal glow/ripple VFX + SFX play as a **4th tutorial slime** visibly hops/emerges out of `DungeonPortal` onto `DungeonExit` (`(1184, 156)`).
   - `Main.camera` smoothly pans back to the player and restores control; the portal slime rushes the player as **Wave 2**.
   - `PromptManager` updates the control hint (`"A slime emerged from the portal! Defeat it!"` + **Attack** keycap).
3. **Path Opens & Dash Skill Unlock on Bridge Rush:**
   - Defeating the Wave 2 portal slime dissolves `MainBridgeBarrier` and `ShrineBridgeBarrier` (with dissolve VFX/SFX) and sets `StoryFlags` `&"opening_ambush_cleared"`.
   - `DungeonPortal` remains gated behind Sir Kidnot's `received_starter_gear` flag.
   - `PromptManager` guides the player west toward Town Square (`"Path open! Head west across the bridge to Town Square"`).
   - **Dash Unlock Trigger:** As the player rushes onto/across `MainBridge` (`BridgeDashUnlockTrigger` `Area2D` at `~(840, 352)`), the player unlocks **`dash` (Rank 1)** and auto-assigns it to **`skill_slot_1` (`1`)**:
     - `PromptManager.show_unlock_banner(...)` displays a celebratory unlock card with the `dash.png` icon (`"SKILL UNLOCKED: Dash"` — `"Evade with i-frames! Press [1] to Dash"`), plays `level_up` / unlock SFX, and updates the live control hint to let the player test `[1] Dash` as they rush into Town Square!
4. **Guided Talk to Sir Kidnot:**
   - A `PromptManager` world callout guides the player to **Sir Kidnot** in Town Square (`[G] Talk`, manual interaction).
   - Sir Kidnot's intro dialogue (`data/dialogue/sir_kidnot/sir_kidnot_intro.tres`) acknowledges the slimes emerging from the portal and places the chosen starter weapon (plus `Leather Vest` / `Vitality Ring` when earned or via the fists branch) into the player's **Bag** (`auto_equip = false`).
5. **Inventory Open & Equip Tutorial:**
   - Immediately after receiving starter gear from Sir Kidnot, `PromptManager` displays `"Gear received! Press [I] to open your Bag"` and the tutorial quest objective updates.
   - Inside `InventoryTab` (`ui/tabs/inventory_tab.gd`), `PromptManager` renders a pulsing **UI highlight frame + badge** over the gifted Bag item slot and the matching Paperdoll slot (`WPN`, `ARM`, or `ACC`) with an inline prompt (*"Click, Double-Click, Drag, or press [E] to Equip"*).
   - Equipping the item sets `StoryFlags` `&"opening_tutorial_done"`, clears all tutorial prompts/highlights, and transitions cleanly into `"Blessing of the Cat God"` (`main_cat_god_blessing`).
6. **Dev Mode `F2` Bypass:**
   - Extends `DevTools` (`F2` — `skip_quest_gates` / `should_bypass_quest_gates()`):
     - If `F2` is ON on boot/zone load: skips the ambush completely, spawns at `Default` in Town Square, leaves barriers dissolved, ensures `dash` is unlocked at Rank 1, and unlocks `DungeonPortal` / `TeleportCircle`.
     - If `F2` is pressed **live during the tutorial**: emits `quest_gate_bypass_changed(true)`, immediately freeing remaining tutorial slimes, dissolving barriers, unlocking `dash` if locked, clearing all tutorial `PromptManager` hints/highlights, and setting `&"opening_ambush_cleared"` + `&"opening_tutorial_done"`.

---

## 2. Architecture & File Map

| Layer | Purpose | Files (New / Modified) |
| :--- | :--- | :--- |
| **Global Prompt System** | Reusable HD prompt, live keycap badge, unlock banner, world callout, & UI spotlight autoload | `core/prompts/prompt_manager.gd` *(registered autoload in `project.godot`)* |
| **DevTools & Story** | `F2` bypass signal + tutorial StoryFlags (`opening_ambush_cleared`, `dash_unlocked`, `opening_tutorial_done`) | `core/dev/dev_tools.gd`, `core/story/story_flags.gd` |
| **Dash Unlock Gating** | Defer initial `dash` grant during active opening tutorial; add `PlayerSkills.unlock_free_skill()` | `entities/player/player_skills.gd` |
| **Camera & Intro Flow** | Smooth `Camera2D` pan override for portal cutscene & dynamic enemy EXP registration | `core/main.gd` |
| **Village Ambush & Dash Trigger** | `TutorialStart` (`(1136, 248)`), northeast slime ambush waves, `TutorialBarrier`s (`MainBridgeBarrier`, `EastShoreBarrier`, `PortalBarrier`), portal emergence cutscene, `BridgeDashTrigger` (`(832, 352)`) | `world/village/village.tscn`, `world/village/village.gd`, `world/village/tutorial_barrier.gd` |
| **Tutorial Quest** | `"Ambush at the Gate"` auto-accept/auto-complete quest resource & tracker hooks | `data/quests/main_opening_ambush.tres`, `quests/quest_data.gd`, `quests/quest_manager.gd` |
| **Dialogue & Gear Gifts** | Updated Sir Kidnot lines acknowledging portal slimes + `auto_equip = false` on starter gifts | `data/dialogue/sir_kidnot/sir_kidnot_intro.tres` |
| **Inventory Equip Tutorial** | Register Bag & Paperdoll slots with `PromptManager` highlights until equipped | `ui/tabs/inventory_tab.gd` |
| **Docs & Guides** | Spec, State Tracker, and beginner learning guide | `docs/features/opening-tutorial/implement.md`, `docs/STATE_TRACKER.md`, `docs/guides/opening-tutorial/opening-tutorial.md` |

---

## 3. Phase-by-Phase Implementation Plan

### Phase 1 — Global `PromptManager` System & `DevTools` `F2` Extension
**Goal:** Build the reusable global prompt/highlight/unlock UI system and wire `F2` bypass signals so every later phase (and future game features) plugs into one unified system.

- **Changes:**
  1. **`core/prompts/prompt_manager.gd` & `core/prompts/prompt_manager.tscn` (New Autoload, registered in `project.godot`):**
     - Persistent HD `CanvasLayer` (`layer = 25`, `1920x1080`, `PlayerMenuTheme` styled, `mouse_filter = MOUSE_FILTER_IGNORE`).
     - **Channel A — Live Control Hints (`show_control_hint(id, entries, options)` / `hide_control_hint(id)`):**
       - Accepts an array of hint items: `{"action": &"attack", "text": "Punch"}` or `{"keys": ["WASD"], "text": "Move"}`.
       - Includes `format_action_keys(action_name: StringName) -> Array[String]` reading live `InputMap.action_get_events()` (e.g., `J / LMB`, `WASD`, `G`, `I`, `1`, `E`) and auto-refreshing whenever `SettingsManager.controls_changed` emits.
       - Draws styled keycap pills (`COLOR_BORDER_GOLD` / dark keycap bevel) next to readable labels in a compact bottom-center bar above `SkillHotbar`.
     - **Channel B — Unlock / Milestone Banners (`show_unlock_banner(id, title, subtitle, icon, action_name, duration)`):**
       - Reusable toast card near top-center (below `PlayerHPBar`, above world center) with optional `Texture2D` icon, title, subtitle, and live keycap pill (e.g., `SKILL UNLOCKED: Dash` + `[1]`), animated scale/fade in & out.
     - **Channel C — Global UI Spotlight / Highlight (`highlight_controls(id, targets, banner_text)` / `clear_ui_highlight(id)`):**
       - Accepts any `Control` references (e.g., a Bag `InventorySlot` and a Paperdoll `InventorySlot`) and draws pulsing golden/cyan highlight borders + optional `"EQUIP"` tag / banner inside `PromptManager`'s overlay layer using `Control.get_global_rect()` — **zero custom highlight drawing needed inside individual UI scripts**.
       - Automatically clears/hides if any target becomes invalid or invisible (`!target.is_visible_in_tree()`).
     - **Channel D — World Callout Pill (`show_world_callout(id, target_node, text, offset)` / `hide_world_callout(id)`):**
       - Tracks any `Node2D` (e.g., `SirKidnot`, `MainBridge`) using `Main.world_to_hd_screen()` and renders a subtle floating directional/objective pill.
     - **Automatic Modal Suppression:**
       - Hides gameplay channels (`control_hint`, `world_callout`) automatically while `DialogueUI`, `NPCIntroOverlay`, `ShrineCinematicOverlay`, `SettingsMenuUI`, `SaveLoadUI`, or `IrisReveal` are open (keeping `ui_highlight` visible when `PlayerMenuUI` is open).
     - Expose `clear_all()` for save-load / dev-skip resets.
  2. **`core/dev/dev_tools.gd`:**
     - Add `signal quest_gate_bypass_changed(enabled: bool)` emitted whenever `KEY_F2` toggles `skip_quest_gates`.
     - Add `should_skip_opening_tutorial() -> bool` returning `should_bypass_quest_gates()`.
     - Update the `F12` HUD text to `F2:SkipTut/Qst(...)`.

- **Phase 1 Verification:**
  - Boot via Godot MCP; confirm `PromptManager` autoload initializes with `0` errors and `F2` / `F12` work cleanly.

---

### Phase 2 — Dash Gating, Village Ambush Spawn, Barriers & Wave 1 Slimes
**Goal:** Lock `dash` at fresh-game start when the opening tutorial is active, spawn the unarmed player in the northeast clearing near `DungeonPortal`, seal exits with `TutorialBarrier`s, and start the Wave 1 slime fight with live control hints.

- **Changes:**
  1. **`entities/player/player_skills.gd`:**
     - Add `unlock_free_skill(skill_id: StringName, rank: int = 1, auto_assign: bool = true) -> bool` (grants a skill without spending SP — reusable for story/quest/shrine skill unlocks!).
     - In `setup()`: check if the opening tutorial is active (`not StoryFlags.has_flag(&"opening_ambush_cleared") and not StoryFlags.has_flag(&"dash_unlocked") and not DevTools.should_bypass_quest_gates()`).
       - If tutorial is active: start with `unlocked_ranks` empty (`assigned_slots = [&"", &"", &"", &""]`), so `dash` is **locked** during the ambush.
       - Otherwise (tutorial already cleared, loaded save, or `F2` active): ensure `dash` is at least Rank 1 and assigned if slot 0 is empty.
     - Listen to `DevTools.quest_gate_bypass_changed` (or check in `Main` / `Village`) so toggling `F2` immediately grants `dash` if still locked.
  2. **`world/village/tutorial_barrier.gd` (New):**
     - Reusable `StaticBody2D` barrier with `CollisionShape2D`, custom `_draw()` pulsing arcane energy wall + ember/rune sparkles, `set_sealed(active: bool)`, and async `dissolve(duration: float = 0.45)` tween + SFX (`AudioManager`).
  3. **`world/village/village.tscn`:**
     - Add `SpawnPoints/TutorialStart` (`Marker2D`) at `Vector2(1136, 252)` (open northeast clearing south of `DungeonPortal`).
     - Add `TutorialAmbush/Barriers`:
       - `MainBridgeBarrier` blocking the east approach of `MainBridge` (`~(898, 352)`).
       - `ShrineBridgeBarrier` blocking `ShrineBridge` (`~(932, 609)` so player cannot detour south across the river).
       - `PortalBarrier` (`~(1184, 128)`) sealing `DungeonPortal` during the ambush.
     - Add `TutorialAmbush/BridgeDashTrigger` (`Area2D`, `collision_mask = 2`) spanning `MainBridge` (`~(840, 352)`) to detect when the player rushes toward Town Square after clearing the ambush.
  4. **`world/village/village.gd`:**
     - On `_activate_village()`, check `var tutorial_active: bool = not StoryFlags.has_flag(&"opening_ambush_cleared") and not DevTools.should_bypass_quest_gates()`.
     - When `tutorial_active` and `_spawn_name == "Default"`:
       - Spawn player at `TutorialStart`.
       - Enable all `TutorialAmbush/Barriers` and set `DungeonPortal.monitoring = false`.
       - Spawn **3 weak tutorial slimes** around `TutorialStart` (e.g. offsets `(-56, -24)`, `(56, -20)`, `(0, 48)` — `slime_acid.tscn`, `slime_honey.tscn`, `slime_grape.tscn`) tuned for LV 1 Basic Fists:
         - `max_hp = 15`, `contact_damage = 3`, `move_speed = 36.0`, `detection_radius = 220.0`, `exp_reward = 10`, `loot_chance_multiplier = 0.0`.
       - Register them with `Main` for EXP tracking and connect `defeated` to `_on_wave1_slime_defeated()`.
       - Call `PromptManager.show_control_hint(&"tutorial_controls", ...)` showing **Move** (`move_up/down/left/right`) + **Attack** (`attack`) once the intro iris finishes.
     - When `not tutorial_active`:
       - Disable/free barriers and `BridgeDashTrigger` (unless `&"dash_unlocked"` is not yet set and `&"opening_ambush_cleared"` is already set, in which case ensure `dash` is unlocked).
     - Listen to `DevTools.quest_gate_bypass_changed`: if `F2` is turned ON mid-ambush, immediately clean up tutorial slimes, dissolve barriers, unlock `dash`, clear `PromptManager`, and set `&"opening_ambush_cleared"` + `&"opening_tutorial_done"`.

- **Phase 2 Verification:**
  - Launch fresh game via Godot MCP: confirm player spawns unarmed in the northeast clearing with `SkillHotbar` slot 1 empty (no Dash), `WASD` + `J/LMB` prompts appear via `PromptManager`, barriers block bridges/portal, and 3 weak slimes can be beaten with Basic Fists.

---

### Phase 3 — Portal Camera Pan & Wave 2 Slime Emergence Cutscene
**Goal:** After Wave 1 is defeated, pan the camera to `DungeonPortal`, spawn a 4th slime emerging from the portal, pan back to the player, and dissolve the bridge barriers when defeated.

- **Changes:**
  1. **`core/main.gd`:**
     - Add camera override state (`_camera_override_active`, `_camera_override_target`, `_camera_pan_speed`) so `_physics_process` smoothly pans `camera` when a cutscene takes focus.
     - Add awaitable `pan_camera_to(target_pos: Vector2, duration: float = 0.65)` and `pan_camera_to_player(duration: float = 0.55)` (respecting `Camera2D` map limits).
     - Add `register_dynamic_enemy(enemy: EnemyScript)` to connect `defeated` -> `_on_enemy_defeated`.
  2. **`world/village/village.gd` (`_play_portal_slime_cutscene()`):**
     - When `_wave1_remaining == 0`:
       1. Lock player input (`player.set_input_enabled(false)`), zero velocity.
       2. Brief `0.25s` beat -> `await main.pan_camera_to(dungeon_portal.global_position, 0.70)`.
       3. Pulse `DungeonPortal` glow (`Glow` + `Sprite2D` scale/tint tween) and play portal emergence SFX via `AudioManager`.
       4. Spawn Wave 2 portal slime (`slime_ember.tscn`, `max_hp = 20`, `contact_damage = 4`, `move_speed = 46.0`, `detection_radius = 400.0`, `loot_chance_multiplier = 0.0`) at `DungeonPortal.global_position`, visually hopping out to `DungeonExit` (`(1184, 156)`) over `0.38s` before enabling its AI.
       5. Hold `0.45s` on the emerged slime, then `await main.pan_camera_to_player(0.60)` and restore `player.set_input_enabled(true)`.
       6. Update `PromptManager` control hint (`"A slime emerged from the portal! Defeat it!"` + **Attack** keycap).
     - When Wave 2 slime is defeated:
       - Set `StoryFlags.set_flag(&"opening_ambush_cleared", true)`.
       - Dissolve `MainBridgeBarrier` and `ShrineBridgeBarrier` (keeping `PortalBarrier` dissolved and restoring `DungeonPortal.monitoring = true` so Sir Kidnot's `received_starter_gear` gate takes over).
       - Enable `BridgeDashTrigger` (`monitoring = true`) and update `PromptManager` hint (`"Path open! Head west across the bridge to Town Square"`).

- **Phase 3 Verification:**
  - Defeat Wave 1 slimes; verify smooth camera pan to `DungeonPortal`, 4th slime emerging from the portal, pan back to player, Wave 2 fight, and bridge barriers dissolving upon victory.

---

### Phase 4 — Bridge Rush Dash Unlock, Tutorial Quest & Sir Kidnot Dialogue
**Goal:** Unlock `dash` via `PromptManager` as the player rushes toward Town Square across `MainBridge`, guide them to Sir Kidnot with `[G] Talk`, and update Sir Kidnot's intro dialogue + gifts (`auto_equip = false`).

- **Changes:**
  1. **Bridge Rush Dash Unlock (`world/village/village.gd`):**
     - When the player enters `BridgeDashTrigger` (`MainBridge`, after `&"opening_ambush_cleared"` and before `&"dash_unlocked"`):
       - Set `StoryFlags.set_flag(&"dash_unlocked", true)`.
       - Call `player.skills.unlock_free_skill(&"dash", 1, true)` (unlocks `dash` Rank 1 and puts it in `skill_slot_1`).
       - Play unlock SFX via `AudioManager`.
       - Call `PromptManager.show_unlock_banner(&"unlock_dash", "Skill Unlocked: Dash", "Quick evade with i-frames and pass-through!", preload("res://assets/art/ui/skills/dash.png"), &"skill_slot_1", 4.5)`.
       - Update `PromptManager` control hint & world callout to guide the player to **Sir Kidnot** (`"Press [1] to Dash! Talk to Sir Kidnot in Town Square"` + `[G] Talk` + `show_world_callout` on `SirKidnot`).
  2. **`data/quests/main_opening_ambush.tres` & `quests/quest_manager.gd`:**
     - Add `"Ambush at the Gate"` (`MAIN` quest, auto-accepted at tutorial start) with sequential/clear objectives:
       - Defeat the slimes near the portal (`4/4`)
       - Speak with Sir Kidnot in Town Square (`sir_kidnot`)
       - Open Bag (`[I]`) and equip your gear (`1/1`)
     - Completing the quest pins `"Blessing of the Cat God"` (`main_cat_god_blessing`) automatically.
  3. **`data/dialogue/sir_kidnot/sir_kidnot_intro.tres`:**
     - Update `intro_1b` / `intro_1c` so Sir Kidnot remarks on the slimes spilling out of the portal.
     - Set `auto_equip = false` on `DialogueGift_sword`, `DialogueGift_axe`, and `DialogueGift_greatsword` so chosen weapons (as well as `Leather Vest` / `Vitality Ring`) go into the **Bag** for the Inventory tutorial.
     - Ensure every branch that sets `&"received_starter_gear"` either grants at least one equippable item or gracefully advances if none was taken (`silence_response` can grant `Leather Vest` or skip the equip step cleanly).

- **Phase 4 Verification:**
  - Cross `MainBridge` after defeating Wave 2: verify `dash` unlocks into `SkillHotbar` slot 1, `PromptManager` unlock banner + `[1]` hint fire, world callout guides to Sir Kidnot, `[G]` dialogue references the slimes, and chosen gear lands in Bag.

---

### Phase 5 — Interactive Inventory Equip Highlight & Tutorial Completion
**Goal:** Prompt the player to open their Bag (`[I]`), use `PromptManager`'s global UI spotlight to highlight the gifted item and matching Paperdoll slot inside `InventoryTab`, and complete the opening tutorial on equip.

- **Changes:**
  1. **`ui/tabs/inventory_tab.gd` & `ui/tabs/inventory_slot.gd`:**
     - Check if equip tutorial is pending: `StoryFlags.has_flag(&"received_starter_gear") and not StoryFlags.has_flag(&"opening_tutorial_done") and not DevTools.should_bypass_quest_gates()`.
     - After Sir Kidnot's dialogue finishes (`DialogueUI.dialogue_finished`), `PromptManager` shows `"Gear received! Press [I] to open your Bag"` (keycap from `toggle_inventory`).
     - When `InventoryTab` is visible during this step:
       - Locate the first equippable Bag slot (prioritizing `WeaponData`, fallback `ARMOR`/`ACCESSORY`) and its matching Paperdoll slot button (`weapon_slot_btn`, `armor_slot_btn`, or `accessory_slot_btn`).
       - Call `PromptManager.highlight_controls(&"equip_tutorial", [bag_btn, target_equip_btn], "Click, Double-Click, Drag, or press [E] to Equip!")` — automatically hiding the `[I]` hint while open and restoring `[I]` if closed before equipping.
     - When `equipment.equipment_changed` fires:
       - Set `StoryFlags.set_flag(&"opening_tutorial_done", true)`.
       - Call `PromptManager.clear_ui_highlight(&"equip_tutorial")` and `PromptManager.hide_control_hint(&"tutorial_controls")`.
       - Show a short `PromptManager.show_unlock_banner` / toast (`"Gear Equipped! Ready for the Cat God Shrine & Dungeon"`), complete `"Ambush at the Gate"`, and track `"Blessing of the Cat God"`.

- **Phase 5 Verification:**
  - Talk to Sir Kidnot, press `I`, confirm `PromptManager` highlights both the Bag item and target Paperdoll slot, equip via click/drag/`E`, confirm highlights clear and `main_cat_god_blessing` tracks normally.

---

### Phase 6 — End-to-End Verification & Documentation Sync
**Goal:** Verify all branches and edge cases via Godot MCP and sync all project documentation per `AGENTS.md`.

- **Verification Checklist (Godot MCP `run_project`, `get_debug_output`, `stop_project`):**
  1. Fresh start (`F2` OFF): Northeast spawn (no Dash) -> 3 weak slimes -> portal pan -> 4th slime emerges & rushes -> barriers dissolve -> rush `MainBridge` -> **Dash unlocks** with `PromptManager` banner -> talk to Sir Kidnot (`[G]`) -> open Bag (`[I]`) -> `PromptManager` highlights Bag + Paperdoll slot -> equip item -> tutorial done (`0` errors).
  2. Live `F2` mid-tutorial & boot `F2` ON: Immediately unlocks Dash, clears barriers/slimes/highlights, skips to Town Square / unlocks portals (`0` errors).
  3. Save/Load persistence: Saving after `&"opening_tutorial_done"` and loading restores Town Square `Default` spawn and unlocked Dash without replaying the ambush.
- **Documentation Updates:**
  - Update `docs/features/opening-tutorial/implement.md` (status -> Done).
  - Update `docs/STATE_TRACKER.md` (Implemented Features table + Change & Decision Log for both `PromptManager` and Opening Tutorial).
  - Create `docs/guides/opening-tutorial/opening-tutorial.md` covering the opening sequence and how to reuse `PromptManager` for future prompts, unlock banners, and UI highlights.
