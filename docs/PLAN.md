# Gloamgarden — Game Plan

> **Working title:** Gloamgarden — *"Where the light takes root."*
> **Version:** 0.1 (initial plan) · **Date:** 2026-12-18
> **Status:** M2 "Vertical slice" implemented on 2026-12-18 (public build **v0.3.1-m2**, Windows x64 + Linux x64, including the round-4 and round-5 slice passes) — rules spec v3 (`SIM_VERSION = 3`): 8 flora, 9 Gloam creatures (including the Rootbound Stag mini-boss, the Fortified Cairnback and the Spitter Sporecap), terrain effects, the Dusk cycle, chill, Heartwood abilities (Dawnlance, Raincall), six Hearthgarden gardens ordered on the day → night ladder, the **pre-battle briefing** (6 empty loadout slots filled from the garden's selection + enemy preview generated from wave data), hand-authored SVG character sprites, a procedural audio director, a responsive HUD/level select/progress store; 176 tests green, all six slice levels won by the deterministic SliceBot with their 6-card loadouts. **The M2 gate (§6.1) is not yet passed:** it needs human playtests, a real-hardware fps measurement of the battle scene, settings/rebind/gamepad, a clean-machine run of the exported build, and — for the visual promise — a decision on commissioning final art/audio (§9 item 1).
> **Working title check:** No "Gloamgarden" found on the Steam store on 2026-12-18. This is not a trademark clearance — do a proper search before the store page goes live.

---

## 1. Vision

**One-liner:** A hand-painted, living storybook garden at dusk, where you cultivate luminous flora to hold back the Gloam — a tide of root-bound creatures trying to snuff out the last light.

**Genre:** Lane-based tactical tower defense (the *Plants vs. Zombies*–style "lane defense" grammar: grid lawn, collectible resource, defender cards, escalating waves).

**What it is not:** It is not a *Plants vs. Zombies* clone. We keep the proven genre grammar — grid, lanes, resource, cards, waves — and build an original world, cast, mechanics, art style, and soundtrack. No zombies, no peashooters, no sunflowers, no borrowed names or silhouettes. Zombies as folklore are public domain; the specific *PvZ* expression is not. Distinct theme is both legally safer and a better differentiator on Steam.

### 1.1 Design pillars

1. **Irresistible to watch.** Every frame should look like a painted diorama in motion: layered depth, dynamic light, glow, weather, wind, and expressive animation. This is the main promise: *looks better than the original*.
2. **Familiar rhythm, fresh decisions.** The player understands it in 30 seconds, then keeps discovering interactions: terrain, dusk, Heartwood abilities, relics, loadouts.
3. **Juice in every action.** Planting, hits, kills, wave clears, and boss moments all get anticipation, impact, sound, and release.
4. **Respect the player's time.** Levels last 4–8 minutes. Instant restart, generous pause, speed toggle (1×/1.5×/2×), no filler grind walls.
5. **Ship-ready from day one.** Gamepad, rebinding, accessibility, localization plumbing, saves, achievements, cloud saves, and performance budgets are designed in — not bolted on.

### 1.2 Our twist on the formula

| Area | The familiar beat | Our take |
|---|---|---|
| World | Suburban lawn vs. zombies | A walled garden at the edge of an endless forest, besieged by the Gloam |
| Resource | Sun falling from the sky | **Lumen**: drifting motes of light collected by hand or by flora |
| Economy | Seed packets with recharge | Flora cards: Lumen cost + recharge, with loadout trade-offs |
| Battlefield | Static lawn | A **5 × 9 grid with terrain** (loam, stone, pond, shade, high ground) and a **Golden Hour → Dusk → Deep Night** cycle each level |
| Emergencies | Lawnmowers | **Wardstones** — one per lane, single-use, dramatic sweep |
| Player agency | Shovel only | **Heartwood abilities** (3 active cooldowns) + shovel + speed toggle |
| Replay | Survival modes | **Nightfall** endless, **Daily Bloom** seeded challenge, relics/modifiers |
| Presentation | Clean 2D cartoon | HD normal-mapped 2D, dynamic 2D lighting, bloom, particles, weather, adaptive layered music |

### 1.3 Audience, rating, tone

- **Audience:** PC players who grew up with lane-defense classics and want a premium, cozy-but-tense, "one more level" experience. Broad age appeal.
- **Tone:** Family-friendly spooky storybook — Halloween-at-dusk, not horror. No gore. Target **PEGI 7 / ESRB E10+**.
- **Session:** 4–8 minute campaign levels; 15–30 minute endless/daily runs.
- **Price model:** Premium, one-off purchase. No microtransactions, no ads, no battle pass.

---

## 2. Core Gameplay

### 2.1 The board

- **5 lanes × 9 columns** of playable tiles, plus the **threshold** on the left (greenhouse steps + Wardstones) and the **mist road** on the right where enemies enter.
- 16:9 framing: greenhouse and hero planter on the left, the Gloam-touched forest receding into the distance on the right.
- Each lane has one **Wardstone**. When an enemy reaches the threshold, the Wardstone triggers once: a sweeping shockwave clears the lane. If a second enemy breaches that lane, the level is lost. On harder levels, some Wardstones are dormant and require Lumen to charge.

### 2.2 Resources

- **Lumen (in-battle):** drops from the sky on an interval, with a visible arc and a soft chime so the player never misses it. Spent to plant flora. Click to collect manually; a slice upgrade (or accessibility option) lets nearby Lumen drift to the cursor. Night reduces sky Lumen — producers matter.
- **Sap (meta):** earned from level completions and challenges. Spent in the Greenhouse hub on sidegrades, relics, and cosmetic garden growth. No raw power creep that trivializes the campaign.

### 2.3 The minute-to-minute loop

1. **Brief** on the pre-battle screen: fill the 6 loadout slots from the roster and read the possible enemies for this garden (§2.10), then study the terrain.
2. **Collect** Lumen and **plant** flora to shape each lane.
3. **Adapt** when the wave twist arrives (flyers, burrowers, armored Barkbacks, a boss).
4. **Trigger** Heartwood abilities and the shovel at the decisive moment.
5. **Survive** the wave, watch dusk fall, read the next preview.
6. **Win** → summary, Sap, unlock → back to the Greenhouse hub or next level.

### 2.4 Flora (launch target: 20 · vertical slice: 8)

All names and numbers are provisional and live in data files, not code. The player takes **6 of
them into each battle** — chosen before the fight from the unlocked roster (§2.10). Every flora has
a damage band and a delivery type from the taxonomy in §2.6.

| Flora (slice) | Cost | Role |
|---|---|---|
| **Lanternbud** | 50 | Lumen producer; fragile, glows brighter at Dusk |
| **Thistle Slinger** | 100 | Cheap single-target lane shooter |
| **Bramble Bulwark** | 50 | High-health blocker; roots the first enemy that hits it |
| **Cinderbloom** | 175 | Lobbed AoE ember pods; slow rate, hits flyers indirectly? (No — ground only, ignores shields) |
| **Frostfern** | 125 | Periodic chill pulse that slows enemies in a 3 × 3 area |
| **Twinbell** | 150 | Alternates shots between its own lane and one adjacent lane |
| **Caltrop Creeper** | 75 | Ground hazard; damages and slows walkers, does not block |
| **Heartroot** | 300 | Slice hero. Charges a piercing beam; awakens at Dusk |

Full roster adds: multi-lane artillery, air-only defense, a Lumen-based shield, a berserker that grows when allies fall, a dusk-blooming sniper, and terrain specialists for pond/shade/high ground. Each biome introduces 2–3 new flora and 1–2 enemies, then remixes them.

### 2.5 The Gloam (launch target: 15 enemies + 5 bosses · vertical slice: 8 + 1 mini-boss)

| Enemy (slice) | Threat / answer |
|---|---|
| **Gloamling** | Basic walker; teaches the core rhythm |
| **Skitter** | Fast, fragile; punishes thin lanes |
| **Barkback** | Root-shielded front; reduced frontal damage — answer with lobbed Cinderbloom or Frostfern + burst |
| **Gloam Moth** | Flying; ignores blockers and ground hazards; only air-capable flora hit it |
| **Burrower** | Tunnels under the first blocker; punishes over-reliance on walls |
| **Bloater** | Splits into two Gloamlings shortly after death unless chilled or finished quickly |
| **Cairnback** (Fortified, added in the round-4 slice pass) | Slow stone-cairn walker, 360 HP and **armor 7**: thistles and Twinbell petals barely scratch it — answer with armor-ignoring Cinderbloom, Heartroot or Dawnlance. Appears in 1-5 and 1-6 |
| **Sporecap** (Spitter, added in the round-5 slice pass) | Slow, rubbery-capped mushroom (Tough: 200 HP, unarmored) that stops **2200 units (2.2 plots) out of melee reach** and lobs 16-damage spore globs every second at the rightmost non-hazard flora in its lane — it never bites and won't waste globs on a Caltrop Creeper. Answer: wall with Bramble Bulwark so it soaks the globs, out-range it with Thistle/Twinbell/Cinderbloom/Heartroot, or let a Caltrop Creeper under its feet cut it down. Appears in 1-4, 1-5 and 1-6 |
| **The Rootbound Stag** (mini-boss) | Lane-charging boss with two phases; telegraphed charge, summons Skitters, weak point exposed after impact |

Full roster adds: shield-bearers, healers, enemies that extinguish Lumen, terrain corruptors, and one multi-phase boss per biome. Every Gloam is built from a **toughness class × damage class × movement type** (§2.6) — the slice already spans Light to Boss and Bite to Siege and Spit.

### 2.6 Toughness and damage variety (flora and Gloam)

A lane defense lives on matchups the player can read at a glance. Every Gloam gets a **toughness
class** (how hard it is to remove), a **damage class** (how hard it hits walls and flora) and a
**movement type** (ground / air / burrow). Every flora gets a **damage band** and a **delivery
type**. The roster is planned so each biome introduces new combinations of these, and every Gloam
archetype has at least two answers in the full roster (one cheap common answer, one power answer).

**Gloam toughness classes (target roster: 15 enemies + 5 bosses):**

| Toughness class | HP band | Armor | Slice examples |
|---|---|---|---|
| **Light (swarm)** | 40–80 | 0 | Gloam Moth (50 HP, air), Skitter (60 HP, fast) |
| **Standard** | 100–160 | 0–2 | Gloamling (100), Bloater (130), Burrower (140) |
| **Tough** | 180–300 | 3–5 | Barkback (220 HP, armor 5), **Sporecap** (200 HP, armor 0, Spitter — in 1-4, 1-5 and 1-6) |
| **Fortified** | 320–450 | 6–9, or damage caps / shields | **Cairnback** (360 HP, armor 7, 12 bite, slow ground walker — in 1-5 and 1-6); planned shield-bearers and spore-armoured packs (biomes 2–4) |
| **Boss** | 800+ | armor + weak points + phases | Rootbound Stag (900 HP, armor 8, ×1.5 stagger weak point) |

**Gloam damage classes (how a Gloam threatens your defence):** **Bite** — steady low melee damage
(slice: 6–14 per hit); **Rending** — bonus damage to flora, destroys walls quickly; **Siege** —
huge burst against one blocker (slice: the Stag's 500-damage charge); **Spitter** — ranged, attacks
flora from a distance (slice: **Sporecap**, 16 damage every 60 ticks from 2200 units — hits the
front non-hazard flora in its lane, never bites); **Disruptor** — extinguishes Lumen, corrupts
terrain or buffs allies (full game); **Tunneller** — bypasses the first blocker (Burrower). A Gloam
is described by all three axes, e.g. "Tough Rending ground" (Barkback), "Tough Spit ground"
(Sporecap) or "Light Bite air" (Gloam Moth).

**Flora damage bands and delivery (target roster: 20 flora):**

| Damage band | Per hit | Slice examples | Delivery types |
|---|---|---|---|
| **Chip** | 8–25, fast | Thistle Slinger (20), Twinbell (18), Caltrop Creeper (8 per 0.5 s + chill) | lane shot, alternating shot, ground hazard |
| **Standard** | 30–60 | Cinderbloom (45 splash, ignores armor) | lobbed splash; control pulses (Frostfern) |
| **Heavy** | 100–160 | Heartroot (120 beam), Dawnlance (150) | charging piercing beam, lane strike |
| **Siege** (full game) | 300+ or %-based | — | slow artillery, anti-boss specialist |

**Delivery tags** carry the intuition cues: ground-only vs **anti-air** (golden wing mark),
single-target vs multi-lane / splash, direct vs armor-ignoring, damage vs control (chill, slow).
Launch target: every toughness class has a Chip answer, a Standard/Heavy answer and an
armor-ignoring answer; each biome adds 2–3 flora and 1–2 Gloam with a class combination not seen
before, then remixes the earlier ones with fresh terrain and time of day.

**Slice status (round-5 slice pass, 2026-12-18):** the taxonomy is live in code — `EnemyDef` exposes
`toughness_class()`, `damage_class()`, `movement_type()`, `threat_badges()` and
`default_answer_cue()`, and the briefing's enemy preview is generated from the wave data. The
**Fortified** class entered the slice with the **Cairnback** (1-5, 1-6, round-4 pass). The
**Spitter** damage class entered with the **Sporecap** (Tough × Spit × Ground, 1-4, 1-5 and 1-6,
round-5 pass) — the first Gloam that attacks flora at range instead of walking into them. Still to
come from this section: a **Disruptor** Gloam and additional flora across the delivery types; the
rest of the 20 flora / 15 enemies + 5 bosses roster is M3 work.

### 2.7 Heartwood abilities (launch 3 · slice 2)

Long-cooldown, high-impact buttons next to the card bar.

- **Dawnlance** — a piercing beam down a chosen lane; clears chaff and chips bosses.
- **Raincall** — heals flora and chills all enemies for a few seconds.
- **Rootbind** (full game) — snares every enemy in three lanes and pulls flyers to the ground.

### 2.8 Terrain and the Dusk cycle

- **Terrain:** **Loam** (default), **Stone** (cannot plant; projectiles ricochet? keep simple: no planting, blocks burrowers), **Pond** (aquatic flora only; ground enemies slowed, flyers unaffected), **Shade** (Lumen production halved; Gloam enemies regenerate), **High Ground** (+1 range and +15% projectile speed for ranged flora).
- **Dusk cycle:** Every level moves through **Golden Hour → Dusk → Deep Night**.
  - Sky Lumen slows at night; Lanternbuds and night-blooming flora become more important.
  - Frostfern and Heartroot get a "moonlit" bonus after Dusk.
  - Gloam enemies gain a modest speed boost at Deep Night — the final wave is always at night.
  - Visually: the sky grades from amber to violet, fireflies wake, greenhouse lamps flicker on, and bloom intensity rises. Mechanics and mood move together.

### 2.9 Level structure and modes

- **Campaign — 5 biomes × 8 levels = 40 levels.** Each biome has a visual identity, 2–3 new flora, 2–3 new enemies, a terrain/weather twist, and a boss finale:

  | # | Biome (provisional) | Time of day (campaign arc) | Look & weather | Twist |
  |---|---|---|---|---|
  | 1 | **Hearthgarden** | Morning → High Noon → Afternoon (daylight) | Warm brick, bright sky, drifting pollen | Teaches core loop, Lumen, terrain basics |
  | 2 | **Glasshouse Terraces** | Afternoon → Golden Hour | Glass roofs, reflections, wind, hanging lanterns | High ground, Twinbell lanes, flyers |
  | 3 | **Tidewater Beds** | Golden Hour → Dusk (long shadows, rain) | Rain, puddles, koi ponds, mist | Ponds, aquatic flora, Burrowers |
  | 4 | **Hollow Orchard** | Evening → Night | Fog, dark canopies, glowing mushrooms | Heavy Shade, spore weather, armored packs |
  | 5 | **Crown of Roots** | Midnight → Deep Night | Aurora, bioluminescent roots | Everything combined; final boss |

- **Logical time-of-day continuation (owner direction, 2026-12-18):** the campaign plays in order —
  **daytime levels first, then dusk, then night, and so on** — never a random mix of light. Each
  biome covers one stretch of the day and its 8 levels step forward through it; the next biome
  picks up where the light left off, so the whole campaign runs Morning → High Noon → Afternoon →
  Golden Hour → Dusk → Evening → Night → Midnight → Deep Night in one direction. A level's place
  on the ladder also sets its starting light and the length of its in-battle Dusk cycle (§2.8):
  a daylight level spends most of its time in bright day (Dusk arrives late), a dusk level starts
  at Golden Hour and reaches Deep Night for the finale, a night level is dark almost from the
  first wave (Lanternbud and night-blooming flora carry it).
  *Slice note (updated in the round-4 slice pass):* the six gardens now step in order along the
  ladder — 1-1 Morning → 1-2 High Noon → 1-3 **Afternoon** → 1-4 **Golden Hour** → 1-5 Evening →
  1-6 Midnight. 1-3 ("The Rootbound Stag") moved onto the bright afternoon grove theme
  (`grove_afternoon`) and 1-4 ("Lilypond Crossing") onto the warm amber theme (`pond_golden`); the
  old reversed pairing is gone. Dusk itself is still the in-battle cycle (§2.8), not a separate
  garden label.

- **Nightfall (endless):** escalating waves; after every third wave pick 1 of 3 relics. Local best + global leaderboard by waves survived.
- **Daily Bloom:** one seeded challenge per day (fixed biome, loadout, modifiers). Global leaderboard. This is our deterministic-sim showcase.
- **Relics (12 at launch):** run modifiers that change decisions, e.g. "First Light" (first flora each lane costs 25 less), "Kindled Dusk" (Dusk arrives later), "Thorn Pact" (flora deal +20% damage, cost +10%).
- **Onboarding:** Levels 1–1 through 1–3 teach by doing with one-line contextual prompts. No modal tutorial wall.
- **Difficulty & assist:** Relaxed / Standard / Thornmode, plus independent assists (slower enemy speed, +20% Lumen, no-fail practice). Only one cosmetic achievement is tied to Thornmode; no content is locked behind difficulty.

### 2.10 Pre-battle briefing: the 6-slot loadout and enemy preview

**Owner direction (2026-12-18):** before a fight the player builds their own deck and sees what
they are about to face. The briefing screen sits between garden select and the battle.

- **6 empty slots, filled from a selection.** The battle bar holds **6 card slots**. On the
  briefing screen the player starts with **6 empty slots** and picks flora from the selection
  below (the unlocked roster, or the garden's allowed pool on teaching levels) to fill them:
  click a flora in the selection to place it in the next empty slot; click a filled slot to
  take it out again. Each slot shows the flora's art, cost and role tag (economy, wall, lane
  shooter, splash, control, anti-air, heavy) and the golden wing mark if it can hit flyers.
  - **Rules (default):** the selection always offers at least 6 flora; the player fills all 6
    slots to start (a "Recommended" auto-fill button helps first-timers). On 1-1 the selection
    is exactly 6 so the first loadout is a simple confirm; from the moment the pool exceeds 6
    (8 in the slice, 20 at launch) the player has to choose what to leave at home — bring
    anti-air, or more walls? A garden's pool can hold back flora not yet unlocked and can
    pre-highlight a teaching pick (e.g. Lanternbud on 1-1).
  - **In battle** the card bar shows the 6 chosen cards on hotkeys `1`–`6` (instead of the
    fixed 5/7/8-card bars of the current slice). Relics (later) may grant a 7th slot as a rare
    reward; the base size stays 6.
- **Enemy preview — which Gloam can appear in this particular garden.** The briefing lists
  every Gloam kind that can appear in this level, built from the level's wave data (not a
  hand-maintained list): portrait, name, and threat badges — Ground / Air (with the golden wing
  mark) / Armored / Fortified / Burrower / Splitter / Spitter / Boss — plus a one-line answer cue ("Armored — lobbed
  or armor-ignoring flora"; "Air — wing-marked flora"). This is the information the 6-slot
  loadout is built against: if a Gloam Moth is listed, Twinbell or Heartroot earn a slot; if
  Burrowers are listed, Stone or a second wall line matters.
- **Deterministic and testable:** the chosen 6-card loadout becomes part of the battle's start
  command / level setup and is covered by the state hash; `SliceBot` fills its planned 6 cards on
  the briefing step, so every level baseline stays reproducible.
- **Slice status (round-4 slice pass, 2026-12-18): built.** `src/ui/briefing.tscn/.gd` sits
  between garden select and the battle: six empty `SlotCard`s, a `RosterCard` grid of the garden's
  `card_pool` (1-1: 6, 1-2: 7, 1-3…1-6: 8), a "Recommended" auto-fill (also `R`), and "Start
  Battle" enabled only when `M2Catalog.loadout_rejection(level_id, chosen)` is `&""` (six distinct
  pool flora). The right panel lists `M2Catalog.enemy_preview(level_id)` — every Gloam kind present
  in the level's waves, in roster order, with portrait, threat badges (Ground / Air / Armored /
  Fortified / Burrower / Splitter / Spitter / Boss) and a one-line answer cue from `EnemyDef.answer_cue`.
  The chosen six travel through `BattleLaunch.launch(id, chosen)` into the level config and the
  sim (`sim.loadout`, hashed by the state hash), and the battle's card bar is those six on `1`–`6`.
  Each garden carries `default_loadout()` (recommended six) and `card_pool`: 1-1 daylight six
  (Lanternbud, Thistle Slinger, Bramble Bulwark, Cinderbloom, Frostfern, Twinbell), 1-3…1-6
  recommended core six (…, Twinbell, Heartroot; Frostfern and Caltrop left at home), and the
  SliceBot still wins every garden with the recommended six. Next Garden always returns to the
  briefing; Retry keeps the chosen six.

