# Verified audit — Dead Hours (demo + DeepTales)

**Base:** commit `82f0a5d` (`main`) plus this branch's local checkout. Static review only:
no Godot binary or devices were available here, and no signed builds were executed.
The runtime points below are risks read from code, not observed results.

**Assumed load:** one developer editing `story.json` and producing mobile builds; CI
once per push; at most a few thousand players if published. This is not a multi-user
service with concurrent writes, so there are no check-then-write race findings.

**What this repo does:** a 2D mobile zombie-survival game in Godot 4, with all story
content in `assets/data/story.json`, nine autoloads and seven endings. The engine reads
the JSON at runtime and falls back to dialogue/choices when a checkpoint's scene is missing.

## Verification of the received opinion

| Claim in the opinion | Result in this checkout |
|---|---|
| Duplicate `[preset.3]` (iOS Release and Web) | **Confirmed** (`export_presets.cfg:115` and `:147` at the base commit). Fixed in this PR. |
| `BranchingPaths` / `com.branchingpaths.game` identity | **Confirmed** (`:25-26`, `:67-68`, `:105`, `:135`); the guide documents `com.fabioritzel.deadhours` (`EXPORT_GUIDE.md:28`). Fixed. |
| `MAX_SLOTS` without validation; no migration/atomic writes | **Confirmed** (`SaveManager.gd:12`, `:24-45`, `:64-78`). Fixed. |
| Autosave before advancing the checkpoint | **Confirmed** (`StoryManager.gd:207-215`). Fixed. |
| `make_choice()` does not re-check `requires`; `load_flags()` replaces everything | **Confirmed** (`StoryManager.gd:187-215`, `FlagsManager.gd:190-191`). Fixed. |
| No visible CI; validator is an `EditorScript` | **Confirmed** (no `.github/`; `StoryValidator.gd:12-20` is `@tool` + `EditorScript`, callable via `validate_story()`). CI added. |
| Missing `tools/author_cli.py`, `extract_strings.py`, `/tmp/validate_story.py` | **Confirmed** (references at `DEVICE_QA.md:30` and `STORY_VALIDATION_REPORT.md:3,63`; files do not exist). Docs fixed. |
| README 4.4 vs `project.godot` 4.3 | **Confirmed** (`README.md:3,11,121,190`; `project.godot:16`). Corrected to 4.3. |
| DEEPTALES has no executable contract | **Confirmed** (35 mentions in docs/JSON, none in `.gd`). Contract added. |
| Empty device-QA table | **Confirmed** (`DEVICE_QA.md:26-28`). Still open — requires a physical device. |
| Placeholder signing password | **Confirmed** (`export_presets.cfg:80`) and removed. No private key was in the repo. |

Nothing in the opinion was **outdated** or **false** in the examined checkout. Two points
were worse than the text said: presets did not export `.json`/`.csv` (see finding 2), and
the saved checkpoint went stale because `GameManager.current_checkpoint` was only written
in `start_new_game()` and `load_game()` (finding 4).

## Findings

### Must fix

1. **Web overwrites the iOS Release preset** (`export_presets.cfg:115,147`, base commit)
   - **What it is:** two `[preset.3]` blocks; the second (`Web`) replaces the first in an INI parser.
   - **Problem:** `--export-release "iOS Release"` may use Web options or fail with an ambiguous preset.
   - **Fix:** unique indices 0..4 (Web became `[preset.4]`).
   - **If skipped:** an iOS release ships with the wrong configuration and no warning.

2. **`story.json` and locale CSVs can be missing from the build** (`export_presets.cfg` — `include_filter=""`)
   - **What it is:** `export_filter="all_resources"` does not include non-resource data files.
   - **Problem:** the export contains the engine but not the content: the game opens with no story and no pt-BR.
   - **Fix:** `include_filter="*.json,*.csv"` on every preset (done; the Python gate verifies it).
   - **If skipped:** total production failure that never appears when running from the editor.

3. **Direct writes destroy the only save** (`SaveManager.gd:35-42`, base commit)
   - **What it is:** `FileAccess.open(path, WRITE)` truncates the file before writing.
   - **Problem:** a crash or dead battery mid-write leaves invalid JSON; there is no `.bak`.
   - **Fix:** temp + `.bak` + rename, with `.bak` fallback on read (`save-systems` skill).
   - **If skipped:** progress is lost with no recovery. **Fixed in this PR.**

4. **Resume returns to the wrong checkpoint** (`StoryManager.gd:207-215`; `GameManager.gd:56`)
   - **What it is:** autosave ran after effects but before `enter_checkpoint(next_id)`; also `GameManager.current_checkpoint` was never updated during play.
   - **Problem:** closing the app after a choice saves the origin checkpoint and a stale ID.
   - **Fix:** `enter_checkpoint()` syncs `GameManager`; autosave now runs after the transition.
   - **If skipped:** the player repeats or loses the decision scene. **Fixed in this PR.**

5. **Old/corrupt saves load invalid state** (`SaveManager.gd:64-78`; `FlagsManager.gd:190-191`)
   - **What it is:** no field/type validation and no defaults merge; `version` only blocked future versions.
   - **Problem:** a v1 save with no `flags` or with `trust_elena` as text enters the game and `int(actual)` silently fails in `check_condition()`.
   - **Fix:** version 2 with `1 -> 2` migration, validation (including checkpoint existence), type checks and preserved defaults.
   - **If skipped:** whole branches stop working after an update. **Fixed in this PR.**

6. **Ineligible choice still applies effects** (`StoryManager.gd:187-215`)
   - **What it is:** `requires` was only checked in `present_choices()`; `make_choice()` looked up the ID only.
   - **Problem:** a late click (timer/countdown) or a direct call applies effects from a locked option.
   - **Fix:** `make_choice()` calls `can_show_choice()` again before applying effects.
   - **If skipped:** the player gains an item/trust they could not have. **Fixed in this PR.**

