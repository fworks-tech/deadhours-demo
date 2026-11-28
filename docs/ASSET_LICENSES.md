# Asset Licenses — Dead Hours

Every external asset in the project must be listed here with its license and
source. If a license is unclear, the asset does not ship.

## Third-party assets

### REEBOO Labs — PSX Retro Seamless Textures

The seven shipped surfaces come from the **PSX Retro Seamless Textures free
sample** by REEBOO Labs. They are recoloured for Dead Hours and used inside the
game, not redistributed as a texture pack.

| Shipped file | Source texture |
|---|---|
| `assets/images/textures/floor_tile.png` | `tiles_checker_black_white.png` |
| `assets/images/textures/floor_carpet.png` | `horror_wallpaper_red.png` |
| `assets/images/textures/floor_concrete.png` | `concrete_panels_grey.png` |
| `assets/images/textures/floor_wood.png` | `brick_herringbone_red.png` |
| `assets/images/textures/wall_brick.png` | `brick_classic_red.png` |
| `assets/images/textures/wall_concrete.png` | `concrete_cracked_grey.png` |
| `assets/images/textures/metal_rust.png` | `metal_plates_rusty.png` |

**License:** royalty-free use in commercial and non-commercial games; modification
allowed. Original or modified files may not be resold or redistributed alone, in
templates, bundles, asset packs, or texture libraries. Full text:
`docs/licenses/reeboo_psx_retro_textures_LICENSE.txt`.

**Source:** https://reebo0.itch.io/psx-retro-textures-free-sample

The shipped files are already graded for the neon-noir palette. Do not run
`tools/grade_textures.py` against the current set: it is a legacy ambientCG
replacement tool and would overwrite these REEBOO files with different assets.

### GegX — Fresh Zombies

`assets/images/sprites/zombies_painted/*.png` comes from **GegX FREE PACK - FRESH
ZOMBIES v1.1**: fresh zombie, shopper, heavy, old man, and teen, with four
directions and a 12-frame walk.

**License:** use in any project, commercial or free; no credit required; no resale
or redistribution of the assets themselves.

**Source:** https://gegx.itch.io/fresh-zombies-painted

The sheets were downscaled from 192 px to 128 px per frame with the pack pivot
preserved. `assets/data/painted_zombies.json` holds the runtime mapping.

### GegX — Painterly Backgrounds

Four background paintings come from **Painterly Backgrounds Free** by GegX:

- `assets/images/backgrounds/ch1_stairwell_smoke.png`
- `assets/images/backgrounds/ch2_station_night.png`
- `assets/images/backgrounds/ch3_riverside_fog.png`
- `assets/images/backgrounds/ch3_riverside_night.png`

**License:** use in commercial and non-commercial projects, modified or not; no
resale or redistribution as an image pack; no AI training. The pack is
AI-generated and the author discloses it.

**Source:** https://gegx.itch.io/painterly-backgrounds-free

## Original project assets

The following assets are original work generated for Dead Hours and belong to
the project:

- `assets/images/sprites/topdown/*_sheet.png` — baked from `TopDownFigure.gd`
  by `tools/bake_character_sheets.gd` (8 directions × 8 frames, 160 px cells).
- `assets/images/portraits/` — original painterly character portraits.
- `assets/images/backgrounds/` — original painterly backgrounds, excluding the
  four GegX files listed above.
- `assets/images/sprites/objects/*.png` — doors, lockers, and weapon pickups,
  baked from `TopDownObjectArt.gd` by `tools/bake_object_sprites.gd`.
- `assets/audio/**` — music, ambience, voices, and SFX synthesised from maths by
  `tools/make_audio.py`. No third-party samples. Rebuild with
  `python3 tools/make_audio.py`.
- `assets/data/*.json` — game data and provenance metadata.
- UI, shaders, and procedural gameplay art created in the project.

**Machine-readable registry:** `assets/data/asset_sources.json`.

## Deliberately rejected

- **Kenney.nl** packs: CC0 and a good fit, but the site blocks automated
  downloads (HTTP 403). Safe to add by hand later; drop the pack in
  `assets/external/` and register it here first.
- **OpenGameArt "Top down home furniture"**: usable but CC-BY 3.0 and pixel-art
  sized (8–64 px), which fights the current flat-shape furniture read.
- **LimeZu / itch.io interiors**: free versions are non-commercial or require
  the paid tier; not used without a purchased license.