### 2.11 Win, lose, retry

- **Win:** survive the final wave.
- **Lose:** a lane is breached after its Wardstone is spent.
- **Retry:** instant (no reload), with the enemy preview and loadout editable before restarting. Loss screen shows the exact wave and what breached, so failure teaches.

---

## 3. Art & Audio Direction — how it looks better than the original

The original won on charm and readability, not on rendering technology. We beat it on **light, depth, motion, cohesion, and sound** — not on having "more stuff on screen."

### 3.1 Art direction

**"Luminous storybook diorama."** Painterly, illustrative shapes with strong value structure; warm lantern light against cool teal-and-violet shadow; bioluminescent accents that carry gameplay information; crisp silhouettes readable at 1080p and on a 7-inch Steam Deck screen; exaggerated, squash-and-stretch character animation.

- **Style bible first.** One key art piece + one in-engine style frame (a single finished lane with 3 flora, 2 enemies, VFX, lighting, and UI) must be approved before mass production. Everything else matches that frame.
- **Readability rules:** gameplay plane always highest contrast; background layers softer and cooler; enemies darker with glowing Gloam eyes; flora lighter with warm/emissive accents; never rely on color alone to communicate (shape + motion language too).
- **Depth stack:** far sky/forest → mid forest card → background greenhouse → gameplay plane → foreground foliage & bokeh → UI. Each layer moves at a different parallax rate, with a subtle camera drift/tilt toward the cursor and small pushes on bosses.
- **Avatar & world:** the player is the unseen Lamplighter; the garden itself is the character and visibly grows across the campaign.

