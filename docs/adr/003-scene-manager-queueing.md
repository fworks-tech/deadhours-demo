# ADR-003: Scene transitions use a single pending-request slot

**Date:** 2026-11-28

**Status:** Accepted

## Context

Story flow, save restoration, ending handling and menu actions can request scene changes
while a fade is still running. A transition lasts 0.5 seconds out and 0.5 seconds back in.
Starting another tween reentrantly corrupts the overlay state, while silently dropping the
request can lose a mission, save or ending transition.

## Decision

`SceneManager.change_scene()` guards active fades with one pending-request slot, with one
start-signal exception:

- While `_is_transitioning` is true, store the requested path in `_pending_scene`.
- `scene_change_started` fires before `_is_transitioning` becomes true. A synchronous
  handler that requests another faded scene can start a second tween, so callers must not
  request a scene synchronously from that signal.
- The pending slot holds one request; the latest request wins.
- After the active fade completes, emit `scene_change_completed` for the active target,
  then start the pending request.
- A queued request runs with the default `fade = true` behavior.
- `fade = false` changes immediately only when no transition is active.
- There is no cancellation or priority API.

`_current_scene_path` updates only after `change_scene_to_file()` succeeds. A failed load
logs an error and does not report the failed path as current. `_perform_scene_change()`
still returns normally, so both fade paths emit `scene_change_completed` for the failed
target; the signal is not proof that the scene loaded.

## Alternatives Considered

| Option | Why Considered | Why Rejected |
|---|---|---|
| Drop requests during a transition | Simplest implementation | Can lose story, save or ending navigation |
| FIFO queue | Preserves every request | Can replay stale destinations after newer player intent |
| Reentrant transitions | Preserves every request immediately | Produces overlapping tweens and unreliable completion signals |

## Consequences

**Positive:** Normal requests during an active fade cannot replace the active tween, and the latest pending destination is retained.

**Negative:** Earlier pending requests are overwritten without start or completion signals. Only the most recent queued destination survives; callers cannot cancel or reprioritize it.

**Neutral:** Waiting for `scene_change_completed` alone does not guarantee ordering when another request is pending. A synchronous completion handler can start a new request before the manager drains the pending one, so callers must coordinate through a single transition owner.

## References

- `autoload/SceneManager.gd`
- `autoload/StoryManager.gd`
- `autoload/SaveManager.gd`
- `autoload/GameManager.gd`
- Issue #34
