# Monster Roster & Elemental Variant / Mini-Boss System

> **Status:** Planning & Design Document (No game code modified yet)  
> **Depends On:** [`docs/elemental_system_plan.md`](elemental_system_plan.md) (`ElementType`, `DamagePacket`, `ElementalProfile`, `StatusEffectComponent`)  
> **Goal:** Classify all 29 existing enemy scenes by attack type and default element, and define a modular modifier system that turns any base monster into an Elite, Elemental Variant, or Elemental Mini-Boss at spawn time.

---

## 1. Base Monster Roster (All 29 Existing Scenes)

All enemies currently inherit `scripts/enemy/enemy.gd` (`Enemy`), with `Mage` (`scripts/enemy/mage/mage.gd`) and `DragonBoss` (`scripts/dragon_boss.gd`) extending it. Note that **Ranged** and **Hybrid** classifications below represent the intended combat role; enemies other than `DragonBoss` currently use `Enemy`'s melee lunge until a shared ranged projectile/attack module is added.

### 1.1 Standalone Enemies & Bosses (4 Scenes)

| Monster | Scene Path | Current Stats (`HP` / `SPD` / `DMG`) | Attack Type | Default Element | Default Status / Combat Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Spider** *(Prototype Enemy)* | `scenes/enemy.tscn` | `30` / `55` / `10` | **Melee** | `POISON` | Fast bite lunge; low-potency **Poison** proc on hit; weak to `FIRE`. |
| **Mage** | `scenes/mage.tscn` | `100` / `500` *(override)* / `10` | **Ranged** | `ARCANE` | Fires `ARCANE` bolts from range; applies **Arcane Mark**; resists `ARCANE`. |
| **Orc** *(Base Mini-Boss)* | `scenes/orc.tscn` | `100` / `20` / `10` | **Melee** | `PHYSICAL` | Heavy alternating `attack1`/`attack2` swings; high knockback resistance; neutral resists. |
| **Dragon Boss** | `scenes/dragon_boss.tscn` | `200` / `48` / `18` melee, `12` proj | **Hybrid** | `FIRE` | Melee bite/claw + ranged `DragonProjectile` fireball (`FIRE` + **Burn**); resists `FIRE`, weak to `ICE`, immune to Freeze stun. |

---

### 1.2 Monster Pack Enemies (25 Scenes Across 8 Families)

All 25 scenes inherit `scenes/enemies/monster_base.tscn` and use 4-directional `SpriteFrames` in `data/enemies/sprite_frames/`.

#### Bat Family (`scenes/enemies/bat/`) — Fast, Fragile Swarmers
| Monster | Scene Path | Current Stats (`HP` / `SPD` / `DMG`) | Attack Type | Default Element | Default Status / Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Cave Bat** | `bat/bat_cave.tscn` | `20` / `75` / `10` | **Melee** | `PHYSICAL` | Quick swoop bite; baseline physical swarmer. |
| **Jade Bat** | `bat/bat_jade.tscn` | `20` / `75` / `10` | **Melee** | `POISON` | Venomous fang swoop (**Poison** proc); resists `POISON`. |
| **Night Bat** | `bat/bat_night.tscn` | `20` / `75` / `10` | **Melee** | `ARCANE` | Shadow/arcane-touched swoop (**Arcane Mark**); resists `ARCANE`. |

#### Ghost Family (`scenes/enemies/ghost/`) — Evasive Spectral Casters/Skirmishers
| Monster | Scene Path | Current Stats (`HP` / `SPD` / `DMG`) | Attack Type | Default Element | Default Status / Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Bog Ghost** | `ghost/ghost_bog.tscn` | `30` / `65` / `10` | **Hybrid** | `POISON` | Spectral touch + short-range toxic wisp (**Poison**); resists `POISON`, weak to `FIRE`. |
| **Ember Ghost** | `ghost/ghost_ember.tscn` | `30` / `65` / `10` | **Ranged** | `FIRE` | Launches cinder bolts (**Burn**); resists `FIRE`, weak to `ICE`. |
| **Shade Ghost** | `ghost/ghost_shade.tscn` | `30` / `65` / `10` | **Hybrid** | `ICE` | Chilling touch + frost bolt (**Chill**); resists `ICE`, weak to `FIRE`. |

