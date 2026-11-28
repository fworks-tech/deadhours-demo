# Dead Hours — Android Device QA Playbook

One-click deploy from the game root:

    python3 tools/deploy_device.py --check   # env diagnostics
    python3 tools/deploy_device.py            # build + install + launch + smoke logs

Requirements: Godot 4.3 stable (`GODOT_BIN`), Android platform-tools (`adb` on
`PATH` or `ADB_BIN`), a phone with Developer options + USB debugging.

## Per-build checklist

- [ ] Install via `deploy_device.py` — no signature/storage errors
- [ ] Launch: cold start < 5s to main menu
- [ ] Touch input: tap targets register on first try, no double-fire
- [ ] Safe area: portrait layout keeps UI clear of the notch and gesture bar
- [ ] Back button: record the current behavior; mission pause/back handling is still an open QA item
- [ ] Audio: ducks correctly on notification, resumes after focus loss
- [ ] Process death: background the app, kill via `adb shell am kill <pkg>`,
      relaunch, choose **Continue**, and confirm the checkpoint saved after the last completed choice restores
- [ ] 30-min play session: battery drain reasonable, no thermal warning
- [ ] Scene loads < 2s; RAM < 300 MB mid-tier (record actual numbers below)

## Per-game QA log (fill during passes)

| Date | Build | Device/Android | Cold start | RAM | Battery/30min | Issues |
|---|---|---|---|---|---|---|

Playtest coverage: reach all seven endings on a device and record each run here.
For the static graph check, use `StoryValidator.validate_story()` and
`python tools/ci_checks.py`; there is no `tools/author_cli.py` in this repo.
