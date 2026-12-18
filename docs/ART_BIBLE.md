# Art Bible — Gloamgarden

**Status:** Draft v0.2 (M2 slice notes added) · **Date:** 2026-12-18 · Owner: to be confirmed (lead artist / art director)

This is the visual and audio north star for "looks better than the original": not more objects on
screen, but **light, depth, motion, cohesion, and sound**. Everything that ships must match the
approved style frame (see §9). The M0 title screen is a mood placeholder built on the palette below.
§12 records what the M2 slice actually implements (hand-authored SVG sprites, procedural VFX and
audio) so the gap between this target and the current build stays explicit.

> No *Plants vs. Zombies* artwork, characters, UI, logos, or music may be used as reference for
> asset creation. Use the mood references in §1 and the rules here.

---

## 1. North star

**"Luminous storybook diorama."** A hand-painted illustrated garden at the edge of an endless
forest, caught between golden hour and deep night. Warm lantern light from the greenhouse on the
left; cool violet-and-teal Gloam pressing in from the forest on the right. Bioluminescent flora
are the only true light in the dark — and the player's job is to keep them growing.

Mood references (tone, not copies): illustrated storybook spreads with visible brushwork; animated
feature background painting; bioluminescent night gardens and firefly photography; Art Nouveau
lantern and leaf motifs.

**The garden is the protagonist.** The player is the unseen Lamplighter; the world reacts to their
care (plants breathe, lamps flicker, fireflies gather, the greenhouse visually grows across the
campaign).

---

## 2. Color script

Core palette (tokens used by `menu_background.gdshader`; final palette lives in the art kit):

| Token | Hex | Use |
|---|---|---|
| `night_ink` | `#0E1333` | Deepest sky, silhouettes, UI backing, Gloam shadow |
| `dusk_violet` | `#3A2A5C` | Sky midtone, Gloam-lit rim light, secondary UI panels |
| `horizon_amber` | `#F08C4D` | Sunset band, action highlights, selected state |
| `lantern_gold` | `#FFC878` | Warm key light, Lumen motes, primary glow |
| `lumen_teal` | `#8FF0C8` | Lumen identity, friendly UI accents, charge states |
| `moon_lilac` | `#A99BF5` | Night fill light, boss arcs, rare items |
| `leaf_deep` | `#1D4A3F` | Foliage shadow mass |
| `leaf_mid` | `#2F7D63` | Foliage midtone |
| `bark_umber` | `#3B2A2A` | Trunks, roots, soil shadow |
| `gloam_ink` | `#16121F` | Enemy body mass (must pop against the mid-tone background) |
| `gloam_ember` | `#D6FF5C` | Enemy eyes/spores — acid yellow-green, never used on flora |
| `bone_parchment` | `#F5EDD8` | Primary text, card faces, Lumen counter |

**Color rules**
- Warm (lantern/Lumen) vs. cool (night/Gloam) is the master contrast. Never let the gameplay plane
  go fully warm or fully cool — the tension is the look.
- `lumen_teal` and `lantern_gold` belong to the player's side; `gloam_ember` belongs to enemies.
  Do not use `gloam_ember` for friendly UI or rewards.
- Background layers are lower contrast and pushed toward `dusk_violet` / `night_ink`; the gameplay
  plane always carries the strongest value contrast.
- Color never carries information alone: every gameplay state also has shape, icon, and motion cues
  (colorblind-safe by design).

---

## 3. Shape language

| Family | Geometry | Motion | Read |
|---|---|---|---|
| **Flora (player)** | Circles, arcs, upward growth, soft asymmetry, rounded leaf tips | Springy, bouncy, settle with overshoot; grows upward | Friendly, luminous, alive |
| **Gloam (enemy)** | Angular, drooping, thorny, hollow negative spaces, broken symmetry | Heavy, lurching, downward weight; sharp snaps on attacks | Hungry, damp, inevitable |
| **Garden / architecture** | Arches, lattices, lanterns, tiled roofs, climbing vines | Gentle sway, flicker, drifting particles | Safe, crafted, warm |
| **Forest / Gloam haze** | Tall verticals, reaching branches, hollow trunks, flat fog banks | Slow breathing parallax, creeping mist | Vast, watching, cold |
| **UI** | Leaf-and-lantern geometry, cut-paper framing, thin warm borders | Card lift, glow rim, 120–180 ms eases | Hand-made, tactile, legible |

