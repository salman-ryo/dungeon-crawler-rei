# Plan — Skill-Tree Combo Expansion (3 → 4 → 5 Hits)

> **Status:** Planning (no code changes yet)
> **Goal:** Make the **WEAPONRY** skill tree expand each weapon's **basic attack combo** from **3 hits → 4 hits → 5 hits**, with all combo-extension nodes acting as **PASSIVE** upgrades (never occupying hotbar skill slots).

---

## Progression Overview

| Weapon Class | Base Combo (No Combo Skills) | Tier 2 Passive (`+4th Hit`) | Tier 3 Finisher Passive (`+5th Heavy Finisher`) |
| :--- | :--- | :--- | :--- |
| **Sword** (`SWORD`) | **3 hits:** CW slash → CCW backhand slash → wide sweeping CW slash | **`sword_lunge` (Passive):** Unlocks **Hit 4** — stronger forward cleave / reverse sweep (`+DMG`, scales per rank). | **`sword_final_blow` (Passive):** Unlocks **Hit 5** — **Super Thrust**: dashes forward *through* enemies along the facing vector (brief i-frames + enemy pass-through), piercing every enemy hit along the path with heavy damage + knockback. |
| **Axe** (`AXE`) | **3 hits:** Heavy CW cleave → heavy CCW cleave → heavy overhead chop (`OVERHEAD_SLAM`) | **`axe_reaper` (Passive):** Unlocks **Hit 4** — wide spinning/sweeping heavy cleave (`+DMG` & high armor/poise damage, scales per rank). | **`axe_final_blow` (Passive):** Unlocks **Hit 5** — **Leap Slam**: leaps upward (visual Y-offset arc + ground shadow + super-armor) and slams the ground, firing a **360° circular shockwave** that pushes all nearby enemies outward with heavy damage, armor break, hit-stop, and screen shake. |
| **Blade / Falchion** (`FALCHION`) | **3 hits:** Fast CW slash → fast CCW slash → quick CW slash | **`falchion_flurry` (Passive):** Unlocks **Hit 4** — quick double-edge reverse cut (`+DMG` / rapid follow-up, scales per rank). | **`falchion_final_blow` (Passive):** Unlocks **Hit 5** — **Crescent Flurry**: rapid multi-hit burst (`2 → 3 → 4` hits by rank) with low recovery lock-in and high elemental/crit proc frequency. |
| **Dual Wield** (2 × 1H) | Alternating Main-Hand / Off-Hand swings (`+25%` ASPD) | Keeps alternating speed + extends combo length to 4 hits | **Final Hit Override — `Cross Slash`:** X-shaped double slash on the final combo step hitting simultaneously with both weapons and rolling both elemental/status procs independently. |

---

## FSM & Combat Changes (`entities/player/player_combat.gd`)

1. **Expand `CombatState` Enum:**
   - Support `ATTACK_1`, `ATTACK_2`, `ATTACK_3`, `ATTACK_4`, `ATTACK_5` (replacing the fixed `% 3` combo wrap).
2. **Dynamic Combo Length Helper (`_get_max_combo_steps(used_wpn)`):**
   - `3` by default.
   - `4` if Tier 2 combo passive rank > 0 (`sword_lunge`, `axe_reaper`, `falchion_flurry`).
   - `5` if Tier 3 finisher passive rank > 0 (`sword_final_blow`, `axe_final_blow`, `falchion_final_blow`).
   - Wrap `_combo_index = (_combo_index + 1) % max_steps`.
3. **5th-Hit Special Motion Behaviors (inside the FSM `ATTACK_5` state):**
   - **`MotionType.SUPER_THRUST` (Sword Hit 5):**
     - Dash forward `~90–120px` (scales with `sword_final_blow` rank) over `ACTIVE` phase along `attack_facing`.
     - Brief i-frames + pass-through enemy collision (reuses/shares the dash pass-through pattern cleanly).
     - Pierces every enemy along the dash path once (`1.6x–2.0x` DMG + knockback + thrust lance VFX).
     - Ends cleanly in `RECOVERY` (cancelable into Block/Dash/Skill).
   - **`MotionType.JUMP_SLAM` (Axe Hit 5):**
     - `STARTUP` + airborne leap arc (`_sprite.position.y` lifts in a `sin(t * PI)` curve while ground shadow stays planted; **super-armor active**).
     - On landing (`ACTIVE` → slam frame): spawn `360°` circular shockwave ring (`72–88px` radius depending on rank), push all enemies outward with heavy knockback + stun/stagger + `2.0x` DMG + `2.5x` armor/poise mult + `90ms` hit-stop + screen shake.
   - **Blade Hit 5 (`multi_hit_count`):**
     - Rapid `2 / 3 / 4` hits by `falchion_final_blow` rank (`0.05s` apart), low recovery lock-in.

