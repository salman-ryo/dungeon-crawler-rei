# Guide — Arcuz 2 Style Weapons & Combat System

This guide explains how the new melee combat system works and how to customize weapons, shields, and skills in Godot.

## 1. How the Combat FSM Works
In `entities/player/player_combat.gd`, the player is always in one state:
- `IDLE` / `MOVE` — free to move, attack, block (with a shield), dash, or cast skills.
- `ATTACK_1` → `ATTACK_2` → `ATTACK_3` — each attack runs through three phases:
  1. **Startup** (wind-up, no damage yet)
  2. **Active** (geometric arc/radius hit check runs every physics tick, hitting each enemy once per strike)
  3. **Recovery** (cooldown before returning to `IDLE`)
- **Input Buffering:** Press Attack during the **last 40% of Active** or anytime during **Recovery** to automatically chain to the next combo step.
- **Canceling:** During **Recovery**, you can immediately cancel into **Block** (`RMB` / `L` with a shield), **Dash**, or any off-cooldown **Skill**.
- `BLOCK` — reduces frontal (`±65°`) damage by `70%` and negates knockback. Raising the shield inside the first **`150ms`** triggers a golden **Parry** (`100%` block, attacker stagger, and small heal).
- `SKILL` — locks normal attacks during skill animations (e.g. `Sword Lunge`, `Axe Reaper`, `Backstab`). Skills can turn on **super-armor** (`set_super_armor(true)`) so heavy hits cannot interrupt them.
- `HITSTUN` — brief stagger on heavy hits when super-armor is off.
- `DEAD` — clears visuals and locks input until respawn.

## 2. Geometric Arc Hitboxes
Instead of resizing a single `Area2D` polygon, `_perform_geometric_hits()` measures:
- **Distance** from player to enemy (`dist <= hit_radius`)
- **Angle** between `attack_facing` and enemy direction (`dot >= cos(deg_to_rad(hit_arc_deg * 0.5))`)

This makes Blade (`75° / 40px`), Sword (`110° / 52px`), and Axe (`160° / 60px`) exact and easy to tune per step.

## 3. Weapon Class Combos (3 → 4 → 5 Hits) & Off-Hand Styles
Every weapon starts with a **3-hit combo** and expands as you unlock its **PASSIVE** skill tree nodes (none of them occupy hotbar slots):
- **Escalating Sword Combo (`SWORD`):**
  1. **Hit 1 (`SLASH_CW`):** Forehand diagonal slash (`95/115/150ms`, `4px` step).
  2. **Hit 2 (`SLASH_CCW`):** Snappy reverse backhand slash (`75/105/135ms`, `7px` step, opposite-tilted slash arc + backhand crescent trail).
  3. **Hit 3 (`SLASH_CW`):** Wide horizontal finisher cleave (`110/125/165ms`, `135° / 58px`, `1.22x` DMG, `12px` step, finisher arc trail + light screen shake).
  4. **Hit 4 (`sword_lunge` Passive — `THRUST`):** Big Piercing Lunge Thrust (`1.45–1.75x` DMG, `32–44px` forward lunge, `24px` blade extension, tapered lance/shock-ring/speed-streak VFX, `65ms` hit-stop + rumble shake).
  5. **Hit 5 (`sword_final_blow` Passive — `SUPER_THRUST`):** Dash-through Piercing Thrust (`96–128px` pass-through + i-frames + massive sonic lance + heavy rumble shake).
- **Escalating Axe Combo (`AXE`):**
  1. **Hit 1–2 (`SLASH_CW` / `SLASH_CCW`):** Heavy wide cleaves (`160° / 60px`).
  2. **Hit 3 (`OVERHEAD_SLAM`):** Heavy overhead chop (`205/150/265ms`, `115° / 64px`, `1.70x` DMG, `12px` lunge, vertical chop arc + dust puffs + chop shake).
  3. **Hit 4 (`axe_reaper` Passive — `SPIN_CLEAVE`):** Full **360° Reaper Spin Cleave** (`360° / 68px`, `1.90–2.20x` DMG, `2.5–2.9x` armor break, `360°` weapon sweep + glowing spin ring + rumble shake).
  4. **Hit 5 (`axe_final_blow` Passive — `JUMP_SLAM`):** Airborne Leap Slam (`360°` front-flip + super-armor + `76–92px` ground shockwave ring, radial cracks, dust burst + max shake).
- **Blade (`FALCHION`) Tier 2 & 3:** `falchion_flurry` unlocks Hit 4; `falchion_final_blow` unlocks Hit 5 **Crescent Flurry** (`2 / 3 / 4` rapid hits).
- **Dual Wield**: when `dual_wield` is unlocked and two 1H weapons are equipped, attacks alternate Main-Hand / Off-Hand (`+25%` ASPD), `BLOCK` is disabled, and the **final combo hit** becomes **Cross Slash** (hits simultaneously with both weapons and triggers both weapons' elemental procs independently).

## 4. Damage & Armor Penetration Formula
In `combat/damage_resolver.gd`:
```text
raw_dmg = (base_atk + weapon_dmg) * attack_mult * (is_crit ? crit_mult : 1.0)
effective_def = max(0, target_defense - (player_armor_pen * armor_damage_mult))
final_dmg = max(1, raw_dmg - effective_def)
```
Heavy Axes have `armor_damage_mult = 2.0`, so they punch through armored enemies much harder than Blades (`0.6`), while fast Blades excel at rolling elemental bonuses and status procs.

## 5. How to Add a New Weapon or Shield
- **New Weapon:** Duplicate an existing `.tres` in `data/items/weapons/`, set `weapon_type` (`0` = Sword, `1` = Axe, `2` = Falchion), optionally set `weapon_damage`, and leave `combo_steps` empty to automatically inherit the class's 3-hit Arcuz 2 combo.
- **New Shield:** Duplicate `data/items/shields/wooden_buckler.tres`, tweak `block_damage_reduction`, `block_angle_deg`, `parry_window_ms`, and `parry_heal_flat`/`parry_heal_pct_max_hp`.