7. **Quality is not reproducible** (no `.github/`; `StoryValidator.gd:12-20`)
   - **What it is:** the validator is a manually run `EditorScript`; reports cite scripts in `/tmp`.
   - **Problem:** a clean checkout cannot prove the graph, assets and export are healthy.
   - **Fix:** CI pinned to Godot 4.3, import, `tests/test_runner.gd`, `tools/ci_checks.py` and a PCK smoke run.
   - **If skipped:** content regressions only show up on a device. **Fixed in this PR** (real CI run pending at the time).

8. **Divergent release secrets/identity** (`export_presets.cfg:80,109,139`; `README.md:3`; `project.godot:16`)
   - **What it is:** placeholder password, `YOUR_DEV_TEAM_ID`, stale branding and versions 1.1.0/1.0.0; README says 4.4.
   - **Problem:** the release preset cannot sign, and the docs teach a bundle ID different from the configured one.
   - **Fix:** empty placeholders, `com.fabioritzel.deadhours`, 1.1.0 on all platforms, `.gitignore` for keystores, README 4.3.
   - **If skipped:** store build rejected or signed with the wrong identity. **Fixed in this PR.**

9. **DeepTales boundary has no contract** (35 mentions in docs/JSON; zero in `.gd`)
   - **What it is:** the repo cites the framework but does not define who owns content/saves.
   - **Problem:** a generator change can rewrite `story.json` and invalidate saves or localization unnoticed.
   - **Fix:** `docs/DEEPTALES_INTEGRATION.md` with authority, compatibility and offline mode.
   - **If skipped:** integration becomes accidental coupling spread across managers. **Documented in this PR.**

10. **Mobile QA is a plan, not evidence** (`docs/DEVICE_QA.md:26-28`)
    - **What it is:** a table header with no rows; seven endings, touch and low-end remain in open issues.
    - **Problem:** there is no proof the game starts, saves and performs on a real device.
    - **Fix:** outside code scope — record device/OS/build, RAM, startup, stability and seven-ending playthroughs before publishing.
    - **If skipped:** "no-go for stores" remains valid. **Open.**

### Should fix

11. **Schema documented but not enforced on load** (`StoryManager.gd:70-90`)
    - **What it is:** `load_story_data()` only checks existence and parsing; `story_schema.json` is not used at runtime.
    - **Problem:** a checkpoint with no `type` or with `choices` of the wrong type enters the engine and fails later.
    - **Fix:** use `StoryValidator.validate_story()` as a CI gate (done) and, for fail-fast in-game, call it from `load_story_data()`.
    - **If skipped:** content errors appear mid-play.

12. **Implicit initial checkpoint** (`story.json` — only `game_title`, `version`, `total_endings`, `chapters`)
    - **What it is:** the entry point was "first checkpoint of the lowest-numbered chapter".
    - **Problem:** reordering chapters or disconnected chapters changes the start without warning.
    - **Fix:** `"start_checkpoint": "ch1_start"` and `get_entry_checkpoint_id()` prefers it. **Fixed in this PR.**

13. **Validator can mask islands** (`StoryValidator.gd:85-103`)
    - **What it is:** the orphan BFS started at the first checkpoint of every chapter.
    - **Problem:** a chapter disconnected from the main flow counts as a valid entry, hiding unreachable sections.
    - **Fix:** when `start_checkpoint` exists, run BFS only from it.
    - **If skipped:** dead content survives validation.

14. **Documented tools are missing** (`STORY_VALIDATION_REPORT.md:3,63`; `DEVICE_QA.md:30`)
    - **What it is:** `/tmp/validate_story.py`, `tools/author_cli.py` and `tools/extract_strings.py` do not exist in the repo.
    - **Problem:** the validation command copied from the docs fails on any clean machine.
    - **Fix:** docs now point to `StoryValidator.validate_story()` and `python tools/ci_checks.py`. **Fixed in this PR.**

15. **Story text inside code** (`scripts/ui/GameOverScreen.gd:16-35,85`)
    - **What it is:** `ENDING_DETAILS` repeats the titles and narrations of all seven endings. The stale-brand `share_text` was fixed in this PR; the narration table remains.
    - **Problem:** violates the "story goes in JSON" rule; if `story.json` changes, the fallback shows stale text.
    - **Fix:** move the details into the ending checkpoints and delete the dictionary, keeping only a minimal fallback.
    - **If skipped:** two sources of truth for the same ending. **Open.**

16. No proof of versioned saves (`tests/` did not exist)
    - **What it is:** no test read a v1 save and asserted the migration result.
    - **Problem:** the migration chain can break without anyone noticing.
    - **Fix:** `tests/test_runner.gd` covers round-trip, backup, slots, flags, choices and a v1 fixture with migration assertions. **Fixed and tested in this PR.**

### Nice to have

17. **Tenth autoload missing from the docs** (`README.md:24-32` vs `project.godot:20-28`)
    - **What it is:** `BackgroundManager` is not in the README list.
    - **Fix:** add a line. Done in this PR.

18. `TopDownMission.gd` is 1,626 lines — splitting it by job (spawn, combat, progression) would reduce reading cost, but it is not a release risk.

`Verdict:` the demo can continue; the store cannot. Before publishing: run CI, sign builds, fill in `DEVICE_QA.md` and close privacy/age-rating.

`Lean: -12 lines in SaveManager by reusing _read_save() in get_save_info(); no new project dependencies (Pillow stays out of CI).`

`Not checked:` Godot execution (binary absent), Android/iOS builds, on-device performance, and the real integrity of `story.json` beyond the Python gate.
