# UI Art & Asset Checklist (Manual Tasks)

This checklist lists the art files and fonts you can drop in to replace the current flat `StyleBoxFlat` placeholders and upgrade the `1920x1080` HD UI while keeping the `480x270` pixel-art game world crisp.

> **General Export Rules**
> - **Format:** `.png` with transparent background (`.ttf` / `.otf` for fonts).
> - **Filtering:** Keep **Nearest** texture filtering (no blur).
> - **9-Slice Frames:** Draw thin crisp borders so they scale cleanly inside Godot `StyleBoxTexture` with `texture_margin_*` set to the border thickness.

---

## 1. Custom Pixel Font (Auto-Loads Immediately)
Drop your chosen crisp pixel-art font at:

| File Path | Notes |
| :--- | :--- |
| `assets/fonts/pixel_font.ttf` | Automatically loaded by `ui/player_menu_theme.gd` (`FONT_TITLE = 38`, `FONT_HEADING = 28`, `FONT_BODY = 20`, `FONT_SMALL = 16`, `FONT_TINY = 14`). Good free options: *Press Start 2P*, *Silkscreen*, *VT323*, *Pixelify Sans*, *m5x7*, or *Silver*. |

---

## 2. 9-Slice UI Frames & Panels (`assets/art/ui/frames/`)
Replace the procedural `StyleBoxFlat` boxes used in `PlayerMenuTheme`, `DialogueUI`, `QuestTrackerHUD`, `DungeonMinimap`, and modals.

| Suggested File Path | Base Size | Purpose |
| :--- | :--- | :--- |
| `assets/art/ui/frames/panel_main.png` | `32x32` or `48x48` | Main modal window border (`PlayerMenuUI`, `StashUI`, `SaveLoadUI`, `SettingsMenuUI`, `GemAltarUI`, `ZoneSelectUI`). |
| `assets/art/ui/frames/panel_sub.png` | `24x24` | Inner sub-panels / cards (`AttributesTab`, `InventoryTab`, `SkillTreeTab`, `QuestsTab`). |
| `assets/art/ui/frames/panel_dialogue.png` | `48x48` | Ornate NPC `DialogueUI` box border + `LocationBanner`. |
| `assets/art/ui/frames/panel_tooltip.png` | `24x24` | Hover tooltip frame for items and skills. |
| `assets/art/ui/frames/btn_normal.png` | `24x24` | Default button state. |
| `assets/art/ui/frames/btn_hover.png` | `24x24` | Hovered button state (brighter rim / highlight). |
| `assets/art/ui/frames/btn_pressed.png` | `24x24` | Pressed / active button state. |
| `assets/art/ui/frames/btn_disabled.png` | `24x24` | Disabled / locked button state. |
| `assets/art/ui/frames/bar_hp_bg.png` / `bar_hp_fill.png` | `16x8` | Player HP bar frame and fill. |
| `assets/art/ui/frames/bar_mp_bg.png` / `bar_mp_fill.png` | `16x8` | Player MP bar frame and fill. |
| `assets/art/ui/frames/bar_exp_bg.png` / `bar_exp_fill.png` | `16x8` | EXP / loading progress bar frame and fill. |

---

## 3. Slot Frames (`assets/art/ui/slots/`)
Used by `SkillHotbar`, `InventoryTab`, `StashUI`, `SkillTreeTab`, and `GemAltarUI`.

| Suggested File Path | Base Size | Purpose |
| :--- | :--- | :--- |
| `assets/art/ui/slots/slot_empty.png` | `24x24` or `32x32` | Standard empty slot background. |
| `assets/art/ui/slots/slot_selected.png` | `24x24` or `32x32` | Highlighted / selected / equipped slot border. |
| `assets/art/ui/slots/slot_hotbar.png` | `24x24` or `32x32` | `SkillHotbar` slot frame (drawn at `76x76` in HD). |
| `assets/art/ui/slots/slot_locked.png` | `24x24` or `32x32` | Locked stash / skill slot overlay (optional padlock icon). |

---

## 4. UI Icons (`assets/art/ui/icons/`)
Keep all icons on a consistent grid (e.g. `16x16` or `24x24` crisp pixel art).

| Category | Suggested Files |
| :--- | :--- |
| **Menu Tabs** | `tab_bag.png`, `tab_attributes.png`, `tab_skills.png`, `tab_quests.png` |
| **HUD / Currencies** | `icon_gold.png`, `icon_hp_heart.png`, `icon_mp_drop.png`, `icon_weight.png`, `icon_sp.png`, `icon_ap.png` |
| **Elements** | `elem_physical.png`, `elem_fire.png`, `elem_ice.png`, `elem_lightning.png`, `elem_poison.png` (matching your `ElementType` colors) |
| **Controls / Hints** | `icon_close_x.png`, `icon_arrow_up.png`, `icon_arrow_down.png`, `icon_quest_active.png`, `icon_quest_complete.png` |

---

## 5. How to Hand Them Off
1. Place any files you make into the folders above (`assets/fonts/` and `assets/art/ui/...`).
2. You do **not** have to deliver everything at once—even starting with `assets/fonts/pixel_font.ttf` + `panel_main.png` + `btn_normal.png` will immediately transform the whole UI.
3. Let me know which files you added and I'll wire them into `PlayerMenuTheme` and the individual scenes.
