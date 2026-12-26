# Development Mode (`DevTools`) Guide

A built-in set of testing utilities for debugging gameplay, combat, quests, and map traversal without affecting release builds.

## Hotkeys

| Key | Feature | Effect |
| :--- | :--- | :--- |
| **`F1`** | **Invincible Mode** | Toggles god mode on/off. Player takes `0` damage and no knockback. |
| **`F2`** | **Quest Gate Bypass** | Toggles bypassing `ZonePortal` story/quest `required_flag` checks (enter the Dungeon directly without speaking to Sir Kidnot). |
| **`F3`** | **Full Heal** | Restores player `HP` and `MP` to maximum. |
| **`F4`** | **Level Up** | Grants enough XP to level up immediately (+1 level, or `Shift+F4` for +5). |
| **`F5`** | **+500 Gold** | Adds `500` gold to player progression. |
| **`F6`** | **2× Speed Boost** | Toggles `2.0x` movement speed for fast map traversal. |
| **`F7`** | **+5 Levels** | Grants 5 levels immediately. |
| **`F8`** | **+10 Skill Points** | Adds `10` skill points (`SP`). |
| **`F9`** | **Enemy Attack Debug Lines** | Toggles raw enemy normal-attack aim/range debug lines (`DEV_LINE`) ON/OFF (`OFF` by default in real gameplay). |
| **`F12`** | **Toggle Dev HUD** | Shows/hides the compact `[DEV]` status bar in the top-left corner. |

## How It Works & Release Safety

- **Autoload:** `DevTools` (`res://core/dev/dev_tools.gd`), registered in `project.godot`.
- **Automatic Release Disable:** `DevTools.is_dev_active()` requires `DEV_MODE_ENABLED and OS.is_debug_build()`. In release exports, `OS.is_debug_build()` is `false`, so all hotkeys and the HUD are automatically disabled.
- **Manual Disable:** To turn it off even in the editor/debug builds, open `core/dev/dev_tools.gd` and set:
  ```gdscript
  const DEV_MODE_ENABLED: bool = false
  ```