**Silhouette test:** every flora and enemy must be recognizable as a solid black shape at 96 px
tall. If two units read the same in silhouette, redesign one before production.

---

## 4. Value, contrast, and lighting

- **Gameplay plane:** highest contrast, sharpest edges, clearest saturation. Grass/soil is a
  mid-value teal-green (never pure green) so both light flora and dark Gloam read on it.
- **Background:** 2–3 parallax layers, each cooler and lower contrast than the one in front.
- **Foreground:** dark, soft, out-of-focus foliage and bokeh at the frame edges only. Never cover
  interactive tiles, the card bar, or the wave preview.
- **Key light:** warm lantern/greenhouse light from the left (the garden). **Fill / rim:** cool
  moonlight from the upper right (the Gloam side). Enemy eyes and Gloam spores are emissive.
- **Dusk cycle** drives a `CanvasModulate` gradient and object lights:
  - **Golden Hour:** amber key, long soft shadows, pollen and warm bloom.
  - **Dusk:** violet sky, first fireflies, lanterns flicker on, teal Lumen pops.
  - **Deep Night:** deep blue base, strongest glow/bloom, tar-black enemy bodies, moon-lilac rim.
- **Normal maps + emissive masks:** every character and large prop ships with albedo, normal, and
  emissive (or mask) maps. Flat unlit sprites are not allowed in final assets.
- **Bloom discipline:** only emissive parts (eyes, motes, lantern cores, beams, charge tips) exceed
  HDR threshold 1.0. Large areas of white are forbidden; glow is a spotlight, not a wash.

---

## 5. Animation direction

- **Feel:** hand-keyed animation on 2s/3s at 12–24 fps with smooth transform overlays and mesh
  deformation, so motion has weight and snap while staying readable.
- **Rule of every action:** anticipation → action → overshoot → settle. Nothing moves linearly.
- **Everything idles:** breathing foliage, flickering flames, twitching roots, drifting pollen.
  An idle cycle is 2–4 s and never fully static.
- **Core timings (at 1× speed):**

| Event | Duration | Notes |
|---|---|---|
| Card selected / hover | 120–160 ms | Ease-out lift; glow rim |
| Flora planted | ~350 ms | Anticipation squash → stretch overshoot → settle; dust ring + chime |
| Basic attack | 250–450 ms | Clear wind-up pose before the projectile leaves |
| Hit reaction | 100–180 ms | Flash + 2–4 px knockback or 2° recoil |
| Standard enemy death | 450–800 ms | Dissolve to Gloam motes, not a generic fade |
| Heavy kill / boss hit | 120 ms hit-stop + shake | Reserve for real weight |
| Wardstone sweep | 600–900 ms | Lane-wide light sweep, brief slow-mo, debris |
| Boss entrance | 1.5–2.5 s | Camera push, letterbox bar, music layer swap |

- **Squash & stretch:** up to ~15% on flora, ~8% on enemies (they are heavy). Keep volumes plausible.
- **No animation clipping:** characters must never visually leave their lane's readable band.

---

## 6. VFX language

- **Player-side (flora, Lumen, Heartwood):** soft overlapping circles, rising arcs, teal/gold
  motes, leaf flecks, warm sparks, clean ring shockwaves. Motion rises and expands.
- **Enemy-side (Gloam):** ink-like splashes, spore puffs, ash flakes, thorn shards, ember-green
  cores. Motion droops, dissipates, or snaps.
- **Impacts:** a bright core flash (≤ 2 frames) + 3–6 directional particles + ring. Heavy hits add
  hit-stop and a short camera punch. Avoid full-screen flashes entirely.
- **Death:** body silhouette collapses into 6–12 Gloam motes that drift downward and fade; a few
  (boss) rise into the garden lamps.
- **Atmosphere per biome:** Hearthgarden (pollen, petals), Glasshouse Terraces (drifting leaves,
  glass glints), Tidewater Beds (rain, splashes, mist), Hollow Orchard (spores, fog wisps),
  Crown of Roots (fireflies, aurora ribbons, drifting embers).
- **Restraint:** VFX may never obscure enemy tells or the wave preview for more than ~200 ms.
  Respect the "reduce motion" and "flash intensity" settings.

---

## 7. Camera and composition (1920 × 1080)

- **Grid:** 5 lanes × 9 columns, centered slightly right of frame (~x 420–1700, y 210–900) so the
  greenhouse threshold and Wardstones have breathing room on the left and the mist road on the
  right.
