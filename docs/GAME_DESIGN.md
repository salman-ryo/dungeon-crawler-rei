# Dungeon Hack & Slash — Game Design & Feature Roadmap

## 1. End Goal & Vision
A crisp **480x270 pixel-art top-down hack-and-slash procedural dungeon crawler** inspired by **Arcuz**, combining snappy real-time melee combat, active/passive skill builds, and loot-driven RPG progression with **repeatable procedural room-and-corridor dungeons**.

- **Engine & Visual Target:** Godot 4.7 (`480x270` viewport, `Nearest` texture filtering, 2D pixel snapping).
- **Progression Model:** **Hybrid Hub + Procedural Dungeon** — players keep persistent character levels, allocated stats, unlocked skills, and equipped gear while delving into procedurally generated dungeon floors.
- **Initial Milestone (Vertical Slice):** 1 complete dungeon biome, 3–5 distinct enemy types, 1 mini-boss, 1 floor boss, a core Arcuz-style active/passive skill set, basic loot/equipment, and a functional hub/dungeon loop.

---

## 2. Core Gameplay Loop
1. **Hub Preparation:** Allocate stat points (`STR`, `AGI`, `VIT`, `INT`), unlock/upgrade active & passive skills, equip/swap gear, and restock potions.
2. **Dungeon Delve:** Enter a procedurally generated floor of interconnected rooms and corridors (combat rooms, treasure/shrine rooms, a mini-boss room, and a boss portal).
3. **Real-Time Combat:** Chain 3-hit melee combos, dash-dodge enemy telegraphs, and weave active hotbar skills (`MP` + cooldowns) while managing `HP` and `MP`.
4. **Loot & Growth:** Defeat enemies and open chests for gold, potions, and tiered equipment (`Common` -> `Uncommon` -> `Rare` -> `Epic`), earning `XP` to level up.
5. **Boss & Return:** Defeat the mini-boss and floor boss to unlock deeper floors or return safely to the hub with persistent rewards.

---

## 3. Core Design Pillars
1. **Snappy Pixel-Art Combat:** Responsive 8-way movement, directional 3-hit melee combos, invulnerability/dash windows, clear enemy telegraphs, hit-stop, knockback, and subtle camera shake.
2. **Arcuz-Style Skills & Builds:** Active hotbar skills (dash strike, spin slash, elemental projectiles/AoE) paired with passive stat/mastery trees (`STR`, `AGI`, `VIT`, `INT`) so builds feel distinct.
3. **Procedural Room-and-Corridor Dungeons:** Deterministic seed-friendly room graphs with locked combat encounters, treasure/shrine rooms, minimap discovery, and escalating difficulty.
4. **Persistent Gear & Loot Loop:** Meaningful weapon/armor/shield/potion drops with rarity tiers and stat modifiers that carry back to the hub.

---

## 4. Complete Feature Roadmap (Implement One by One)

Each feature gets its own spec in `docs/features/<featurename>/implement.md` before or during implementation.

### Phase 0 — Foundation Prototype (Current)
1. **`project-setup`** *(Done)* — `480x270` pixel-art config, input actions, and `scenes/` / `scripts/` / `assets/` / `data/` / `docs/` structure.
2. **`player`** *(Done — v1)* — `CharacterBody2D` movement, dash with cooldown, and directional `MeleeHitbox` with knockback.
3. **`enemy`** *(Done — v1)* — `16x16` chase enemy with `max_hp = 3`, knockback, white hit-flash, real-time hit-stop, camera shake, and clean death cleanup.
4. **`mini-boss`** *(Done — v1)* — Tankier/slower `MiniBoss` variant (`max_hp = 10`, `move_speed = 20.0`) reusing `enemy.gd`.
5. **`arena`** *(Done — v1)* — Bounded `480x270` test arena with `Player`, 3 enemies, `MiniBoss`, and `Camera2D`.