### 3.2 Rendering feature list (Godot 4.8, 2D HDR)

- **Lighting:** `CanvasModulate` for time-of-day; `DirectionalLight2D` + `PointLight2D` with normal-mapped sprites; `LightOccluder2D` soft shadows; additive "glow sprites" for lanterns, eyes, motes, and beams.
- **Glow & post:** `WorldEnvironment` with HDR glow/bloom; light color grading (warm highlights, cool shadows), soft vignette, subtle film grain; optional chromatic aberration and screen-space heat haze. Every post effect is capped by a quality preset.
- **Custom shaders:** global wind sway (sampled from a wind texture so waves roll across the whole garden), hit-flash, dissolve-to-motes death, water shimmer and reflections, mist/fog cards, foliage translucency, card foil/hover effects, biome transitions.
- **Particles (GPU):** pollen, fireflies, embers, spores, rain splashes, falling leaves, Lumen motes, impact sparks, boss debris. Hard particle caps per quality tier.
- **Animation:** cutout skeletal animation (deformed meshes, swappable parts) for flora and enemies, with frame-by-frame-feel hero poses for planting, attacks, and deaths. Animate on 2s/3s with smooth overlays: anticipation → action → overshoot → settle. **Everything idles** — leaves breathe, lanterns flicker, roots twitch.
- **Resolution & scaling:** author at 1080p, scale cleanly to 1440p/4K and 1280×800 (Steam Deck). UI anchored and tested at 16:9, 16:10, 21:9.

### 3.3 Juice checklist (definition of "feels good")

| Moment | Required feedback |
|---|---|
| Lumen collected | Arc to counter, rising chime pitch ladder, tiny sparkle trail |
| Card selected | Card lifts, glow rim, ghost preview on hovered tile, invalid tiles dim |
| Flora planted | Squash → overshoot, soil dust ring, Lumen puff, soft low "thunk" with pitch variation |
| Projectile hit | Impact flash, 2–4 particles, tiny hit-stop on heavy shots, target recoil |
| Enemy hurt | White flash, small knockback, debris; audio variation (3+ round-robin samples, ±5% pitch) |
| Enemy dies | 120 ms slow-mo on big kills, dissolve into Gloam motes, signature sound |
| Wave cleared | Music lifts a layer, banner sweeps, brief Lumen shower |
| Wardstone triggers | Camera punch, lane-wide light sweep, bass drop, slow-mo, debris |
| Boss arrives | Music layer swap, camera push, letterbox health bar, roar with sub-bass shake |
| Win / lose | Illustrated results card, counting numbers, one-tap retry |

- **Settings for comfort:** screen-shake 0–100%, flash intensity reduction, motion reduction, damage numbers toggle, hold-to-plant vs. click-to-plant, speed toggle.

### 3.4 Audio direction

