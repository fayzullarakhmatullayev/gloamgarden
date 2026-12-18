# Credits & License Log

Every third-party asset, tool plugin, font, sound, and library that ships with or is bundled into
the game must be listed here with its source, license, and proof of commercial-use rights. If an
asset is not on this list, it does not ship.

## Engine and runtime

| Item | Version | License | Notes |
|---|---|---|---|
| Godot Engine | 4.8 stable (`6b1d9928d`) | MIT | Engine/runtime; not a game asset. License text to be included in the shipped build. |

## Fonts

| Font | Source | License | Where used |
|---|---|---|---|
| Godot default embedded font | Built into Godot Engine | SIL Open Font License 1.1 (per Godot distribution) | **M0 placeholder only** — title screen. Replace with licensed display + body fonts in M2. |

## Art

| Asset | Author / Source | License | Notes |
|---|---|---|---|
| `icon.svg` | Original for this project (2026-12-18) | Project-owned | Placeholder emblem |
| `src/vfx/shaders/menu_background.gdshader` | Original for this project | Project-owned | M0 title backdrop placeholder |
| `src/vfx/shaders/bench_orb.gdshader` | Original for this project | Project-owned | Dev benchmark only |

No commissioned or third-party art has been integrated yet.

## Audio

No music or sound effects have been integrated yet. (The title screen currently has no audio.)

## Tools (development only, not shipped)

| Tool | License | Use |
|---|---|---|
| Godot Engine editor | MIT | Editor, import, headless tests |
| Git | GPL-2.0 | Version control |
| GitHub Actions | — | CI (workflow added, not yet triggered) |

## Pending before M2

- [ ] Choose and license two SIL OFL fonts (display + body) and record them above.
- [ ] Art commissioning contracts with explicit commercial rights + source-file delivery.
- [ ] Audio composer / sound designer agreements with buyout or exclusive license.
- [ ] Verify Steam AI-content disclosure requirements if any generative tool contributes to a shipped asset.