- **UI zones:** card bar and Lumen counter along the bottom (~y 930–1060); Heartwood ability
  buttons bottom-right of the card bar; wave preview top-right; pause/speed top-left. UI never
  overlaps interactive tiles.
- **Depth layers:** sky/bioluminescent backdrop → far forest → mid forest + ruined arches →
  greenhouse structure → gameplay plane → foreground foliage + bokeh → UI.
- **Parallax and camera:** 8–20 px parallax per layer, subtle 6–10 px camera drift toward the
  mouse, 2–3% push during bosses and Wardstone sweeps. No camera rotation.
- **Resolution:** author at 1080p, scale to 1440p/4K and 1280×800 (Steam Deck). Keep all gameplay
  text ≥ 22 px at 1080p (≥ 30 px for card names) and test immediately at 1280×800.

---

## 8. UI and typography

- **Look:** illustrated cut-paper cards with warm ink outlines, thin lantern-gold inner border,
  parchment faces, teal cost gems. No default-engine widgets in final UI.
- **Typography:** two SIL OFL families (to be chosen at M2): a warm storybook display face for
  titles/card names, and a highly legible humanist sans for numbers, tooltips, and settings.
  Body ≥ 20 px at 1080p, line height 1.35, contrast ≥ 4.5:1.
- **States:** normal, hover, pressed, selected, disabled, cooldown, not-enough-Lumen, invalid-tile
  all need distinct shape/shader cues, not just tint.
- **Gamepad focus:** every focusable element gets a thick amber glow ring + slight scale-up;
  glyph prompts switch automatically between keyboard, Xbox, PlayStation, and Steam Deck.
- **Motion:** screen transitions use a soft iris/leaf-wipe (200–350 ms); buttons respond within
  100 ms; no unskippable UI animation.

---

## 9. Style-frame brief (M2 go/no-go)

Before any mass production, produce **one finished 1920×1080 in-engine shot** of Hearthgarden at
late Dusk, containing:

- **Flora (4):** Lanternbud (glowing, producing Lumen), Thistle Slinger (mid-fire pose), Bramble
  Bulwark (recoiling from a hit), Heartroot (half-charged beam, visible charge glyph).
- **Enemies (3):** two Gloamlings at different walk-cycle frames, one Barkback mid-armor-flex.
- **Action beat:** a Wardstone sweep firing in one lane (light ribbon + particles + pocket
  slow-mo), Lumen motes drifting toward the counter, a planted card cooldown in progress.
- **Environment:** wet flagstones reflecting lanterns, drifting pollen, fireflies waking, warm
  greenhouse light from the left, cool Gloam fog from the right, layered parallax visible.
- **Full HUD:** Lumen counter, five cards with cost and cooldown, two Heartwood buttons, wave
  preview, pause and speed controls.
- **Three lighting passes:** the same frame at Golden Hour, Dusk, and Deep Night.
- **Deliverables:** layered source files, normal + emissive maps, 1080p in-engine captures, a
  three-second gameplay GIF, and a 1280×800 Steam Deck capture.

**Acceptance criteria (mirrors `PLAN.md` §6.1):**
1. Every lane, enemy, and interactive tile is identifiable in under one second.
2. Internal blind comparison against the genre benchmark: ≥ 7/10 testers prefer or tie our look.
3. ≥ 8/10 testers describe it as "beautiful" or "high production value" without prompting.
4. Holds 60 fps on the Intel UHD 770 at 1080p (frame budget from `PLAN.md` §4.4).
5. Reads cleanly at 1280×800 without squinting.

If the style frame fails, the look is revised before M3 content begins. Placeholder art is not
allowed past M2 for any shipped biome.

---

## 10. Audio direction (companion to the visuals)

- **Music:** adaptive, layered score. 2–3 synchronized stems per biome (day / night / boss) that
  cross-fade on the Dusk cycle and boss arrival. One memorable 4-bar "Garden Theme" returns in
  every biome arrangement. Cozy orchestral-folk palette: music box, plucked strings, warm low
  woodwinds, soft hand percussion; darker low strings and breathy pads for the Gloam.
- **Ambience:** per-biome beds that shift with Dusk (crickets → rain → wind in fog → aurora hum),
  ducked slightly during dialogue-free UI overlays.