### Phase 1 — Core Combat & Player Survival (Vertical Slice)
6. **`player-combat-combo`** *(Planned)* — 3-hit melee combo chain (distinct swing arcs, timing windows, combo finisher knockback/damage multiplier, input buffering).
7. **`player-health-and-hurtbox`** *(Planned)* — Player `HP`, `MP`, hurtbox, invulnerability frames (i-frames) on hit/dash, knockback, and death/respawn flow.
8. **`enemy-ai-and-attacks`** *(Planned)* — Enemy state machine (`Idle`, `Chase`, `Telegraph`, `Attack`, `Stagger`), contact/melee attack hitboxes, and distinct enemy archetypes (e.g., Rusher, Ranged Caster, Shielded Brute).
9. **`mini-boss-ai`** *(Planned)* — Dedicated `MiniBoss` attack patterns (telegraphed slam/charge, multi-phase enrage, boss HP bar).
10. **`hud-and-ui`** *(Planned)* — Pixel-art HUD: `HP`/`MP` bars, `XP` bar + level indicator, active skill hotbar with cooldown/MP overlays, and floating damage numbers.

### Phase 2 — Arcuz-Style Skills & RPG Progression
11. **`stats-and-leveling`** *(Planned)* — `XP` gain on enemy kills, level-up rewards, and allocatable attributes (`STR`, `AGI`, `VIT`, `INT`) affecting damage, crit/speed, max HP, and max MP/skill power.
12. **`active-skills`** *(Planned)* — Data-driven `SkillData` resources (`data/skills/`) and hotbar slots (e.g., Dash Strike, Spin Slash, Fireball, Frost Nova, Lightning Bolt) with `MP` cost, cooldowns, and projectile/AoE scenes.
13. **`passive-skill-tree`** *(Planned)* — Unlockable/upgradable passive nodes and skill rank progression UI (weapon mastery, crit chance, lifesteal, cooldown reduction, dash mastery).

### Phase 3 — Equipment, Loot & Hub
14. **`items-and-loot`** *(Planned)* — `ItemData` resources (`data/items/`) for weapons, armor, shields, and consumables (`HP`/`MP` potions) with rarity tiers (`Common`, `Uncommon`, `Rare`, `Epic`), world drop pickups, and chests.
15. **`inventory-and-equipment`** *(Planned)* — Inventory grid/list UI, equip slots (Weapon, Armor, Shield, Accessory), quick-use potion slot, and stat recalculation.
16. **`hub-town`** *(Planned)* — Safe hub scene (`scenes/hub.tscn`) with dungeon entrance portal, stat/skill shrine or NPC, storage/merchant, and scene transition to/from dungeon floors.
17. **`save-load`** *(Planned)* — Persistent JSON/Resource save system for player level, stats, skills, inventory, equipped gear, and unlocked floors.

### Phase 4 — Procedural Dungeon & Vertical Slice Boss
18. **`procedural-dungeon`** *(Planned)* — Room-and-corridor dungeon generator (`TileMapLayer` floor/walls, start room, locked combat rooms with wave triggers, treasure/shrine rooms, mini-boss room, and boss portal room).
19. **`minimap`** *(Planned)* — Fog-of-war room minimap in the HUD showing visited rooms, current room, treasure/shrine icons, and boss room.
20. **`floor-boss`** *(Planned)* — Biome 1 Floor Boss with multi-pattern telegraphed attacks, phase transition, boss health bar, and floor-clear reward portal.

### Phase 5 — Polish, Art, Audio & Expansion (Post-Vertical Slice)
21. **`pixel-art-sprites-and-animations`** *(Planned)* — Replace `ColorRect` placeholders with animated `Sprite2D`/`AnimationPlayer` spritesheets for player, enemies, bosses, tilesets, and VFX.
22. **`audio-and-juice`** *(Planned)* — SFX (slash, hit, dash, skill casts, pickups, UI) and biome/boss music, plus hit particles and screen transitions.
23. **`additional-biomes-and-endless`** *(Planned)* — Biome 2 & 3 tilesets, new enemy/boss rosters, and scaling deeper dungeon floors.