#### Goblin Archer Family (`scenes/enemies/goblin_archer/`) — Ranged Raiders
| Monster | Scene Path | Current Stats (`HP` / `SPD` / `DMG`) | Attack Type | Default Element | Default Status / Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Desert Goblin Archer** | `goblin_archer/goblin_archer_desert.tscn` | `30` / `55` / `10` | **Ranged** | `PHYSICAL` | Fires physical arrows / thrown axes; keeps distance from player. |
| **Dusk Goblin Archer** | `goblin_archer/goblin_archer_dusk.tscn` | `30` / `55` / `10` | **Ranged** | `ARCANE` | Fires shadow-tipped bolts (**Arcane Mark**). |
| **Forest Goblin Archer** | `goblin_archer/goblin_archer_forest.tscn` | `30` / `55` / `10` | **Ranged** | `POISON` | Fires venom-tipped arrows (**Poison** proc). |

#### Ladybird Family (`scenes/enemies/ladybird/`) — Agile Elemental Insects
| Monster | Scene Path | Current Stats (`HP` / `SPD` / `DMG`) | Attack Type | Default Element | Default Status / Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Mint Ladybird** | `ladybird/ladybird_mint.tscn` | `30` / `60` / `10` | **Melee** | `ICE` | Frost-carapace ram (**Chill**); resists `ICE`, weak to `FIRE`. |
| **Ruby Ladybird** | `ladybird/ladybird_ruby.tscn` | `30` / `60` / `10` | **Melee** | `FIRE` | Heated shell dash (**Burn**); resists `FIRE`, weak to `ICE`. |
| **Sun Ladybird** | `ladybird/ladybird_sun.tscn` | `30` / `60` / `10` | **Melee** | `LIGHTNING` | High-speed static charge (**Shock**); resists `LIGHTNING`. |

#### Mushroom Family (`scenes/enemies/mushroom/`) — Durable Spore Bruisers
| Monster | Scene Path | Current Stats (`HP` / `SPD` / `DMG`) | Attack Type | Default Element | Default Status / Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Chanterelle Mushroom** | `mushroom/mushroom_chanterelle.tscn` | `40` / `42` / `10` | **Melee** | `PHYSICAL` | Sturdy headbutt; slow but tanky early-floor bruiser. |
| **Inkcap Mushroom** | `mushroom/mushroom_inkcap.tscn` | `40` / `42` / `10` | **Hybrid** | `POISON` | Melee slam + short-range spore puff (**Poison**); weak to `FIRE`. |
| **Moss Mushroom** | `mushroom/mushroom_moss.tscn` | `40` / `42` / `10` | **Melee** | `POISON` | Regenerating/mossy melee slam (**Poison**); weak to `FIRE`. |

#### Rhino Beetle Family (`scenes/enemies/rhino_beetle/`) — Armored Chargers
| Monster | Scene Path | Current Stats (`HP` / `SPD` / `DMG`) | Attack Type | Default Element | Default Status / Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Mahogany Rhino Beetle** | `rhino_beetle/rhino_beetle_mahogany.tscn` | `50` / `45` / `15` | **Melee** | `PHYSICAL` | Heavy horn charge; high physical `DEF`, weak to `LIGHTNING`. |
| **Rose Rhino Beetle** | `rhino_beetle/rhino_beetle_rose.tscn` | `50` / `45` / `15` | **Melee** | `FIRE` | Blazing horn charge (**Burn**); resists `FIRE`, weak to `ICE`. |
| **Scarab Rhino Beetle** | `rhino_beetle/rhino_beetle_scarab.tscn` | `50` / `45` / `15` | **Melee** | `LIGHTNING` | Electrified horn charge (**Shock**); resists `LIGHTNING`. |