- **SFX identity:** flora sound green, woody, glassy; Gloam sounds hollow, damp, fibrous. Every
  frequent sound has 3+ round-robin variants and ±5% pitch jitter.
- **Mix:** buses Master → Music / SFX / Ambience / UI. Limiter on Master, ducking on large stings.
  Target ≈ −14 LUFS integrated; check on headphones and laptop speakers.

---

## 11. M2 slice implementation notes (what exists now)

These are the conventions the pipeline should preserve when the slice art is upgraded to the §9
target. All of it is in-house and project-owned (`CREDITS.md`).

### 11.1 Character sprites (`src/assets/art/`)

- **Files:** `flora_<kind>.svg` ×8 and `enemy_<kind>.svg` ×9, one per catalogue kind, hand-authored
  vector illustrations (the 16th, `enemy_cairnback.svg`, joined in the round-4 slice pass: a chunky
  stacked-stone cairn walker — slate and plum boulders, a mossy capstone with a little sprout, a
  glowing amber rune, stubby stone feet, glaring amber eyes and a cracked brow; the 17th,
  `enemy_sporecap.svg`, joined in the round-5 slice pass: a slow cartoon mushroom Gloam — violet
  stem body and little arms, magenta domed cap with glowing lime spots and a lime spore halo, big
  lime eyes, violet feet and a spore glob at its mouth). **256×256 viewBox**,
  fully transparent background, soft grounded shadow baked as a low-opacity ellipse, thick warm-ink
  outlines, lantern-gold / lumen-teal rim highlights on flora and `gloam_ember` eyes/spores on Gloam.
- **Cartoon pass (2026-12-18, after playtest feedback):** all 15 sprites were redrawn as bright,
  chunky storybook-cartoon characters — thick plum outlines (`#2E1A3E`, 6–9 px at 256), big glossy
  eyes with white highlight dots, rosy cheek ellipses, expressive brows and mouths, saturated
  radial/linear gradients with cel-style shine blobs. Gloam are bright characters (violet blob,
  magenta skitter, amber-shelled barkback, lavender-pink fluffy moth with eye-spot wings, violet
  mole with miner lamp, teal-mint bloater with fuse, plum stag with root antlers and moss), not
  near-black silhouettes. The fixed geometry contract is unchanged: 256×256, transparent
  background, feet anchored at y ≈ 222, no gameplay information baked into a sprite.
- **Flyer wing mark (procedural, not baked):** `PlaceholderArt.draw_wing_badge()` draws the golden
  wing disc (dark rim, gold fill, white two-feather glyph, optional pulsing glow ring). It is drawn
  on flora cards whose `FloraDef.hits_flyers()` is true (Twinbell, Heartroot) and above every flying
  Gloam in the battle view, with a pulsing gold ground ring under the flyer's shadow. The mark is
  UI/VFX, so it always matches the simulation rules.
- **Pivot contract:** the ground contact line sits at y ≈ 222 px (`ArtLibrary.FOOT_RATIO = 0.867`).
  Every sprite is drawn so its "feet" touch that line; the view anchors the sprite bottom there and
  scales to the per-kind drawn height below.
- **Drawn heights at nominal scale** (`ArtLibrary.FLORA_HEIGHT` / `ENEMY_HEIGHT`, in 1080p pixels):

| Flora | Height | Enemy | Height |
|---|---|---|---|
| Lanternbud | 114 | Gloamling | 100 |
| Thistle Slinger | 116 | Skitter | 98 |
| Bramble Bulwark | 122 | Barkback | 126 |
| Cinderbloom | 120 | Gloam Moth | 112 |
| Frostfern | 120 | Burrower | 108 |
| Twinbell | 120 | Bloater | 106 |
| Caltrop Creeper | 112 | Sporecap | 110 |
| Heartroot | 130 | Cairnback | 132 |
| | | The Rootbound Stag | 172 |

- **Fallback:** unknown kinds or un-imported textures return `null` from `ArtLibrary` and the view
  draws the old procedural silhouette (`PlaceholderArt`) at the same height. The game must never
  fail to render because an image is missing.
- **Same textures everywhere:** card icons, HUD ability buttons, the main-menu cast row (eight
  flora medallions with gold rings, nine Gloam medallions with rose rings, Stag drawn larger), the
  briefing's slot/selection cards and enemy preview rows, and level-select portraits all use
  `ArtLibrary` so the cast stays consistent.