---

## Weapon Data Changes (`items/weapon_data.gd` & `items/attack_step_data.gd`)

1. **`items/attack_step_data.gd`:**
   - Add `MotionType.SUPER_THRUST` (keeping `MotionType.JUMP_SLAM` for Axe Hit 5 and `MotionType.OVERHEAD_SLAM` for grounded Axe Hit 3).
   - Add optional `pass_through_enemies: bool` / `grant_iframes: bool` flags (or handle cleanly from `MotionType.SUPER_THRUST` and `JUMP_SLAM`).
2. **`items/weapon_data.gd`:**
   - Update `build_default_sword_combo()`, `build_default_axe_combo()`, and `build_default_blade_combo()` to return **5-step arrays**:
     - Steps `0, 1, 2` = Base 3-hit combo.
     - Step `3` = Tier 2 unlocked 4th hit (stronger follow-up).
     - Step `4` = Tier 3 unlocked 5th heavy finisher (`SUPER_THRUST` for Sword, `JUMP_SLAM` for Axe, multi-hit flurry for Blade).
   - Keep `build_default_greatsword_combo()` deferred and `build_unarmed_combo()` as 2 hits.

---

## Skill Tree Changes (`skills/skill_database.gd`, `entities/player/player_skills.gd`)

1. **Convert Tier 2 Combo Nodes to `SkillKind.PASSIVE`:**
   - `sword_lunge` (already `PASSIVE`) → update description: *"Unlocks the 4th combo hit for Swords and boosts its damage."*
   - `axe_reaper` (`ACTIVE` → `PASSIVE`, `mp_cost = 0`, `cooldown_by_rank = []`) → *"Unlocks the 4th combo hit for Axes and boosts its damage."*
   - `falchion_flurry` (`ACTIVE` → `PASSIVE`, `mp_cost = 0`, `cooldown_by_rank = []`) → *"Unlocks the 4th combo hit for Blades/Falchions and boosts its damage."*
2. **Update Tier 3 Finisher Descriptions (already `PASSIVE`):**
   - `sword_final_blow`: *"Unlocks the 5th Sword combo hit: Super Thrust (piercing dash through enemies)."*
   - `axe_final_blow`: *"Unlocks the 5th Axe combo hit: Leap Slam (airborne jump into 360° shockwave pushback)."*
   - `falchion_final_blow`: *"Unlocks the 5th Blade combo hit: Crescent Flurry (rapid multi-hit burst)."*
3. **Save Compatibility:**
   - Existing `_scrub_non_active_slots()` in `PlayerSkills` automatically removes `sword_lunge`, `axe_reaper`, and `falchion_flurry` from any old save's hotbar slots.
4. **Update `skills/skill_executor.gd`:**
   - Remove/leave unused the old active-cast handlers for `sword_lunge`, `axe_reaper`, and `falchion_flurry` (since they now live directly in the basic combo FSM).

---

## Verification Plan
1. Test **unskilled** Sword, Axe, and Blade: verify each stops cleanly at **3 hits** and resets.
2. Unlock Tier 2 passive (`sword_lunge` / `axe_reaper` / `falchion_flurry`): verify it does **not** occupy a hotbar slot and extends the basic combo to **4 hits**.
3. Unlock Tier 3 passive (`sword_final_blow` / `axe_final_blow` / `falchion_final_blow`): verify the basic combo reaches **5 hits**:
   - **Sword Hit 5:** dashes straight *through* a line of enemies, piercing each once with thrust VFX.
   - **Axe Hit 5:** leaps into the air with super-armor, slams down, spawns the `360°` shockwave ring, and pushes enemies outward.
   - **Blade Hit 5:** fires rapid multi-hit crescent flurry.
4. Test **Dual Wield** final combo hit triggers **Cross Slash** with both elemental procs.
5. Verify **0 errors** via Godot MCP and update `docs/STATE_TRACKER.md`, `docs/features/arcuz-combat-rework/implement.md`, and `docs/guides/arcuz-combat-rework.md`.
