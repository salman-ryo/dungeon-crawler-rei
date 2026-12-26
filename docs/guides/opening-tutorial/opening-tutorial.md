# Opening Slime Ambush & Global Prompt System Guide

This guide explains how the opening tutorial works in **Oakhaven Village**, how the reusable global **`PromptManager`** works, and how you can customize or skip the tutorial in Dev Mode.

---

## 1. How the Opening Sequence Works

When a new game begins (and `F2` Dev bypass is **OFF**):

1. **Northeast Corner Ambush (`world/village/village.tscn` & `village.gd`):**
   - Instead of spawning in Town Square, the player spawns unarmed at `SpawnPoints/TutorialStart` (`(1136, 248)`), south of `DungeonPortal`.
   - `PlayerSkills` (`entities/player/player_skills.gd`) starts with **`dash` locked**, so the player relies on movement and Basic Fists.
   - Three `TutorialBarrier` nodes (`MainBridgeBarrier`, `EastShoreBarrier`, and `PortalBarrier`) physically and visually block exiting the northeast clearing or entering the portal.
   - `PromptManager` opens **one unified ambush popup** (`&"ambush_alert"`) showing **Move** (`WASD`/Arrows) and **Attack** (`J`/`LMB`) together, dismissed strictly with the **Interact** key (`Press [G] to fight`).
   - Three weak tutorial slimes (`max_hp = 15`, `contact_damage = 3`, `enemy_id = &"tutorial_slime"`) surround the player.
2. **Portal Camera Pan & Wave 2:**
   - Defeating the 3 initial slimes triggers `Village._play_portal_slime_cutscene()`.
   - `Main.pan_camera_to()` smoothly pans `Camera2D` to `DungeonPortal` (`(1184, 114)`), pulses the portal glow, and spawns a 4th slime (`max_hp = 20`) hopping out onto `DungeonExit`.
   - `Main.pan_camera_to_player()` returns control to the player to defeat the portal slime.
3. **Quest-Marker Navigation & Action-Reactive Bag Shortcut:**
   - Beating the portal slime sets `StoryFlags` `&"opening_ambush_cleared"` and dissolves the barriers. `QuestTrackerHUD` and Sir Kidnot's overhead `QuestMarker` (`!`/`?`) + `[G] Talk` prompt guide you to Town Square without extra bottom-bar clutter.
   - Sir Kidnot's intro (`data/dialogue/sir_kidnot/sir_kidnot_intro.tres`) acknowledges the slimes from the portal and places starter gear in your **Bag** (`auto_equip = false`).
   - After receiving starter gear, `PromptManager` displays a sleek bottom-right `[I] Open Bag` chip that auto-dismisses as soon as you press `[I]` or open the Bag (`&"bag_tutorial_opened"`).
   - Opening the Bag highlights the gifted weapon (or gear) and its matching Paperdoll slot with a **blinking border + animated arrow** (`PromptManager.highlight_controls` with `{"blink": true, "show_arrow": true}`) until you equip it.
   - Equipping your gear sets `&"opening_tutorial_done"` and readies `"Ambush at the Gate"` (`data/quests/main_opening_ambush.tres`) for turn-in at Sir Kidnot.
4. **Skill Points Sub-Quest (`"What are skill points?"`):**
   - Turning in `"Ambush at the Gate"` unlocks `"Blessing of the Cat God"`, `"Cull the Dungeon Beasts"`, and the `"What are skill points?"` Hub choice (`data/quests/side_skill_points_intro.tres`).
   - Selecting `"What are skill points?"` teaches you about SP and shows a sleek bottom-right `[K] Open Skill Tree` chip that auto-dismisses as soon as `[K]` is pressed or the Skill Tree opens (`&"skill_tree_tutorial_opened"`).

---

## 2. Skipping in Development Mode (`F2`)

- Press **`F2`** in debug builds (`DevTools`, `core/dev/dev_tools.gd`) at any point:
  - **Mid-tutorial:** Immediately cleans up tutorial slimes, dissolves barriers, unlocks **Dash**, clears active `PromptManager` hints/highlights, and completes `&"main_opening_ambush"`.
  - **On boot (optional):** Setting `var skip_quest_gates: bool = true` in `core/dev/dev_tools.gd` skips the northeast ambush entirely and spawns straight into Town Square (`Default`) with Dash unlocked.

---

## 3. Reusing the Global `PromptManager` Autoload

Instead of building custom prompt panels or highlight shaders inside individual scenes, call `PromptManager` (`core/prompts/prompt_manager.gd`) from anywhere:

```gdscript
# 1. Sleek bottom-right action-reactive keycap chip (auto-dismisses when action is pressed!)
PromptManager.show_control_hint(&"bag_tutorial", [
	{"action": &"toggle_inventory", "text": "Open Bag"},
], {"dismiss_on_action": &"toggle_inventory"})
PromptManager.hide_control_hint(&"bag_tutorial")

# 2. Blocking modal alert (dismissed strictly via bound Interact key by default)
PromptManager.show_blocking_alert(
	&"ambush_alert",
	"It's an ambush!",
	"Slimes have surrounded you! Defeat them with your fists to clear a path.",
	"fight",
	Color(1.0, 0.42, 0.36, 1.0),
	[
		{"movement": true, "text": "Move"},
		{"action": &"attack", "text": "Attack"},
	],
	&"interact"
)

# 2. Top-center Unlock / Milestone Banner
PromptManager.show_unlock_banner(
	&"unlock_dash",
	"Skill Unlocked: Dash",
	"Quick evade with i-frames!",
	preload("res://assets/art/ui/skills/dash.png"),
	&"skill_slot_1",
	4.5
)

# 3. Pulsing UI Spotlight over any Controls (e.g., Bag & Equipment slots)
PromptManager.highlight_controls(
	&"equip_tutorial",
	[{"control": bag_btn, "badge": "GEAR"}, {"control": equip_btn, "badge": "EQUIP"}],
	"Double-click or drag to Equip!"
)
PromptManager.clear_ui_highlight(&"equip_tutorial")

# 4. World-tracked Callout Pill over a Node2D
PromptManager.show_world_callout(&"kidnot", sir_kidnot, "Speak with Sir Kidnot", Vector2(0, -58), &"interact")
PromptManager.hide_world_callout(&"kidnot")
```

---

## 4. Customizing & Tuning

- **Slime difficulty / count:** Edit `_spawn_wave1_slimes()` and `_play_portal_slime_cutscene()` in `world/village/village.gd`.
- **Barrier positions / colors:** Adjust `MainBridgeBarrier`, `EastShoreBarrier`, and `PortalBarrier` properties (`barrier_size`, `barrier_color`) in `world/village/village.tscn`.
- **Quest title & rewards:** Edit `data/quests/main_opening_ambush.tres` in the Godot Inspector (`auto_complete = true` completes the quest automatically when all objectives finish).
- **Custom Quest / Cutscene Music:** Set `bgm_id` on any `QuestData` (empty = keep zone BGM) or call `AudioManager.push_music_override(&"my_event", &"my_track_id")` and `AudioManager.pop_music_override(&"my_event")`. `main_opening_ambush.tres` uses `&"village_under_attack"` (`assets/audio/music/quests/village_under_attack.ogg`) and `SirKidnot` uses `&"kidnot_bgm"` (`assets/audio/music/npcs/kidnot_bgm.ogg`).