- **Music:** layered, adaptive score. Two to three synchronized stems per biome (day / night / boss) cross-faded by game state; motif-first writing (a memorable 4-bar "garden theme" that returns in every biome's arrangement). Reference mood: cozy orchestral-folk with music-box, strings, low woodwinds, soft percussion.
- **Ambience:** biome beds (crickets → rain → fog-wind → aurora hum) that shift with the Dusk cycle.
- **SFX:** rich, tactile, slightly organic; plants sound green and woody, Gloam sounds hollow and damp. Round-robin variants and pitch jitter to avoid repetition fatigue.
- **Mix:** buses `Master → Music / SFX / Ambience / UI / Voice-like stings`; limiter on Master; ducking for big stings; loudness normalized around −14 LUFS integrated; every level checked on headphones and laptop speakers.

### 3.5 Production reality check (the honest part)

Code and systems are the part we can produce quickly and to a high standard in-house. **The art and audio are the real cost and the real risk** to "looks better than the original." Realistic sourcing options:

| Option | Cash cost (rough) | Time impact | Notes |
|---|---|---|---|
| **A. Commission bespoke art + audio** (lead artist for style bible/key art/animation + composer/sound designer) | ~$10k–$35k+ depending on scope and region | Fastest path to the target look | Recommended for the Steam ambition; contracts must grant commercial rights |
| **B. Premium asset packs + editing + commissioned key art/music** | ~$1k–$6k | Medium; hard to get full cohesion | Acceptable for prototype/M1; licensing log is mandatory |
| **C. In-house (me + you) with procedural/SVG/shaders, then upgrade** | $0 cash | Adds several months; risk of "programmer art" | Fine for greybox and UI; not enough alone for the visual promise |

- For M0–M1 we use fast, clean **placeholder art** (generated vector/SVG shapes, color-coded silhouettes). The vertical slice (M2) must use **target-quality assets** for its one biome, or the visual promise is untested.
- **AI-generated assets:** Steam requires disclosure of pre-generated and live-generated AI content, and style consistency across 35+ characters and 5 biomes is hard to hold. Default position: AI may help with throwaway placeholders and moodboards only; final shipped art/audio should be human-made and licensed. Revisit only with explicit approval.
- Every third-party asset goes into `docs/CREDITS.md` with source, license, and proof of commercial-use rights. Fonts must be SIL OFL or otherwise commercially redistributable.

---

## 4. Technology & Architecture

### 4.1 Engine decision

**Chosen: Godot 4.8 stable** (released 2026-12-10), **Forward+ renderer**, **typed GDScript**, targeting Windows first, then Steam Deck/Linux; macOS optional.

> **Installed on this machine (2026-12-18):** Godot 4.8 via WinGet — verified `4.8.stable.official.6b1d9928d`. The `godot` command alias becomes available in new terminals; the executable lives under `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\`.

| Candidate | Verdict | Why |
|---|---|---|
| **Godot 4.8** | **Chosen** | MIT license, zero royalties, no revenue caps; best-in-class 2D pipeline with HDR, 2D lights, normal maps, glow, GPU particles and a friendly shader language; tiny editor and fast iteration; typed GDScript needs no extra SDK; exports to Windows/Linux/macOS/Steam Deck; headless mode makes CI and balance simulations easy; Steamworks via GDExtension (GodotSteam — verify the 4.8-compatible build at integration time, or write a thin wrapper around the Steamworks SDK) |
| Unity | Rejected | Licensing/business risk and trust concerns; heavier 2D setup for no visual gain at our scale |
| Unreal Engine | Rejected | Built for 3D; large builds and overhead; 2D workflow is awkward for this game |
| GameMaker | Rejected | Fine for 2D, but weaker lighting/post-processing pipeline and a proprietary license |
| Web/Electron/HTML5 | Rejected | Performance ceiling, build size, weaker Steam/Steam Deck fit |

- **Language:** typed GDScript 2.0 for gameplay and tooling. No C# needed; the machine has no .NET SDK and adding it buys nothing for a game of this size. If a hot loop ever needs it, C#/C++ via GDExtension is a measured optimization, not a default.
- **Renderer:** Forward+ (Vulkan) for 2D HDR glow and lighting. Target hardware includes this machine's Intel UHD 770 iGPU; a "Compatibility" fallback tier and quality presets cover older GPUs. Vulkan also serves Steam Deck well.
- **Version pinning:** Stay on 4.8.x. Upgrade only between milestones, with the test suite and benchmark scene green before and after.

### 4.2 Architecture principles

1. **Deterministic simulation, separate presentation.** The battle rules run as a pure, headless-friendly simulation at a fixed **60 Hz tick**, using its own seeded RNG. Godot nodes are a *view* that interpolates between ticks and plays events. This one decision unlocks replays, Daily Bloom seeds, leaderboard verification, automated balance runs, and unit tests — and keeps gameplay bug-free as rendering gets fancier.
2. **Data-driven content.** Flora, enemies, waves, levels, biomes, and relics are custom `Resource` files (`FloraDef`, `EnemyDef`, `LevelDef`, `WaveDef`, `BiomeDef`, `RelicDef`) validated by `@tool` inspectors and a CI content validator. Adding a plant is editing data + hooking a behavior script, not surgery on core code.
3. **Systems over hierarchy.** Small systems (Grid, Economy, WaveDirector, CombatResolver, AbilitySystem, WardstoneSystem) own plain data. Composition beats deep inheritance.
4. **Events, not spaghetti.** The sim emits typed events (e.g. `FloraPlanted`, `ProjectileHit`, `EnemyDied`, `WaveCleared`) that a Battle Presenter routes to VFX, audio, camera, and HUD. No global signal soup.
5. **Pool everything that spawns often:** projectiles, enemies, VFX, damage numbers, SFX players. No per-frame allocations in the sim or hot view paths.
6. **Thin autoloads only:** `Boot`, `Settings`, `SaveService`, `AudioDirector`, `SceneRouter`, `SteamService`, `Localization`. `SteamService` is an interface with a local stub from day one so the game runs and tests without Steam.
7. **Save data:** versioned JSON in `user://`, atomic write (temp file + rename), rolling backup, explicit migration functions. Cloud-sync friendly (Steam Auto-Cloud). Never store secrets.
8. **Input:** InputMap actions only; mouse + keyboard and gamepad from the slice onward; remapping UI; automatic glyph switching between Xbox/PlayStation/Steam Deck layouts.

### 4.3 Proposed repository layout

```text
gloamgarden/
├─ project.godot
├─ README.md
├─ CHANGELOG.md
├─ docs/
│  ├─ PLAN.md            ← this document
│  ├─ ART_BIBLE.md       ← style frame, palette, silhouette rules (M0)
│  ├─ CREDITS.md         ← every third-party asset + license
│  └─ DECISIONS.md       ← lightweight ADR log
├─ src/
│  ├─ core/              ← sim tick, RNG, grid, events, save, settings
│  ├─ content/           ← Resource definitions + data files
│  ├─ battle/            ← battle scene, systems, presenters, entity views
│  ├─ ui/                ← menus, HUD, card bar, settings, focus handling
│  ├─ audio/             ← director, adaptive music, SFX pool
│  ├─ vfx/               ← shaders, particle scenes, post-process
│  ├─ meta/              ← Greenhouse hub, progression, relics
│  └─ platform/          ← steam_service + local stub
├─ assets/               ← art, audio, fonts (large binaries via Git LFS)
├─ tests/                ← unit, replay, content validation, smoke tests
├─ tools/                ← validators, balance sim runner, import helpers
└─ build/                ← local exports (git-ignored)
```

### 4.4 Performance budgets

| Metric | Target |
|---|---|
| Frame rate | 60 fps minimum on Intel UHD 770 @ 1080p; 120+ fps on discrete GPUs; quality presets |
| Frame time | Render ≤ 8 ms at 1080p on iGPU; 1% lows ≥ 50 fps |
| Sim tick | ≤ 1 ms at p99 with a full late-game board (hundreds of entities/projectiles) |
| Cold boot to main menu | < 2 s on SSD |
| Battle load | < 1.5 s on SSD |
| Memory | < 1.5 GB RAM / VRAM on High at 1080p |
| Install size | < 500 MB at launch (audio is the main driver) |

Enforcement: in-game perf overlay (F3 in dev builds), a scripted benchmark battle in CI, automated frame-time capture on every milestone build, and texture/particle budgets reviewed whenever new content lands.

### 4.5 Testing, CI, and tooling

- **Unit + integration tests:** a lightweight, zero-dependency headless harness (`tests/run_tests.gd`, 57 tests at M0) covers the sim: RNG, grid, movement, Wardstones, Lumen, replay determinism, settings, project config. gdUnit4 (GUT fallback) is re-evaluated when scene-level integration tests are needed in M1/M2 (see ADR-0003).
- **Deterministic replay tests:** fixed seed + recorded input → expected end-state hash. Any mismatch fails CI.
- **Content validator:** loads every Resource; fails on missing references, invalid icons, unreachable waves, or unbalanced costs outside allowed ranges.
- **Bot simulations:** headless bot plays thousands of battles per balance pass to find dominant/losing strategies before human playtests.
- **Smoke tests:** headless boot of main menu + battle scene on every push; export builds for Windows/Linux on version tags.
- **Version control:** Git + GitHub (private until announcement), Conventional Commits, SemVer tags, `CHANGELOG.md`. Git LFS for `.png/.psd/.kra/.wav/.ogg/.ttf` source assets. Never commit `.godot/` or `build/`.

---

## 5. Scope

### 5.1 In scope for 1.0

- 40 campaign levels across 5 biomes, 5 bosses, 3 difficulties + assists, ordered along a logical
  **day → golden hour → dusk → night** time-of-day ladder (§2.9)
- **Pre-battle briefing** before every fight: a **6-slot loadout** chosen from the unlocked roster
  and an **enemy preview** of the Gloam kinds that can appear in that level (§2.10)
- 20 flora, 15 enemies, 3 Heartwood abilities, 12 relics — spread across toughness and damage
  classes so every biome adds new hardness/damage combinations (§2.6)
- Nightfall endless + Daily Bloom with leaderboards
- Greenhouse hub with sap progression and visible garden growth
- Full game feel pass: lighting, weather, particles, adaptive music, bespoke UI
- Mouse/keyboard + gamepad + rebinding, localization-ready text (English at launch)
- Settings, versioned saves, cloud saves, ~25–30 achievements, Steam Deck Verified target
- Store page, demo, trailer, press kit

### 5.2 Explicitly out of scope for 1.0 (parking lot)

Multiplayer/co-op/PvP · mobile · console ports · mod SDK · 3D · voice acting · procedural campaign · microtransactions/live-service seasons · macOS notarization · trading cards (optional, post-eligibility).

### 5.3 Scope guardrails

- If the schedule slips, **cut content count first, never the polish layer** — the visual/audio bar is the product's reason to exist.
- No new mechanic enters production after M2 without cutting something else.
- Every feature must make the game *look better, play better, or ship more reliably*. Otherwise it waits.

---

## 6. Roadmap

**Assumptions:** one developer (you + me as AI pair) at roughly 25–30 focused hours/week; art/audio commissioned or bought in parallel and available at the start of each phase; Godot 4.8 on this machine. Estimates are planning targets, not guarantees — recalibrate at each gate.

| Milestone | Weeks | Main deliverables | Exit gate |
|---|---|---|---|
| **M0 — Pre-production** | 1–2 | Godot project + repo hygiene + CI; rules spec; deterministic sim skeleton; input map; settings skeleton; placeholder style frame; ART_BIBLE draft; perf baseline scene; CREDITS log | Project boots with zero errors; greybox benchmark holds 60 fps on UHD 770; rules spec approved |
| **M1 — Core prototype ("First Bloom")** | 3–5 | 5×9 grid, Lumen, 4 flora, 3 enemies, Wardstone, wave runner, win/lose, minimal HUD, instant retry, all placeholder art; unit + replay tests | Greybox is genuinely fun: 5 internal testers finish a 5-minute level unaided and ask for another |
| **M2 — Vertical slice ("Act I")** | 6–11 | **Target-quality** biome 1 + 3 levels; 8 flora, 6 enemies + Rootbound Stag; 2 Heartwood abilities; terrain + Dusk cycle; full VFX/lighting/audio pass; menus, settings, pause, save, rebind, gamepad; Steam stub; ~20 external playtesters. **Round-4 slice pass (built 2026-12-18):** pre-battle briefing with 6 empty loadout slots filled from the garden's selection + enemy preview generated from wave data; the six gardens reordered onto the day → night ladder; first roster variety entry (Fortified Cairnback) on the §2.6 taxonomy — more flora/Gloam combos to follow | See §6.1 gate checklist — this is the go/no-go for the whole project |
| **M3 — Production** | 12–25 | Biomes 2–5 and levels to 40 along the day → dusk → night time-of-day ladder; full roster (20 flora, 15 enemies, 5 bosses, 12 relics) built from the toughness/damage classes; the 6-slot loadout + enemy preview on every level; hub + Sap progression; Nightfall + Daily Bloom; localization plumbing; achievements + Steam integration behind the service; **Steam page live early in this phase** with wishlist campaign; demo build in parallel | Content complete and content-frozen; all levels playable start to finish; Steam page ≥ 8 weeks old |
| **M4 — Beta & polish** | 26–31 | Balance via bots + playtests; bug triage; perf tuning and device testing; Steam Deck verification pass; accessibility audit; soak tests; demo finalized for Next Fest; trailer + screenshots captured | Zero blocker/critical bugs; 60 fps target met on min spec; 3 consecutive clean soak runs; 20+ external testers on the demo |
| **M5 — Launch** | 32–34 | Release candidate, store assets final, price + regional pricing, launch discount, press/creator outreach, day-one hotfix rota | 1.0 live on Steam; store and build checks passed on a clean account |
| **Post-launch** | 35+ | Hotfixes, balance patches, quality-of-life, a free content update (1 biome or new mode + relics), seasonal sales, evaluate console/macOS | Review score and refund rate monitored; community feedback triaged |

**Rough totals:** first playable greybox ≈ 3–5 weeks; vertical slice ≈ 10–11 weeks; Steam 1.0 ≈ 8 months from today under the assumptions above. If art/audio cannot be funded or commissioned in parallel, add 4–8 months to M2–M3.

### 6.0 Progress log

- **2026-12-18 — M0 technical deliverables done.** The Godot 4.8 project boots with zero errors; input map (16 actions) and Settings autoload in place; deterministic integer sim core with PCG32, commands/replay log, event queue and state hash; **57 tests / 11,032 assertions pass**; headless 75 s demo is deterministic (`0fc56509ff97e3f7`); sim tick p99 **26 µs** against a 1,000 µs budget; synthetic render baseline on the Intel UHD 770 at 1920×1080 measures **62.7 fps avg / 59.5 fps 1% low** (PASS, only ~4.5% headroom — overdraw/glow stays on the watchlist). Docs written: `RULES_SPEC.md`, `ART_BIBLE.md` draft + style-frame brief, `DECISIONS.md`, `CREDITS.md`, `CHANGELOG.md`; CI workflow added (not yet run on GitHub).
  **Gate still open:** your sign-off on the rules spec and the style-frame brief; art/audio sourcing decision (§9). M1 "First Bloom" starts once you confirm.
- **2026-12-18 — M1 "First Bloom" greybox done (technical).** `RULES_SPEC.md` v2 written against the implemented rules (tick order, placement/rejections, 4 flora behaviours, armor/splash damage, waves/victory, events, hash coverage). Sim: Lanternbud, Thistle Slinger, Bramble Bulwark, Cinderbloom; Gloamling, Skitter, Barkback; projectiles (direct + lobbed), card recharge, Lumen production, 4-wave greybox level. Battle scene `src/battle/battle.tscn` (code-built view/HUD, placeholder art, ghost preview, Lumen motes, speed/pause, retry, result overlay, F3 perf overlay) launched from the title screen. **108 tests / 12,433 assertions pass**; sim tick p99 **120 µs** (budget 1,000); greybox bot wins at tick 8075 (134.6 s) with 0 Wardstones spent and hash `f1cde90d4a036cc7`; scripted frames rendered and visually checked via Movie Maker (title, battle, pause, victory).
  **Remaining for the M1 fun gate:** 5 internal testers play the greybox level unaided (steps 4–5 below). Art/audio remain placeholder by design.
- **2026-12-18 — M2 "Vertical slice" playable build done (technical).** `RULES_SPEC.md` v3 written against the implemented rules. Sim (`SIM_VERSION = 3`): terrain effects (loam/stone/pond/shade/high ground), Dusk cycle (Golden Hour → Dusk → Deep Night) with moonlit bonuses, chill status, shared base target range, Twinbell/Frostfern/Caltrop Creeper/Heartroot behaviours, Gloam Moth/Burrower/Bloater behaviours, pending children for splits and summons, Rootbound Stag state machine (telegraph → charge → stagger/weak point, phase 2 at half HP with Skitter summons), Dawnlance/Raincall abilities. Content: `M2Catalog` (8 flora, 7 enemies, 2 abilities, 3 Hearthgarden levels with terrain rows, Dusk timings, fixed seeds). Presentation: 15 hand-authored SVG character sprites via `ArtLibrary` (PlaceholderArt fallback), texture-drawn battle view with M2 VFX (pulser rings, hazard thorns, beam charge/fire, burrow/split tells, Stag telegraph band, weak-point glow, Dusk overlays), procedural `Sfx` director + null-safe `Audio` bridge, rewritten responsive HUD (auto-fitting hint, ability buttons with cooldown rings, wave pips, Dusk chip, boss bar, result screen with best time/Next Garden), new level-select scene, main menu cast row, `ProgressStore` (local ConfigFile), `BattleLaunch` hand-off. Fixed the bottom-left card bar overflow the user reported (M1 cards/hint were clipped at 5–8 cards). **162 tests pass** (14,635 assertions). After first-playtest feedback: (a) wave pacing rebalanced in `M2Catalog` — first wave at 40 s with 3–4 ground Gloamlings, 45–55 s gaps through the opening, flyers/burrowers introduced later, Dusk/Deep Night moved accordingly, 65 / 72 / 88 spawns; (b) floating numbers redrawn in a top-most pass on dark ink pills at 1.22× size with stagger, so damage/points stay legible over bright flower sprites and the Dusk tint; (c) `battle_capture.gd` `target` default moved to 1-2. `tools/slice_demo.gd` now wins 1-1 at tick 21128 (`a0e8374de2de67d7`, 5:52), 1-2 at 22335 (`a0fa2ca9ee9f7153`, 6:12), 1-3 at 25647 (`d89314be95bded82`, 7:07). Visual smoke captures inspected for menu, level select, 1-2/1-3 play layouts, pause, ability targeting/firing (including the new `-150` pill), Dusk, Deep Night, `-20` hit pills, boss telegraph/charge, stagger weak point, and the victory result overlay.
  **Remaining for the M2 gate (not yet passed):** human/internal playtests of the six gardens; fps measurement of the real battle scene on the UHD 770 (only the synthetic M0 benchmark exists); settings screen, display settings application and full gamepad mapping/rebinding; an exported "never had Godot installed" build; the style-frame blind comparison; and the art/audio sourcing decision (the slice uses in-house SVG art and procedural audio — see ADR-0014/0015).
- **2026-12-18 — Playtest feedback round 2: intuition, cartoon art, lighter colours, six gardens.** (a) **Flyer clarity:** a golden wing mark now appears on the cards of the only two flora that can hit flying Gloam (Twinbell, Heartroot; `FloraDef.hits_flyers()`), on every Gloam Moth in the battle view, and as a pulsing gold frame on air-capable cards while a flyer is alive; the first time a flyer appears, a one-shot "Winged Gloam!" hint names Twinbell and Heartroot (Dawnlance also hits flyers). New `flyer` capture mode in `tools/battle_capture.gd` verifies the cue. (b) **Cartoon art pass:** all 15 SVGs redrawn (bright storybook characters, thick plum outlines `#2E1A3E`, big glossy eyes, rosy cheeks, saturated gradients); menu cast row and cards reviewed via captures. (c) **Lighter palette + time of day:** `BattleView.THEMES` with six themes — `meadow_morning` (Morning), `terrace_noon` (High Noon), `grove_golden` (Golden Hour), `pond_afternoon` (Afternoon), `orchard_evening` (Evening), `heartwood_night` (Midnight); lightened Dusk/Deep Night overlays (13% / 30%); slate-teal HUD panels and lighter unaffordable-card dim. (d) **Six gardens:** added 1-4 Lilypond Crossing (seed 1404), 1-5 Ember Orchard (1505), 1-6 Heartwood Midnight (1606) to `M2Catalog`, each 8 waves with terrain rows, both abilities, `theme` + `time_label`, an accent colour (`M2Catalog.LEVEL_ACCENTS`) and a terrain-aware bot plan in `slice_bot.gd`. `slice_demo.gd` now wins 1-4 at tick 25020 (`f99cec4e80e39cae`, 6:57), 1-5 at 25101 (`e0492a1620697f5e`, 6:58), 1-6 at 26159 (`b8a1b9befaa48a02`, 7:16); 1-1..1-3 baselines unchanged. Level select is now a 3×2 grid of compact cards with time-of-day chips; main-menu copy updated to six gardens. **162 tests / 15,937 assertions pass** (new: flyer-capability rules, themes/time labels/accents, 1-4..1-6 winnability baselines, next-garden chain).
  **Still open after round 2:** recorded/commissioned character art and adaptive music (the slice remains in-house hand-authored SVG + procedural synthesis), fonts, and the same M2 gate items above.
- **2026-12-18 — Playtest feedback round 3: Lumen stars readable, sky stars fall from the top, Lanternbud stars fade in.** Lumen drops were redrawn as chunky five-point golden stars with thick plum ink outlines, cream faces, white cores, halos and orbiting sparkles (19 px radius, 21.5 px hovered) and moved into a draw pass above every plant, enemy and the Dusk/Deep Night wash. **Sky stars** fall from the top of the playfield (`BattleLayout.DROP_FALL_TICKS` = 32 ticks, ease-in, light trail, growing shadow, landing burst). **Lanternbud stars** fade/pop in beside the plant at their nook (`BattleLayout.DROP_APPEAR_TICKS` = 18 ticks, grow-in + sparkle ring) — they don't fall from the sky (`SimLumenDrop.source` records `"sky"` / `"lanternbud"`, spawn metadata, not hashed). Every star rests in the open ground nook at the lower-right of its plot (`BattleLayout.DROP_REST_OFFSET`) instead of on the cell centre — so a Lanternbud's own star sits beside it on the lawn rather than blending into its golden bulb, and sky stars never rest on top of a plant. Click/hover detection and the `+25 Lumen` float follow the star's drawn position (`BattleLayout.drop_pos`). New `motes` capture mode; `test_battle_layout` pins the nook, the sky fall and the fade-in (165 tests / 16,543 assertions). Sim rules and all hashes unchanged.
- **2026-12-18 — Public Windows build published on GitHub Releases (v0.3.0-m2).** `export_presets.cfg` ("Windows Desktop": x86_64, one `Gloamgarden.exe` with the PCK embedded, `tests/*` and `tools/*` excluded) and `tools/package_release.ps1` (headless import → `--export-release` → zip with `tools/release/HOW TO PLAY.txt`, `CREDITS.txt` and `Godot-License.txt`, the engine's full `COPYRIGHT.txt`). Output: `Gloamgarden.exe` 105.3 MB with the Gloamgarden icon and version 0.3.0.0 stamped; `dist/Gloamgarden-v0.3.0-m2-windows-x64.zip` 36.6 MB attached to GitHub Release `v0.3.0-m2`. Verified: the zip extracts to an empty folder, the exe boots headlessly and renders the main menu (Movie Maker, Intel UHD 770); the only exit message is the known ObjectDB-leak notice. The exe is unsigned (SmartScreen "More info → Run anyway"); a clean-machine "never had Godot" run is still pending. No game code, sim rules or baselines changed (165 tests / 16,543 assertions).
- **2026-12-18 — Playtest round 4 direction recorded in the plan (not yet implemented).** Owner direction: (a) the campaign follows a logical time-of-day continuation — daytime levels first, then golden hour, dusk, night and so on (§2.9; the biome table now has a Time-of-day column; the slice's current labels — 1-3 Golden Hour before 1-4 Afternoon — are out of order and will be reordered); (b) before each fight the player starts with **6 empty loadout slots** and fills them from a selection of unlocked flora (§2.10); (c) the pre-battle screen shows the **possible enemies for that particular level**, generated from the level's wave data, with threat badges; (d) the roster needs wide variety of flora and Gloam with different toughness ("hardness") and damage classes — taxonomy added in §2.6 (Gloam toughness Light → Boss; damage classes Bite / Rending / Siege / Spitter / Disruptor / Tunneller; flora damage bands Chip / Standard / Heavy / Siege and delivery tags), target 20 flora / 15 enemies + 5 bosses; each biome introduces new class combinations. No code or data changed in this round; implementing (a)–(c) plus the first new roster entries is the first item of the next slice pass.
- **2026-12-18 — Round-4 slice pass implemented: briefing, enemy preview, day → night ladder, Fortified Cairnback.** (a) **Pre-battle briefing** (`src/ui/briefing.tscn/.gd`): six empty slots (all start empty on every visit), a selection grid of the garden's unlocked `card_pool`, "Recommended" auto-fill (`R`), Start Battle enabled only when all six slots hold distinct pool flora, Enter to start / Esc back, a footer hint that explains refusals ("All 6 slots are full…", "Fill all 6 slots…"), hover tooltips with full stats. Each garden now carries `card_pool` and a 6-card `default_loadout()`: 1-1 pool = the daylight six; 1-2 pool = those six + Caltrop Creeper; 1-3…1-6 pool = all 8 with the core six recommended (Lanternbud, Thistle Slinger, Bramble Bulwark, Cinderbloom, Twinbell, Heartroot). `M2Catalog.loadout_rejection / resolve_loadout / level_pool / default_loadout` validate a choice; `BattleLaunch.launch(id, chosen)` carries it; `battle.gd` passes it as `level_cfg["loadout"]` into `BattleSim` (the loadout was already hashed), so the battle's card bar is exactly the chosen six on hotkeys `1`–`6`. Retry keeps the six; Next Garden returns to the briefing. (b) **Enemy preview** from wave data: `M2Catalog.enemy_kinds_for / enemy_preview(level_id)` lists every Gloam kind present in the level's waves in roster order — portrait medal, wing badge for flyers, name, threat badge chips (Boss / Air / Ground / Fortified / Armored / Burrower / Splitter) and a one-line answer cue. New `EnemyDef` taxonomy helpers: `toughness_class()`, `damage_class()`, `movement_type()`, `threat_badges()`, `default_answer_cue()`, plus an authored `answer_cue` on all 8 enemies. The right-hand "POSSIBLE GLOAM" panel shrinks to a compact row layout at 8 kinds so every garden fits. Level select cards show pools ("CHOOSE 6 FROM 6/7/8"), the wave-derived enemy kinds and a "Choose Loadout →" footer that now opens the briefing. (c) **Day → night ladder:** 1-3 is now **Afternoon** (`grove_afternoon` — the bright blue-sky grove palette) and 1-4 **Golden Hour** (`pond_golden` — the warm amber pond palette); the ladder reads Morning → High Noon → Afternoon → Golden Hour → Evening → Midnight. (d) **Cairnback** (Fortified): 360 HP, armor 7, speed 2, 12 bite damage every 40 ticks, slow stone-cairn walker with `answer_cue` "Fortified — thistles barely scratch it. Cinderbloom, Heartroot or Dawnlance ignore its armor."; new cartoon sprite `src/assets/art/enemy_cairnback.svg` (16th SVG), on the title cast row too; added to waves in 1-5 (waves 5–8) and 1-6 (waves 5–8). (e) **Baselines** with the recommended six (`slice_demo.gd`, all VICTORY): 1-1 tick 21128 kills 65 lost 0 `16630b2e6028e452` · 1-2 tick 22335 kills 84 lost 0 `edc929020c5230fa` · 1-3 tick 25628 kills 104 lost 1 `af97749ecc55b32a` · 1-4 tick 25020 kills 115 lost 0 `c6d1e1c95f9c47df` · 1-5 tick 26100 kills 127 lost 0 `ebd744f127db7957` · 1-6 tick 26640 kills 128 lost 1 `40ea7b2f6b4d9cd9`; M1 demo `7e8d6adb3b676355` and greybox `5737741cd5b69934` unchanged. **173 tests / 17,470 assertions pass** (new suite `test_briefing_loadout.gd`: slots/pools/rejection/resolution, wave-driven preview order, taxonomy rows for all 8 enemies, ladder labels & palettes, BattleLaunch hand-off, sim loadout + hash + custom-loadout victory; `test_m2_content.gd` updated for 8 enemies, Cairnback, pools and new baselines). `tools/check.ps1` now also boots the briefing, level-select and main-menu scenes headless. Visual captures inspected: briefing empty (1-1, 1-3, 1-6), partial picks (1-4), Recommended-filled (1-3), level select with new pools/previews, title cast row with Cairnback, 1-3 afternoon and 1-4 golden-hour battles with the 6-card bar, new `cairn` capture mode (Cairnback in 1-5). The published `v0.3.0-m2` zip predates this pass. **Still to do from the round-4 direction:** a Spitter/Disruptor Gloam and more flora delivery types, and a human playtest of the new briefing flow.
- **2026-12-18 — Round-5 slice pass implemented: Sporecap, the first Spitter-class Gloam.** (a) **Sim** (`SIM_VERSION` stays 3; the new behaviour is additive and 1-1…1-3 are untouched): new `"spitter"` behaviour in `battle_sim.gd`. A Spitter must be on the lawn (`pos_x < 9000`); it picks the rightmost living non-hazard flora in its lane at or ahead of it within `attack_range` and, when that target is in range, stops walking and spits every `attack_interval_ticks` for `damage` (applied instantly to the plant's HP). It never bites, never targets ground hazards (so a Caltrop Creeper is ignored as a target but still damages and chills it), and a plant killed by a glob is recorded in `flora_lost_count` with `flora_died.reason = "spat"` (and `enemy_id`). New `enemy_spat` event (`enemy_id, kind, lane, x, flora_id, target_kind, column, target_x, damage, hp`) plus the existing `flora_hit`; new `enemy_spit` SFX cue. `EnemyDef.attack_range`, `damage_class() == &"spit"`, `threat_badges()` appends `"Spitter"`, default answer cue added. (b) **Content:** **Sporecap** (`sporecap`) — Tough × Spit × Ground, 200 HP, speed 3, 16 damage every 60 ticks, armor 0, range 2200 (2.2 plots); badges `["Ground", "Spitter"]`; answer cue "Stops out of reach and spits at your front flora — wall up; out-range it with shooters. Caltrops cut it too." Paired 120–180 ticks behind a same-lane shield so the wall soaks the globs: 19 spawns in 1-4 (waves 5–8), 20 in 1-5 (waves 5–8), 20 in 1-6 (waves 5–8 — first Sporecaps in wave 5 of every garden that has them). (c) **Presentation:** new cartoon sprite `src/assets/art/enemy_sporecap.svg` (17th SVG; height 110 in `ArtLibrary`), title cast row now shows nine Gloam and the blurb reads "Nine Gloam creatures"; battle view draws the arcing lime spore glob with a droplet trail and splat ring, a small rear-back on the throw, a "Slimed!" float on a spat-down plant, and the `enemy_spit` squelch; briefing `EnemyRow` adds the Spitter badge colour and a tight layout (rows 64 px when a garden previews 9 kinds, so 1-6's nine rows fit). (d) **Baselines** (`slice_demo.gd`, all VICTORY, recommended six): 1-1 tick 21128 kills 65 lost 0 `16630b2e6028e452` · 1-2 tick 22335 kills 84 lost 0 `edc929020c5230fa` · 1-3 tick 25628 kills 104 lost 1 `af97749ecc55b32a` (all three unchanged) · 1-4 tick 25020 kills 134 lost 0 `4ee44542c00ce362` · 1-5 tick 26100 kills 147 lost 2 `0f6579f2eb23b0e6` · 1-6 tick 26619 kills 146 lost 1 `98a7e57164fafcd3`; M1 demo `7e8d6adb3b676355` and greybox `5737741cd5b69934` unchanged. **176 tests / 17,830 assertions pass** (new Sporecap suite in `test_m2_enemies.gd`: standoff + target choice + glob cadence + wall kill + `"spat"` reason + retarget, no spitting from the mist road and never biting the edge wall, Caltrop ignored as a target but still cutting it; `test_m2_content.gd` and `test_briefing_loadout.gd` updated for 9 enemies, the Spitter taxonomy and new baselines; `test_m2_integration.gd` expects `enemy_spit`). New `sporecap` capture mode (1-5) shows the glob in flight. `tools/check.ps1` green. The published `v0.3.0-m2` zip predates this pass. **Still to do from this direction:** a Disruptor Gloam and more flora delivery types, and a human playtest of the briefing flow.
- **2026-12-18 — Linux build and public release `v0.3.1-m2` (Windows x64 + Linux x64).** `export_presets.cfg` gains a second preset, **`Linux`** (platform `Linux`, `binary_format/architecture = "x86_64"`, PCK embedded, `tests/*,tools/*` excluded, export path `build/linux/Gloamgarden.x86_64`). No game code changed: the project is pure GDScript with no native extensions, no Windows-only paths and no `OS.get_name()` branches, so the Linux editor/export template renders the same resources. `tools/package_release.ps1` was rewritten to build **both** archives in one run (`-Platform all` default; `windows` or `linux` builds one): `dist/Gloamgarden-v<version>-windows-x64.zip` (flat: `Gloamgarden.exe` + docs; Windows resource version now `0.3.1.0`) and `dist/Gloamgarden-v<version>-linux-x64.tar.gz` (top folder `Gloamgarden-v<version>-linux-x64/` with `Gloamgarden.x86_64` stored **mode 755**, owned by root, plus `HOW TO PLAY.txt`, `CREDITS.txt`, `Godot-License.txt`). The Linux archive is built on Windows with the GNU tar that ships with Git for Windows (`--force-local --owner=0 --group=0 --numeric-owner --mode=755`, with Git's `usr/bin` on PATH for gzip); the system bsdtar was rejected because it stores `-rw-rw-rw-` and loses the executable bit. Each platform's export template (`windows_release_x86_64.exe`, `linux_release.x86_64`) is only required when that platform is built. `tools/release/HOW TO PLAY.txt` covers Linux extraction/run (`tar -xzf …`, `./Gloamgarden-v0.3.1-m2-linux-x64/Gloamgarden.x86_64`, `chmod +x` fallback), the Vulkan driver requirement of Forward+ on Linux and the Linux save path (`~/.local/share/godot/app_userdata/Gloamgarden/progress.cfg`). Version bumped to **`0.3.1-m2`** (`project.godot`, `test_project_config.gd`, release texts). Verified: Linux export succeeds headlessly; the `tar.gz` extracted under WSL2 Ubuntu keeps mode 755; the extracted `Gloamgarden.x86_64` boots the main menu headless with exit 0 and no script errors; the Windows zip rebuilt from the same commit extracts to an empty folder and its exe boots headlessly and renders the main menu. GitHub Release **`v0.3.1-m2`** (tag on the merged round-5 `main`) carries both archives; the old `v0.3.0-m2` release (Windows only, 7 Gloam) is left untouched. Not yet done: a run on a physical Linux desktop with a GPU (no Vulkan window has been opened on Linux). Tests unchanged: **176 tests / 17,830 assertions** pass (the only test edit is the version string).

### 6.1 Vertical-slice gate (M2 exit criteria)

The slice is our proof that the game can beat the original where it matters. All must be true:

- **Looks:** in a blind side-by-side with the genre benchmark (internal test only), ≥ 7 of 10 testers prefer or tie our visual presentation, and ≥ 8 of 10 describe the game as "beautiful" or "high production value" unprompted.
- **Plays:** ≥ 80% of external testers voluntarily start a second level; ≥ 70% finish the three slice levels without help; no tester needs the tutorial explained twice.
- **Feels:** 3 levels × 4–8 minutes each, with all juice checklist items from §3.3 present.
- **Runs:** 60 fps minimum @ 1080p on the Intel UHD 770; sim tick p99 ≤ 1 ms; zero errors/warnings in the log; deterministic replay tests green.
- **Ships:** a signed-off Steam-style build (windowed/fullscreen, gamepad, rebind, pause, save/resume, settings) runs on a machine that has never had Godot installed.

If the vision is not clearly there at M2, we fix the slice before building more content — or reshape the concept. We do not scale up a "maybe."

**Status (2026-12-18): gate open.** Technical groundwork for the "Feels" and "Runs" rows is in place
(deterministic replay tests green, slice levels 4–6 minutes by the bot, most §3.3 juice items
present, `slice_demo` + capture frames verified). Not yet demonstrated: the "Looks" blind comparison,
all "Plays" playtest numbers, real-hardware 60 fps in the battle scene, zero-warning logs, and the
"Ships" exported build with settings/rebind/gamepad. The current visuals are in-house vector art
plus procedural VFX/audio; whether that is "clearly there" against the genre benchmark has to be
judged by humans with the build in hand.

---

## 7. Steam & Launch Plan

### 7.1 Steamworks setup (start during M3, not later)

- **Steam Direct:** $100 recoupable fee per title (confirm current terms in Steamworks). Needs your legal entity, tax, and bank details — that part is yours; I'll prepare everything around it.
- **Steam page timing:** publish the Coming Soon page early in M3, at minimum 2 weeks before release and ideally 3–6 months before, to accumulate wishlists. All capsule art, screenshots, and trailer must be final-quality — the page is the first impression.
- **Demo & festivals:** free demo (first biome or 3–4 curated levels) submitted to **Steam Next Fest** roughly 2–3 months before launch. Demo progress carries into the full game.
- **Wishlist heuristic:** aim for **10,000+ wishlists** before launch; many indie launches struggle below 7,000. Next Fest + a strong trailer + dev logs are the main levers. Treat this as a target, not a promise.

### 7.2 Steam features at 1.0

- **Achievements:** 25–30, covering campaign completion, biome challenges, no-Wardstone clears, relic combos, daily streaks; no grindy "play 1,000 hours" entries; one cosmetic for Thornmode.
- **Steam Cloud:** saves via Auto-Cloud; conflict-safe atomic save format.
- **Leaderboards:** Daily Bloom (score/time) and Nightfall (waves). Because Steam leaderboards are client-trusted, 1.0 uses sanity checks + deterministic replay hashes; a lightweight verification service or curated friends-only boards can follow post-launch.
- **Steam Input / controller:** native gamepad support, glyphs, Steam Deck Verified checklist (readability at 1280×800, suspend/resume, default gamepad config, no launcher).
- **Optional post-launch:** trading cards, points shop, rich presence, Workshop — only if the game earns the audience.

### 7.3 Store and marketing assets

- 6–8 screenshots and a 60–90 second trailer: hook in the first 5 seconds, real gameplay by second 8, dusk transition and boss moment shown, logo + release date/wishlist end card.
- Short and long descriptions, feature bullets, GIFs, press kit (logo, key art, screenshots, fact sheet), dev-log cadence (2–4 posts during M3–M4), creator keys before launch.
- Store tags and copy say **"lane defense" / "tower defense"** — never "Plants vs. Zombies-like" in store copy, ads, or metadata. Avoid using the *PvZ* trademark to market the game.

### 7.4 Pricing (recommendation)

- Premium one-off: **$14.99–$19.99** depending on final scope and review scores; regional pricing via Steam's suggested table.
- 10–15% launch-week discount to convert wishlists, then standard seasonal sale cadence. No launch-day DLC, no pre-order bonuses.

### 7.5 Legal, compliance, and ops

- Clear the final name (trademark + domain + Steam search) before the page goes live; register the business/tax details as needed.
- Written contracts for commissioned art/audio with explicit commercial rights and source-file delivery.
- `docs/CREDITS.md` for every asset (fonts, SFX, music, art packs, plugins).
- Steam's AI-content disclosure if any generative asset ships; our default plan is human-made final assets.
- Age-rating questionnaire, accessibility tags, privacy policy if any analytics are added (default: no third-party telemetry at launch beyond Steam's own stats).
- EULA optional (Steam's standard is usually enough for a small title).

---

## 8. Risks & Mitigations

| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| Art/audio doesn't reach "better than the original" | Medium | **Critical** | Style frame + blind test gate at M2; fund pro key art/music early; cut roster size before cutting quality |
| Art/audio budget or pipeline slips | Medium | High | Placeholder-first pipeline; modular rigs; start commissioning during M0–M1; scope options A/B/C in §3.5 |
| Scope creep (new modes, plants, mechanics) | High | High | Out-of-scope list; change control after M2; parking-lot in `DECISIONS.md` |
| IP / trademark conflict | Low–Medium | High | Original world and names; clearance check before Steam page; no *PvZ* references in marketing |
| Performance on integrated GPUs / Steam Deck | Medium | Medium | Budgets from day one; benchmark scene in CI; overdraw and particle caps; quality presets |
| Balance becomes unsolvable or trivial | Medium | Medium | Deterministic sim + bots + data-driven tuning; playtests every phase |
| Steam integration surprises on 4.8 | Medium | Medium | `SteamService` interface + stub; integrate only after M2; verify GodotSteam or thin GDExtension against Steamworks SDK; test on a clean account |
| Determinism breaks (Daily Bloom unfair) | Low–Medium | Medium | Fixed tick, own RNG, no float-sensitive platform APIs in sim; replay hash tests on Windows + Linux in CI |
| Save corruption / cloud conflict | Low | High | Atomic writes, rolling backups, migration tests, versioned schema |
| Solo burnout / motivation dip | Medium | Medium | Always-playable build every week; milestone demos; sustainable hours; celebrate slice |
| Launch visibility (no wishlists) | Medium | High | Steam page early; demo + Next Fest; trailer first; consistent dev logs; creator outreach |

---

## 9. Decisions & Open Questions

### Decided (pending your approval)

- Working title **Gloamgarden**; original IP and lore; family-friendly spooky tone.
- **Godot 4.8 stable + typed GDScript**, Forward+, Windows + Linux x86_64 builds / Steam first (Linux export added 2026-12-18, ADR-0024; macOS/iOS are not targeted).
- Deterministic 60 Hz simulation separated from presentation; data-driven Resources.
- 5 × 9 lanes, Lumen economy, terrain + Dusk cycle, Wardstones, Heartwood abilities.
- 2D HDR lighting, shaders, particles, adaptive music as core visual identity.
- Premium one-off pricing; no microtransactions.
- **Pre-battle briefing** before each fight: the player fills **6 empty loadout slots** from a
  selection of unlocked flora, and the screen shows the **possible enemies for that specific
  level** (owner direction, 2026-12-18; §2.10 — **built** in the round-4 slice pass: `src/ui/briefing.*`).
- **Logical level progression by time of day** — daytime levels first, then golden hour, dusk,
  night and so on in one direction (owner direction, 2026-12-18; §2.9 — **built**: the six gardens now run Morning → High Noon → Afternoon → Golden Hour → Evening → Midnight).
- **Roster variety across toughness and damage classes** for both flora and Gloam (owner
  direction, 2026-12-18; §2.6 — taxonomy live in `EnemyDef` and the briefing preview; Fortified **Cairnback** added to the slice in the round-4 pass and Spitter **Sporecap** in the round-5 pass; full roster is M3 work).

### Open — your call (sensible defaults in bold)

1. **Art & audio sourcing:** commission bespoke (A), premium packs + editing (B), or in-house placeholder-first (C)? **Default: C for M0–M1, then A for M2 if budget allows.** *Update 2026-12-18: M2 shipped with in-house hand-authored SVG sprites and procedural audio (option C) so the slice is playable and license-clean; replacing them with commissioned art/audio at the same paths/names remains the recommended next investment (ADR-0014, ADR-0015).*
2. **Time commitment / target launch window:** is ~25–30 h/week and an ~8-month 1.0 realistic, or should we plan a shorter/longer runway? **Default: plan for 8 months, re-baseline at M2.**
3. **Budget for art/audio/Steam fees:** rough range helps choose A/B/C. **Default: assume placeholder-first until you set a budget.**
4. **Pricing:** **$16.99** proposed (range $14.99–$19.99).
5. **Launch language(s):** English first, localization-ready; add more if the wishlist audience asks. **Default: English at launch.**

---

## 10. Execution Log & Immediate Next Steps

### M0 — done 2026-12-18 (technical)

1. ~~Install/verify Godot 4.8; create `project.godot`, repo, `.gitignore`, CI workflow, directory skeleton, input map, settings skeleton; write `docs/RULES_SPEC.md`.~~ Done (CI file added; first GitHub run pending push).
2. ~~Deterministic sim core — grid, tick loop, seeded PCG32 RNG, Lumen, lane movement, Wardstones — with unit tests and a headless run.~~ Done (57 tests; `sim_demo.gd`; `sim_bench.gd` p99 26 µs).
3. ~~Render baseline on the target iGPU.~~ Done (`src/dev/benchmark.tscn`: 62.7 fps avg / 59.5 fps 1% low on UHD 770 @ 1080p, synthetic).
4. ~~Write the style-frame brief for art direction.~~ Done (`docs/ART_BIBLE.md` §9).

**M0 gate still open:** sign-off on `RULES_SPEC.md` and the style-frame brief; art/audio sourcing decision.

### M1 — "First Bloom" (technical work done 2026-12-18; fun gate pending)

1. ~~Finalize M1 rules in `RULES_SPEC.md` and add their tests first.~~ Done — `RULES_SPEC.md` v2 matches the implemented `SIM_VERSION = 2`; 7 new sim suites cover cards, production, thistle combat, cinderbloom splash, waves/win, content, and M1 determinism/replay.
2. ~~Implement flora and enemies as data + behavior hooks: 4 flora (Lanternbud, Thistle Slinger, Bramble Bulwark, Cinderbloom) and 3 enemies (Gloamling, Skitter, Barkback), projectiles, card recharge, Lumen production.~~ Done — `src/content/m1_catalog.gd` + behaviours in `src/core/sim/battle_sim.gd`; status effects (chill/slow) deferred until a flora needs them.
3. ~~Build the greybox battle scene: grid rendering, lane view, placeholder flora/enemy visuals, wave runner, HUD wireframe, mouse planting + hotkeys, speed toggle, pause, instant retry.~~ Done — `src/battle/battle.tscn` (+ `battle.gd`, `battle_view.gd`, `battle_hud.gd`, `card_button.gd`, `placeholder_art.gd`, `battle_layout.gd`), launched from the title screen's "Enter the Garden"; `tools/greybox_demo.gd` + `tools/battle_capture.gd` for bot proof and visual smoke captures.
4. **Next — first internal playtest:** is the ~2–3-minute greybox level (bot clears it in 134.6 s) fun without final art? Tune costs, timings, and wave pacing from human feedback; watch the F3 perf overlay on the UHD 770 during real play.
5. **M1 gate:** 5 internal testers finish the level unaided and ask for another; then begin M2 target-quality art/audio production for the vertical slice (art/audio sourcing decision §9 still open).

### M2 — Vertical slice (weeks 6–11)

Produce the approved style frame, build biome 1 levels, full juice/VFX/audio pass, menus/settings/rebind/gamepad, Steam stub, and run the ~20-person external playtest against the §6.1 gate.

**Done 2026-12-18 (technical build, v0.3.0-m2):**

1. ~~Rules v3 + tests: terrain, Dusk, chill, new behaviours, boss, abilities, pending children.~~ Done — `RULES_SPEC.md` v3, `SIM_VERSION = 3`, suites `test_m2_content`, `test_m2_terrain`, `test_m2_flora`, `test_m2_enemies`, `test_m2_dusk_abilities`, `test_m2_integration`.
2. ~~Biome 1 content: 8 flora, 6 enemies + Rootbound Stag, 2 abilities, 3 levels with terrain and Dusk timings.~~ Done — `src/content/m2_catalog.gd`, `src/dev/slice_bot.gd`, `tools/slice_demo.gd`.
3. ~~Illustrated art pass + VFX + audio.~~ Done in-house — 15 SVG sprites in `src/assets/art/` + `art_library.gd`, M2 effects in `battle_view.gd`, `src/audio/sfx_director.gd` + `audio.gd`.
4. ~~Menus, level select, responsive HUD, progress save, pause/result flow.~~ Done — `src/ui/main_menu.*`, `src/ui/level_select.*`, `src/battle/battle_hud.gd`, `src/battle/card_button.gd`, `src/meta/progress_store.gd`, `src/battle/battle_launch.gd`.
5. **Not done yet:** settings screen / display settings application; rebinding UI; full gamepad mapping and glyphs; Steam stub (`SteamService`); real-hardware fps capture of the battle scene; style-frame blind test; ~20-person external playtest; commissioned final art/audio; "zero warnings" log pass (the headless battle boot still prints one engine ObjectDB-leak notice on exit). **Exported build: done 2026-12-18** — unsigned Windows x64 zip on GitHub Releases (`v0.3.0-m2`, via `tools/package_release.ps1`), superseded the same day by `v0.3.1-m2` with Windows x64 + Linux x64 archives; still to verify on a machine that has never had Godot installed (and on a physical Linux desktop with a GPU) and to sign for Steam.
6. **Round-4 slice pass (owner direction 2026-12-18 — §2.6, §2.9–2.10): mostly done 2026-12-18.**
   - ~~Pre-battle briefing screen with 6 empty loadout slots chosen from the garden's selection, "Recommended" auto-fill, Start enabled only when all six are filled.~~ Done — `src/ui/briefing.tscn/.gd`, `M2Catalog.loadout_rejection / resolve_loadout / level_pool / default_loadout`, `BattleLaunch.launch(id, chosen)`, 6-card bar on `1`–`6`.
   - ~~Enemy preview generated from the garden's wave data (portraits, threat badges, answer cues).~~ Done — `M2Catalog.enemy_kinds_for / enemy_preview`, `EnemyDef.toughness_class / damage_class / movement_type / threat_badges / default_answer_cue / answer_cue`.
   - ~~Reorder the six gardens' time of day onto the day → night ladder.~~ Done — 1-3 Afternoon (`grove_afternoon`), 1-4 Golden Hour (`pond_golden`).
   - ~~Tests and baselines re-pinned for the 6-card loadouts.~~ Done — 173 tests / 17,470 assertions; `slice_demo.gd` wins all six; `tools/check.ps1` boots the UI scenes too.
   - ~~Begin widening the roster across toughness and damage classes: the Fortified class.~~ Done — **Cairnback** (360 HP, armor 7) in 1-5 and 1-6, sprite `enemy_cairnback.svg`.
   - **Still open:** a **Disruptor** Gloam and further flora delivery types per §2.6; a human playtest of the new briefing flow (is choosing six from eight fun, or does 1-1/1-2 need teaching copy?). ~~Rebuild/re-upload the public release so it includes this pass.~~ Done in `v0.3.1-m2` (item 8).
7. **Round-5 slice pass (2026-12-18): the Spitter class — done.**
   - ~~Spitter behaviour in the sim: stops out of melee reach and spits at the front non-hazard flora in its lane; never bites; hazards ignored as targets but still hurt it.~~ Done — `"spitter"` behaviour in `battle_sim.gd` (`_update_spitter`, `_spitter_target`, `_enemy_spit`), `EVENT_ENEMY_SPAT`, `flora_died.reason = "spat"`.
   - ~~Sporecap content entry: Tough × Spit × Ground, 200 HP, range 2200, 16 damage / 60 ticks, armor 0; placed in 1-4, 1-5 and 1-6 waves 5–8.~~ Done — `M2Catalog.SPORECAP` (19 / 20 / 20 spawns), `EnemyDef.attack_range`, `"Spitter"` badge and answer cue.
   - ~~Presentation: sprite, height, cast row, spore-glob VFX, SFX, briefing badge + tight row layout for 9-kind previews.~~ Done — `enemy_sporecap.svg`, `enemy_spit`, `battle_view.gd` `_draw_spits`, `briefing.gd` `EnemyRow` 64 px tight layout.
   - ~~Tests and baselines re-pinned.~~ Done — 176 tests / 17,830 assertions; 1-4 `4ee44542c00ce362`, 1-5 `0f6579f2eb23b0e6`, 1-6 `98a7e57164fafcd3`; `tools/check.ps1` green.
   - **Still open:** a **Disruptor** Gloam and further flora delivery types per §2.6; human playtest of the briefing. ~~Rebuild/re-upload the public release.~~ Done in `v0.3.1-m2` (item 8).
8. **Linux build + public release `v0.3.1-m2` (2026-12-18): done.**
   - ~~Add a Linux (x86_64) export preset.~~ Done — `Linux` preset in `export_presets.cfg` (same embedded-PCK single executable, same exclusions).
   - ~~Teach `tools/package_release.ps1` to package Linux.~~ Done — `-Platform all|windows|linux`, `dist\Gloamgarden-v<version>-linux-x64.tar.gz` with a top-level folder and `Gloamgarden.x86_64` stored mode 755 via Git's GNU tar.
   - ~~Verify the Linux binary runs.~~ Done — extracted and booted headless under WSL2 Ubuntu (exit 0, no script errors); the Windows zip rebuilt from the same commit and re-verified.
   - ~~Publish a release with the Linux build.~~ Done — GitHub Release `v0.3.1-m2` (tag on merged `main`) with both Windows and Linux archives; `v0.3.0-m2` left as history.
   - **Still open:** a run on a physical Linux desktop / Steam Deck with a GPU (only the headless WSL2 boot has been done); Linux archive/desktop signing is not set up; CI still runs on Windows only (it does not build export archives).

---

*This plan is a living document. Changes are recorded in `docs/DECISIONS.md` and reflected here.*