#### Slime Family (`scenes/enemies/slime/`) — Elemental Oozes
| Monster | Scene Path | Current Stats (`HP` / `SPD` / `DMG`) | Attack Type | Default Element | Default Status / Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Acid Slime** | `slime/slime_acid.tscn` | `30` / `50` / `10` | **Melee** | `POISON` | Corrosive body slam (**Poison**); resists `POISON`. |
| **Ember Slime** | `slime/slime_ember.tscn` | `30` / `50` / `10` | **Melee** | `FIRE` | Molten lunge (**Burn**); resists `FIRE`, weak to `ICE`. |
| **Grape Slime** | `slime/slime_grape.tscn` | `30` / `50` / `10` | **Melee** | `ARCANE` | Arcane ooze slam (**Arcane Mark**); resists `ARCANE`. |
| **Honey Slime** | `slime/slime_honey.tscn` | `30` / `50` / `10` | **Melee** | `PHYSICAL` | Sticky physical slam (optional minor slow); neutral resists. |

#### Stag Beetle Family (`scenes/enemies/stag_beetle/`) — Heavy Pincer Tanks
| Monster | Scene Path | Current Stats (`HP` / `SPD` / `DMG`) | Attack Type | Default Element | Default Status / Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Amethyst Stag Beetle** | `stag_beetle/stag_beetle_amethyst.tscn` | `50` / `48` / `15` | **Melee** | `ARCANE` | Arcane pincer crush (**Arcane Mark**); resists `ARCANE`. |
| **Emerald Stag Beetle** | `stag_beetle/stag_beetle_emerald.tscn` | `50` / `48` / `15` | **Melee** | `POISON` | Venomous pincer crush (**Poison**); resists `POISON`. |
| **Verdigris Stag Beetle** | `stag_beetle/stag_beetle_verdigris.tscn` | `50` / `48` / `15` | **Melee** | `ICE` | Frost-edged pincer crush (**Chill**); resists `ICE`, weak to `FIRE`. |

---

## 2. Reusable Variant & Mini-Boss Modifier System

To support procedural dungeons without creating dozens of duplicate `.tscn` files, **any base monster** (such as `orc.tscn` or `goblin_archer_forest.tscn`) can be spawned with a **Tier Modifier** + an optional **Elemental Infusion** rolled at spawn time.

### 2.1 Spawn Tiers & Roll Chances

| Tier | Default Roll Weight | Scale Multiplier | HP Multiplier | Damage Multiplier | Speed Multiplier | EXP / Loot Multiplier | Stagger Behavior |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Normal** | `80%` | `1.0x` | `1.0x` | `1.0x` | `1.0x` | `1.0x` | Normal (`stagger_on_hit = true`) |
| **Elemental Variant** | `12%` | `1.05x` | `1.35x` | `1.15x` | `1.05x` | `1.5x` | Normal |
| **Elite** | `6%` | `1.20x` | `2.0x` | `1.35x` | `1.12x` | `2.5x` | Reduced stagger (`50%` cooldown) |
| **Elemental Mini-Boss** | `2%` *(or guaranteed in Mini-Boss rooms)* | `1.40x` | `3.5x` | `1.60x` | `1.18x` | `5.0x` + guaranteed gear/orb roll | Unstaggerable (`stagger_on_hit = false`), Freeze -> heavy Chill |

> Floor depth in the procedural dungeon can shift these weights (e.g., Floor 1 has `0%` Mini-Boss random spawns in normal rooms, while Floor 3+ increases Elite/Variant weights).

---

### 2.2 Modular Data Resources

```
scripts/enemy/
├── enemy_variant_data.gd      # @tool Resource: tier, scale, stat multipliers, unlocked attacks
├── elemental_infusion_data.gd # @tool Resource: ties ElementType -> tint, aura, profile, proc
└── enemy_variant_applier.gd   # Static helper called at spawn to configure an Enemy node
```

1. **`ElementalInfusionData` (1 `.tres` per Element):**
   Ties gameplay mechanics and visual identity together in a single source of truth:
   - `element: ElementType.Element` (`FIRE`, `ICE`, `LIGHTNING`, `POISON`, `ARCANE`)
   - `prefix: String` (`"Blazing"`, `"Frozen"`, `"Storm"`, `"Venomous"`, `"Arcane"`)
   - `tint_color: Color` & `tint_strength: float`
   - `aura_color: Color` & `aura_style` (embers, frost, sparks, spores, runes)
   - `elemental_profile: ElementalProfile` (e.g., `+50%` resist to its own element, `-50%` weakness to counter element)
   - `bonus_elemental_ratio: float` (e.g., `0.40` = converts/adds `40%` of attack damage as that element)
   - `on_hit_proc: StatusProcData` (e.g., `25%`–`40%` chance to apply Burn / Chill / Shock / Poison / Arcane Mark)

