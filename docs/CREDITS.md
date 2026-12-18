# Credits & License Log

Every third-party asset, tool plugin, font, sound, and library that ships with or is bundled into
the game must be listed here with its source, license, and proof of commercial-use rights. If an
asset is not on this list, it does not ship.

**Current status (2026-12-18, v0.3.0-m2):** there are **no third-party art, audio, or font assets**
in the project. All character art is hand-authored vector illustration created for this project, and
all audio is synthesised procedurally at runtime by our own code. The only third-party component is
the Godot Engine itself (and development tools that do not ship).

## Engine and runtime

| Item | Version | License | Notes |
|---|---|---|---|
| Godot Engine | 4.8 stable (`6b1d9928d`) | MIT | Engine/runtime; not a game asset. License text ships in the downloadable build: `tools/release/Godot-License.txt` (Godot 4.8's full `COPYRIGHT.txt`, 100,339 bytes) is zipped beside `Gloamgarden.exe` as `Godot-License.txt`, with `tools/release/CREDITS.txt` naming the engine. An in-game credits screen is still to come. |

## Fonts

| Font | Source | License | Where used |
|---|---|---|---|
| Godot default embedded font | Built into Godot Engine | SIL Open Font License 1.1 (per Godot distribution) | **All UI text in the M2 slice (interim).** The two licensed display + body families planned for the slice have not been chosen yet — see "Pending" below. |

## Art

| Asset | Author / Source | License | Notes |
|---|---|---|---|
| `icon.svg` | Original for this project (2026-12-18) | Project-owned | Emblem placeholder |
| `src/assets/art/flora_*.svg` (8 files) | Original for this project, hand-authored SVG (2026-12-18; redrawn in the cartoon pass the same day) | Project-owned | M2 cartoon character portraits: Lanternbud, Thistle Slinger, Bramble Bulwark, Cinderbloom, Frostfern, Twinbell, Caltrop Creeper, Heartroot. 256×256 viewBox, feet at y ≈ 222. |
| `src/assets/art/enemy_*.svg` (9 files) | Original for this project, hand-authored SVG (2026-12-18; redrawn in the cartoon pass the same day; `enemy_cairnback.svg` added in the round-4 slice pass; `enemy_sporecap.svg` added in the round-5 slice pass) | Project-owned | M2 cartoon character portraits: Gloamling, Skitter, Barkback, Gloam Moth, Burrower, Bloater, Sporecap, Cairnback, The Rootbound Stag. |
| `src/vfx/shaders/menu_background.gdshader` | Original for this project | Project-owned | Animated dusk backdrop (title, level select, pre-battle briefing) |
| `src/vfx/shaders/bench_orb.gdshader` | Original for this project | Project-owned | Dev benchmark only (does not ship) |
| Board, terrain, VFX and particle drawing (`src/battle/battle_view.gd`, `placeholder_art.gd`) | Original for this project | Project-owned | Procedural `_draw()` and particle code, not assets |

No commissioned or third-party art has been integrated yet. The SVG sprites are interim in-house
illustration (option C in `PLAN.md` §3.5); replacing them with commissioned art is a funding and
contract decision still pending with the project owner.

## Audio

| Asset | Author / Source | License | Notes |
|---|---|---|---|
| All sound effects and the music loop | Original for this project — synthesised at runtime in `src/audio/sfx_director.gd` (2026-12-18) | Project-owned | 47 named effects + a 16-second looping bed, rendered to 22.05 kHz mono 16-bit PCM on first use. No audio files are stored in the project and no samples, loops, or recordings are used. |

No third-party or recorded audio has been integrated yet. The procedural director covers the
feedback layer; a composed adaptive score and recorded ambience/SFX remain the plan for the final
audio pass.

## Tools (development only, not shipped)

| Tool | License | Use |
|---|---|---|
| Godot Engine editor | MIT | Editor, import, headless tests, Movie Maker captures |
| Git | GPL-2.0 | Version control (`origin` on GitHub, public repo) |
| GitHub Actions | — | CI (workflow added; run status unconfirmed) |

## Pending before Steam

- [ ] Choose and license two SIL OFL fonts (display + body), embed/attribute them as required, and
      record them above (currently on the Godot default font).
- [ ] Decide on commissioned final art (option A in `PLAN.md` §3.5) and sign contracts with explicit
      commercial rights + source-file delivery; record any new assets here.
- [ ] Decide on a composer / sound designer for recorded music, ambience, and SFX, or confirm that
      the procedural audio ships as final; record agreements here.
- [x] Include the Godot MIT license text in the exported build — done 2026-12-18: the Windows
      release zip ships `Godot-License.txt` (Godot 4.8's full `COPYRIGHT.txt`) and `CREDITS.txt`
      beside `Gloamgarden.exe`. Still to add an in-game credits/license screen before Steam.
- [ ] Verify Steam AI-content disclosure requirements if any generative tool contributes to a
      shipped asset (current slice assets are hand-authored / code-generated with no generative
      model output).