- **What stays procedural on purpose:** reach/target indicators, projectiles, beams, pulser rings,
  caltrop thorns, burrow/split tells, Stag telegraph lane band and chevrons, weak-point glow,
  damage numbers, banners, screen tinting. Gameplay information is never baked into a sprite.

### 11.2 Terrain, Dusk and boss tells (battle view)

- **Terrain tiles** are drawn procedurally on the board from the active theme (`BattleView.THEMES`):
  loam = lawn with subtle speckles/sprouts; stone = pale flagstones with cracks (not plantable);
  pond = bright turquoise water with lily pads, ripples and glints (not plantable; slows ground);
  shade = lilac turf with white drifting wisps; high ground = raised yellow-green hill with a warm
  ridge highlight (range/speed boost). Each has a distinct silhouette/texture, not just a tint.
- **Themes & time of day:** six themes, one per garden, stepping along the day → night ladder —
  `meadow_morning` (Morning, 1-1), `terrace_noon` (High Noon, 1-2), `grove_afternoon` (Afternoon,
  1-3 — bright blue sky, mint horizon, cool sun), `pond_golden` (Golden Hour, 1-4 — warm amber
  sky, peach horizon, low sun), `orchard_evening` (Evening, 1-5), `heartwood_night` (Midnight,
  1-6). (The round-4 slice pass renamed the old `grove_golden` / `pond_afternoon` pair to
  `grove_afternoon` / `pond_golden` so the cool afternoon palette sits on 1-3 and the warm golden
  palette on 1-4.) Each defines sky gradient, sun/moon disc tint and x
  position, grass/stone/pond/shade/high-ground colours, road, mist and drift. The backdrop is a
  bright storybook gradient with a soft sun/moon glow, drifting clouds, lamp-lit sandstone terrace,
  themed road and pollen motes. A level opts in with its `theme` key; unknown keys fall back to
  `meadow_morning`.
- **Dusk overlays (lightened 2026-12-18):** Golden Hour = no overlay; Dusk = soft rose overlay
  (13% opacity) with the "Dusk Falls" banner; Deep Night = gentle indigo overlay (30%) with the
  "Deep Night" banner and a small moon glow. The HUD Dusk chip mirrors the phase name and colour.
  Overlays stay below the readability threshold of sprites and UI, and the bright board colours
  are chosen so the board reads clearly even under the Deep Night tint.
- **Rootbound Stag:** a lane warning band with forward chevrons and a pulsing border marks the
  telegraph; the boss bar (top-centre) shows name, `PHASE n`, `WINDING UP A CHARGE!`, `CHARGING!`,
  or `STAGGERED — WEAK POINT OPEN` (gold) with a 50% phase notch on the HP track. During stagger a
  golden weak-point glow and `WEAK POINT!` damage numbers read the ×1.5 window.
- **Result/idle juice:** floating numbers (`-150`, `+25`, `WEAK POINT!`), `DAWNLANCE!` banner, hit
  flashes, rings on placement/pulse/ward, Lumen collect arcs. All are driven by drained sim events.
- **Floating numbers are a dedicated top-most layer:** every floating value is drawn after the
  Dusk/Night tint, rain, screen flash and banner — never underneath them or underneath sprites —
  and sits on a dark ink pill (`night_ink`, 90% opacity) with a 2 px rim in the value's own colour,
  a soft drop shadow and a dark text outline. Font sizes are scaled 1.22× at spawn (plus ~8%
  pop-in bounce), values hold at full opacity for ~80% of their ~1 s life before fading, and each
  new number is staggered 30 px sideways / 20 px up from the previous one so simultaneous hits do
  not stack into an unreadable pile. This keeps damage and reward numbers legible on top of bright
  flower sprites (the issue reported after the first M2 playtest).