2. **`EnemyVariantData` (Tier / Archetype Preset):**
   - `tier_name: String` (`"Elite"`, `"Mini-Boss"`)
   - `scale_multiplier: float`
   - `hp_mult`, `damage_mult`, `speed_mult`, `exp_mult`
   - `grant_super_armor: bool` (`stagger_on_hit = false`)
   - `unlocked_attacks: Array[EnemyAttackModule]` (extra attack patterns unlocked by this tier)

---

### 2.3 Visual Pipeline: Shader Tinting, Scale & Aura

1. **Shader Color Tinting (Why Shader > `modulate`):**
   - Using `CanvasItem.modulate` multiplies dark outlines and conflicts with `Enemy` hurt flashes (`Color(1.5, 0.35, 0.35)`) and `StatusEffectComponent` tints.
   - Instead, attach a lightweight `enemy_variant.gdshader` (`ShaderMaterial` on `EnemyVisual` when a variant is applied) with:
     - `uniform vec4 variant_tint : source_color` — shifts midtones/highlights toward the infused element while preserving dark pixel-art outlines (`luminance < 0.15`).
     - `uniform float tint_strength : hint_range(0.0, 1.0) = 0.45`
     - `uniform float hit_flash : hint_range(0.0, 1.0) = 0.0` — white impact flash handled cleanly inside the shader without overwriting `variant_tint`.
     - `uniform vec4 status_tint : source_color` & `uniform float status_strength` — layers Burn/Chill/Poison feedback on top.

   **Element-to-Tint & Aura Mapping:**
   | Element | Prefix | Shader Tint (`variant_tint`) | Aura Visual (`ElementalAura`) |
   | :--- | :--- | :--- | :--- |
   | `FIRE` | *Blazing / Ember* | Warm Orange-Red (`#FF6A2B`) | Rising ember sparks + subtle orange ground ring |
   | `ICE` | *Frozen / Frost* | Pale Cyan-Blue (`#5CE1FF`) | Floating frost motes + icy blue rim glow |
   | `LIGHTNING` | *Storm / Volt* | Electric Yellow-White (`#FFE047`) | Crackling arc ticks + bright gold pulse |
   | `POISON` | *Venomous / Toxic* | Toxic Acid Green (`#57E34E`) | Rising spore/acid bubbles + green mist ring |
   | `ARCANE` | *Arcane / Void* | Deep Violet-Purple (`#B85CFF`) | Orbiting rune motes + purple aura ring |

2. **Scale Increase & Layout Compensation:**
   - Apply `scale_multiplier` to `EnemyVisual` (and `BodyCollision` / `Hurtbox` by `lerpf(1.0, scale_multiplier, 0.6)` so bigger Mini-Bosses feel substantial without unfair hitboxes).
   - Multiply `hp_bar_offset.y` and `separation_radius` by `scale_multiplier` so the overhead `EnemyHPBar` and Mini-Boss crown/element badge sit cleanly above the scaled sprite.

3. **Visual Aura (`ElementalAura` Node):**
   - Instantiate a lightweight `ElementalAura` (`Node2D` with `_draw()` pulsing ground ring + `CPUParticles2D` / `GPUParticles2D` pixel particles) as a child of `Enemy` at `z_index = -1`.
   - Normal Elemental Variants get a subtle `6px` ground glow; **Elites** add rising particles; **Mini-Bosses** add a pulsing elemental ring + particles + a small crown/element icon next to their nameplate.

---

### 2.4 Unlocked Extra Attacks (Hybrid Promotion)

When `EnemyVariantApplier` promotes a monster to **Elite** or **Mini-Boss**, it can attach extra attack modules from `unlocked_attacks` so a familiar model gains threatening new moves:

| Base Archetype | Example Monster | Normal Attack | Unlocked Elite / Mini-Boss Attacks |
| :--- | :--- | :--- | :--- |
| **Melee Bruiser** | `Orc`, `Rhino Beetle`, `Stag Beetle` | Melee lunge / swing | **1. Ranged Elemental Throw:** Throws a spinning axe/rock projectile infused with its rolled element when target is at mid-range (`55–130 px`).<br>**2. Shockwave Slam (Mini-Boss):** Telegraphed AoE ring around itself (`SkillAoeRing`-style) that deals elemental damage + proc. |
| **Ranged Skirmisher** | `Goblin Archer`, `Mage`, `Ember Ghost` | Single projectile | **1. 3-Way Spread Shot:** Fires 3 elemental arrows/bolts in a `30°` fan.<br>**2. Backstep / Melee Strike:** Quick melee slash + dash-back when the player enters `< 30 px`. |
| **Swarmer / Ooze** | `Bat`, `Slime`, `Ladybird` | Fast contact lunge | **1. Elemental Nova on Death (Variant/Mini-Boss):** Bursts a small elemental puddle/ring on death.<br>**2. Triple Dash Chain (Mini-Boss):** Performs 2–3 rapid telegraphed lunges in sequence. |

---

## 3. Example Procedural Spawns

Using one base `goblin_archer_forest.tscn` or `orc.tscn` scene, the procedural spawner can produce:
1. **Storm Goblin Archer *(Elemental Variant)*:** Yellow-tinted shader, crackling spark particles, fires `LIGHTNING`-infused arrows with **Shock** proc, resists `LIGHTNING`.
2. **Arcane Orc Raider *(Elite)*:** `1.2x` scale, purple-aura + violet shader tint, `2.0x` HP, deals `PHYSICAL + ARCANE` melee swings + unlocks **Ranged Arcane Axe Throw** at mid-range.
3. **Blazing Stag Beetle *(Elemental Mini-Boss)*:** `1.4x` scale, `3.5x` HP, unstaggerable, orange-red shader tint + ember ring aura, charges with `FIRE` pincers + unlocks **Fire Shockwave Slam**.

---

## 4. Dungeon Mob Groups & Progression

To prepare for future procedural dungeons without designing the generator itself yet, enemies and encounter packs are structured using **role tags**, **biome/element tags**, and **floor-tier encounter tables** so any room spawner can query balanced, synergistic groups cleanly.

### 4.1 Encounter & Tag Data Structure

Each base enemy scene and encounter group carries lightweight metadata (`EnemyEncounterMeta` / `EncounterGroupData` `@tool Resource`):

- **Role Tags (`RoleTag`):**
  - `FRONTLINE`: High-HP/armored melee anchors that hold space (`Orc`, `Mushroom`, `Rhino Beetle`, `Stag Beetle`).
  - `SWARMER`: Fast, low-HP rushers that pressure player positioning (`Bat`, `Slime`, `Spider`, `Ladybird`).
  - `RANGED`: Backline projectile attackers (`Goblin Archer`, `Mage`, `Ember Ghost`).
  - `ELEMENTAL_THREAT`: Enemies with strong elemental procs/debuffs (`Acid/Ember/Grape Slime`, `Inkcap Mushroom`, `Bog/Shade Ghost`).
  - `MINI_BOSS`: Promoted Elite/Mini-Boss or `Orc` / `DragonBoss` centerpiece.
- **Encounter Group Resource (`EncounterGroupData`):**
  - `group_id: StringName`, `min_floor: int`, `max_floor: int`, `biome_tags: Array[StringName]`
  - `slots: Array[EncounterSlot]` (each slot specifies `enemy_scene` or `role_tag`, `min_count`, `max_count`, `forced_tier` or `variant_roll_allowed`)
  - `mini_boss_rule`: `NONE`, `CHANCE` (uses floor weight), or `GUARANTEED` (for Mini-Boss rooms)

---

### 4.2 Gradual Floor Difficulty Tiers (Arcuz 2–Style Pacing)

