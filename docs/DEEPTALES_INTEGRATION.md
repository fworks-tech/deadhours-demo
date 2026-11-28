# DEEPTALES ↔ Dead Hours: integration contract

DEEPTALES is the authoring/generation framework used to produce story, art and locale
content. Dead Hours is a standalone Godot game. This document defines the boundary so
neither side silently changes the other. Status: proposed until the studio confirms it.

## Authority

| Concern | Authority | Rule |
|---|---|---|
| Story graph, flags, endings | `assets/data/story.json` | No `.gd` file contains story text or new flags. |
| Format definition | `assets/data/story_schema.json` | Schema changes require a save/content compatibility note. |
| Save files | Game runtime (`user://saves/`) | DEEPTALES never reads or writes player saves. |
| Localization | `locale/en.csv` (`en`, `pt_BR` columns) | English player-facing strings are the keys passed to `tr()`; do not replace them with stable IDs. |
| Art provenance | `assets/data/asset_sources.json` | Every distributed asset has a source/license entry. |
| Build/signing secrets | Local machine or CI secrets | Never committed; see `EXPORT_GUIDE.md`. |

## Content flow

1. DEEPTALES generates or edits content in its own workspace.
2. A human copies the result into this repo and runs `python tools/ci_checks.py` plus the
   headless `StoryValidator.validate_story()` gate.
3. CI must pass before the content is considered shippable.
4. Story schema version is recorded in `story.json:version`; a breaking change increments it.

There is no runtime SDK, network call, or import hook from DEEPTALES in this game today.
Adding one requires an ADR and an explicit adapter at the boundary, not changes spread
across the autoloads.

## Compatibility rules

- `SaveManager.SAVE_VERSION` changes only with a migration step in `_migrate()`.
- Removing or renaming a flag requires a migration or an explicit default; old saves must still load.
- Removing a checkpoint referenced by a save is a breaking content change: keep a redirect or bump the save version.
- New story content must not change `start_checkpoint` without a save migration.

## Localization and telemetry

- The game loads locale CSVs at runtime and looks up the English display string via `tr()`; DEEPTALES must not rewrite those keys in place.
- Telemetry: none. No player data leaves the device. Any future analytics needs a privacy
  review and a store disclosure before release.

## Offline behavior

The game is fully offline. If DEEPTALES or its services are unavailable, the shipped game
must still start, load saves and reach all seven endings using only bundled files.
