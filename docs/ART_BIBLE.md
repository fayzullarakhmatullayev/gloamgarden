# Art Bible — Gloamgarden

**Status:** Draft v0.1 (M0) · **Date:** 2026-12-18 · Owner: to be confirmed (lead artist / art director)

This is the visual and audio north star for "looks better than the original": not more objects on
screen, but **light, depth, motion, cohesion, and sound**. Everything that ships must match the
approved style frame (see §9). The M0 title screen is a mood placeholder built on the palette below.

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

## 11. Do / Don't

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