- **Lumen stars are chunky, outlined, and fall from the top** (playtest round 3): each Lumen drop
  is a five-point golden star with a thick plum ink outline, cream-lit face, white core and glint,
  soft halo, orbiting mini-sparkles and a dark backing disc — 19 px nominal radius (21.5 px while
  hovered) via `PlaceholderArt.draw_lumen_mote()`. Stars are drawn in their own pass *after* the
  Dusk/Deep Night tint, rain and screen flash, so they stay bright at night and above every plant
  and enemy. **Sky stars** fall from the top of the playfield (`BattleLayout.DROP_FALL_TICKS` = 32
  ticks ≈ 0.53 s, gravity ease-in, light trail with sparks, growing ground shadow, small landing
  burst ring). **Lanternbud stars** (`drop.source == "lanternbud"`) do not fall from the sky: they
  fade/pop in beside the plant at their nook (`BattleLayout.DROP_APPEAR_TICKS` = 18 ticks ≈ 0.30 s:
  scale 0.30 → 1.0 with a small overshoot, alpha 0 → 1, a soft expanding sparkle ring, no trail,
  shadow or landing burst). Every star comes to rest in the open ground nook at the lower-right of
  its plot (`BattleLayout.DROP_REST_OFFSET`), never on top of a plant's head — a Lanternbud's own
  golden star sits on the lawn beside it instead of blending into its bulb. Hover and click
  detection follow the star's current drawn position (`BattleLayout.drop_pos`). The TTL ring is a
  6.5 px dark backing arc with a 4.5 px gold progress arc at radius 31 px (34 px hovered).

### 11.3 UI

- **Style:** slate-teal ink panels (lightened from `night_ink`/`dusk_violet` on 2026-12-18 so the
  HUD feels friendly rather than dark), bone text, gold accents for primary actions, teal for Lumen,
  amber for warnings, rose for danger. Cards are rounded panels with the sprite portrait, name,
  cost gem and cooldown veil; air-capable cards add the golden wing mark (pulsing frame while a
  flyer is alive); unaffordable cards dim lightly (36% veil). Ability buttons carry a small drawn
  glyph.
- **Typography:** still the Godot default embedded font; the two SIL OFL families planned for M2 are
  **not yet chosen** — open before the Steam page.
- **Responsive bottom bar:** card width scales with card count (5–6 cards 204 px, 7 cards 189 px,
  8 cards 165 px, minimum 120 px) so cost and names never clip; the hint panel never drops below
  360 px and auto-fits its text. Since the round-4 slice pass the bar is the battle's 6-card
  loadout (`1`–`6`) chosen on the briefing.
- **Pre-battle briefing (`src/ui/briefing.*`, round-4 slice pass):** same slate-teal ink cards over
  the animated sky-and-hills menu backdrop, with the garden's accent as the loadout highlight and
  a warm rose/amber "POSSIBLE GLOAM" panel. Six `SlotCard`s: empty = dashed-feeling soft panel
  with a pulsing "+" ring and "Empty slot / Pick below"; filled = accent border, slot-number
  badge, gold cost pill, bobbing flora portrait, gold wing badge if anti-air, name and role tag
  (click removes). `RosterCard`s add a medal portrait, wing badge, name/role/cost and a state
  line ("★ In loadout · Slot N" in gold, "+ Add to loadout" in teal, "Slots full" dimmed at 55%
  when all six are taken). `EnemyRow`s (84 px, or 72 px compact when a garden fields eight kinds)
  show a 62 px portrait medal with wing badge for flyers, the name, colour-coded threat chips
  (Boss gold, Air teal, Fortified periwinkle, Armored amber, Burrower peach, Splitter lilac,
  Ground slate) and the one-line answer cue. Footer hint explains clicks/R/Enter/Esc and refusals
  ("All 6 slots are full…"); "Start Battle →" is gold when ready and dim slate when not.

### 11.4 Audio (current)

- Procedural synthesis only (`src/audio/sfx_director.gd`): 46 short effects plus a 16-second
  looping music bed generated at 22.05 kHz mono 16-bit. The `Audio` static bridge is the only call
  site. This covers the feedback layer (planting, shots, hits, waves, Dusk, boss, abilities, UI)
  but is **not** the adaptive score or recorded ambience described in §10; the music-bus structure
  (`Music` / `SFX` / `Ambience` / `UI`) is already in place for that upgrade.

---

## 12. Do / Don't

**Do**
- Protect the readability of the gameplay plane above all.
- Light every scene with a warm source and a cool source.
- Make silhouettes distinct before adding detail.
- Animate idles on everything; let the garden breathe.
- Keep glow to emissive accents and small motes.
- Log every asset and license in `docs/CREDITS.md`.

**Don't**
- Don't imitate *Plants vs. Zombies* characters, UI, fonts, sounds, or catchphrases.
- Don't use pure green lawns, pure black shadows, or pure white glow.
- Don't add particles or post effects that hide enemy tells.
- Don't use color as the only signal for a state.
- Don't ship default Godot theme controls or unlicensed assets past M2.
