# ADR-002: Autoload initialization order is an explicit contract

**Date:** 2026-11-28

**Status:** Accepted

## Context

The runtime uses nine Godot autoloads. Several `_ready()` methods depend on another
autoload already being initialized: `ChoiceManager` connects to `StoryManager` signals,
`AudioManager` reads `SettingsManager` values and connects to `StoryManager`, and flag
defaults must exist before the first flag-dependent story operation runs.

Runtime methods also reference other autoloads, but those calls happen after startup. The
initialization order in `project.godot` is therefore not cosmetic; it is part of the
runtime contract.

## Decision

Keep the explicit autoload order in `project.godot`:

1. `GameManager`
2. `StoryManager`
3. `ChoiceManager`
4. `FlagsManager`
5. `SaveManager`
6. `SettingsManager`
7. `AudioManager`
8. `SceneManager`
9. `BackgroundManager`

An autoload may reference another autoload from runtime methods, but an autoload that
consumes another autoload during `_ready()` must be registered after its provider. Signal
connections and settings reads belong in `_ready()`, not `_init()`.

Reordering autoloads requires reviewing every `_ready()` dependency and running the
headless test suite. New eager cross-autoload calls require the same review.

## Alternatives Considered

| Option | Why Considered | Why Rejected |
|---|---|---|
| Alphabetical order | Easy to scan | Breaks provider-before-consumer initialization |
| One coordinator autoload | Centralizes startup | Adds a new owner for unrelated services and more indirection |
| Lazy lookup everywhere | Removes apparent ordering requirements | Hides initialization failures and makes startup timing harder to reason about |

## Consequences

**Positive:** Signal wiring and initial settings reads have predictable timing.

**Negative:** The order remains an implicit dependency that can be broken by a seemingly harmless project-file edit.

**Neutral:** Runtime references between autoloads remain valid because Godot registers all autoloads before normal scene flow begins.

## References

- `project.godot` → `[autoload]`
- `autoload/ChoiceManager.gd`
- `autoload/AudioManager.gd`
- `autoload/FlagsManager.gd`
- Issue #34