| Floor Tier | Pacing & Spawn Rules | Variant / Elite / Mini-Boss Weights | Synergistic Group Combinations |
| :--- | :--- | :--- | :--- |
| **Tier 1: Entry Halls** *(Floors 1–2)* | **3–4 enemies/room.** Introduces basic physical melee, light Poison, and single ranged archers. No random Mini-Bosses in standard rooms. | Normal `95%` / Variant `5%` / Elite `0%` / Mini-Boss `0%` | - **Cave Swarm:** `2x Cave Bat` (`SWARMER`) + `2x Honey Slime` (`SWARMER`)<br>- **Fungal Outpost:** `1x Chanterelle Mushroom` (`FRONTLINE`) + `2x Spider` (`SWARMER`, `POISON`)<br>- **Goblin Watch:** `1x Chanterelle Mushroom` (`FRONTLINE`) + `1–2x Desert Goblin Archer` (`RANGED`, `PHYSICAL`) |
| **Tier 2: Elemental Wings** *(Floors 3–5)* | **4–6 enemies/room.** Pairs sturdy frontlines with elemental status applicators and ranged pressure. Mini-Bosses appear in dedicated rooms or rare `2%` rolls. | Normal `80%` / Variant `12%` / Elite `6%` / Mini-Boss `2%` | - **Venom Thicket:** `1x Moss Mushroom` (`FRONTLINE`) + `2x Acid Slime` (`ELEMENTAL_THREAT`, `POISON`) + `1x Forest Goblin Archer` (`RANGED`, `POISON`)<br>- **Cinder Pack:** `2x Ember Slime` (`SWARMER`, `FIRE`) + `1x Ruby Ladybird` (`SWARMER`, `FIRE`) + `1x Ember Ghost` (`RANGED`, `FIRE`)<br>- **Frost & Shell:** `1x Verdigris Stag Beetle` (`FRONTLINE`, `ICE`) + `1–2x Shade Ghost` (`HYBRID`, `ICE` Chill control) |
| **Tier 3: High Sanctums** *(Floors 6–8)* | **5–7 enemies/room.** Armored beetles/orcs shield high-threat mages and dual-element archers; Elites lead packs regularly. | Normal `64%` / Variant `20%` / Elite `12%` / Mini-Boss `4%` | - **Arcane Firing Squad:** `1x Amethyst Stag Beetle` (`FRONTLINE`, `ARCANE`) + `1x Mage` (`RANGED`, `ARCANE`) + `2x Dusk Goblin Archer` (`RANGED`, `ARCANE`)<br>- **Storm Carapace:** `1x Scarab Rhino Beetle` (`FRONTLINE`, `LIGHTNING`) + `2x Sun Ladybird` (`SWARMER`, `LIGHTNING`) + `1x Goblin Archer` *(Storm Variant)*<br>- **Orc Warband:** `1x Orc` *(Elite/Elemental)* + `2x Goblin Archer` + `1x Jade Bat` |
| **Tier 4: Abyssal Depths** *(Floors 9+)* | **6–8 enemies/room.** Multi-element chaos, frequent Hybrid Elites, and Mini-Bosses with dedicated escorts. Floor climax features `DragonBoss`. | Normal `45%` / Variant `27%` / Elite `20%` / Mini-Boss `8%` | - **Mini-Boss Escort Pack:** `1x Elemental Mini-Boss` (`Orc`, `Stag Beetle`, or `Rhino Beetle`) + `2x Ranged/Elemental Threats` (`Mage`, `Ember Ghost`, or `Goblin Archer`)<br>- **Blight & Flame:** `1x Rose Rhino Beetle` (`FIRE`) + `1x Bog Ghost` (`POISON`) + `2x Night Bat` (`ARCANE`) + `1x Ember Ghost` (`FIRE`) |

---

### 4.3 Group Composition & Mini-Boss Guardrails
1. **Frontline + Ranged Synergy:** Never spawn pure `RANGED` packs without at least 1 `FRONTLINE` or `SWARMER` bodyguard (prevents trivializing rooms by rushing), and avoid 4+ `FRONTLINE` tanks together (keeps fights dynamic).
2. **Mini-Boss Cap:** At most **1 `MINI_BOSS`** per standard combat room. When a Mini-Boss spawns, reduce the remaining room slot budget by `2–3` normal enemies so the encounter stays fair.
3. **Elemental Contrast:** In Tier 2+, mix 1 primary element with at most 1 complementary element per group (e.g., `ICE` Chill to hold the player in `FIRE` or `POISON` zones) so the player can read threats clearly.
