# Spec: Release Readiness (demo -> store-ready)

## Problem

The demo has a data-driven story engine, but four release blockers keep it from being
reproducibly shippable: ambiguous export presets with placeholder signing secrets and
stale branding; a save format that can corrupt or resume at the wrong checkpoint;
no automated gate that runs on a clean checkout; and no verifiable contract with the
DEEPTALES authoring side. QA on devices is planned, not evidenced.

## Proposed Solution

One branch, one PR, five small slices:

1. Export config: unique preset indices, `include_filter` for non-resource data,
   documented IDs/versions, signing secrets removed from the repository.
2. Persistence: atomic temp + `.bak` writes, an explicit migration chain, load-time
   validation with backup fallback, slot bounds, choice eligibility re-check, and
   autosave after the checkpoint transition.
3. Automation: a pinned Godot headless CI job that imports, runs a counted test runner,
   runs the existing static story validator, and smoke-runs a packed build.
4. Contract: a short engine/DEEPTALES boundary document (content, saves, localization,
   telemetry, offline, compatibility).
5. Evidence: an audit report that verifies the external opinion against this checkout
   and records what this PR closes and what still blocks a store release.

## Out of Scope

- Signed store builds and real device QA runs (needs a machine, keystores and devices).
- Rewriting story content, art, audio, or the top-down gameplay layer.
- Porting to Godot 4.7 or adding gdUnit4 to the project.
- Making the local save authoritative for any online service.

## Acceptance Criteria

- [ ] Every `[preset.N]` index in `export_presets.cfg` is unique; no placeholder password or team ID remains.
- [ ] Presets include `*.json` and `*.csv` so `story.json` and locale files reach an export.
- [ ] Saves are written via temp file + `.bak`; a truncated primary falls back to the backup.
- [ ] `MAX_SLOTS` is enforced; unknown flags and wrong types are rejected on load.
- [ ] A choice whose `requires` no longer holds is refused at `make_choice()` time.
- [ ] Autosave captures the checkpoint the player is entering, not the one they left.
- [ ] `python tools/ci_checks.py` and the headless runner both gate on a clean checkout.
- [ ] The engine/DEEPTALES boundary is documented with a named authority for content and saves.

## Testing Strategy

- **Python gates** (no engine needed): preset uniqueness, filters, secrets, story graph,
  end count, explicit start checkpoint.
- **Unit/integration (Godot headless, `tests/TestRunner.tscn` → `tests/test_runner.gd`)**: save round-trip and
  backup fallback, slot bounds, flag merge/type coercion, choice re-validation,
  checkpoint/state sync, and the existing `StoryValidator.validate_story()` result.
- **Build smoke (CI)**: `--export-pack` then `--main-pack --quit-after 300`, with a log
  grep for `SCRIPT ERROR` / `ERROR:`. Godot exit codes alone are not trusted.
- Local Godot is not installed in this workspace, so the runner is authored here and
  executed by CI; the Python gates were run locally.

## Gaming skills applied

Fetched from `gamedev-skills/awesome-gamedev-agent-skills` (checked 2026-11-11) and used
as checklists, not vendored into this repo:

- `save-systems` + `versioning-and-migration`: integer version, pure `vN -> vN+1`
  migrations, atomic temp + `.bak` write, backup fallback, load-time validation, refuse
  newer saves, autosave at a safe boundary, JSON numbers cast back to int.
- `godot-export`: unique preset indices, `include_filter` for `.json`/`.csv`, secrets in
  `.godot/export_credentials.cfg` rather than presets, pack smoke run with log grep.
- `godot-gdscript-headless-testing`: `SceneTree` runner, counted failures,
  `quit(1 if failed else 0)`, fresh-checkout import step, CI log capture.
- `dialogue-systems` / narrative-design practice: keep flags as the single state spine,
  re-check conditions where the effect is applied, keep story text out of code.

## ADR-001: saves stay local JSON with an explicit migration chain

**Status:** Accepted. Local saves are player-controlled and there is no online authority;
JSON stays readable and diffable. Older saves are migrated step by step, newer saves are
refused. The chain stays in `SaveManager` even when versions are added, because removing a
migration strands saves written by that version.

## Additional architecture decisions

- [ADR-002: Autoload initialization order](adr/002-autoload-ordering.md)
- [ADR-003: SceneManager transition queueing](adr/003-scene-manager-queueing.md)
- [ADR-004: StoryManager checkpoint indexing](adr/004-checkpoint-indexing.md)

## Tasks

- [ ] `fix(export)`: rewrite `export_presets.cfg` with unique indices, aligned branding, data filters and no secrets
- [ ] `chore`: widen `.gitignore` for signing material and Python caches
- [ ] `fix(save)`: atomic writes, migrations, validation, slot bounds, autosave placement
- [ ] `fix(flags)`: merge defaults and coerce JSON numbers on load
- [ ] `fix(story)`: revalidate choice requirements and declare the start checkpoint
- [ ] `test`: headless runner plus Python CI gates
- [ ] `ci`: pinned Godot pipeline
- [ ] `docs`: audit verification, DeepTales contract, stale doc references
