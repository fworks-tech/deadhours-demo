# ADR-004: Checkpoints are indexed by exact string ID

**Date:** 2026-11-28

**Status:** Accepted

## Context

`story.json` stores checkpoints inside chapter dictionaries, but choices, saves, mission
resume and ending restoration look them up by ID. Repeated full scans make those lookups
unnecessarily expensive and obscure the identity rules used by persisted saves.

Synthetic tests also register checkpoint data directly on `story_data`, so lookup must
remain compatible with that fixture pattern.

## Decision

`StoryManager` flattens all chapter checkpoints into `_checkpoint_index` whenever
`story_data` is assigned.

- IDs are exact, case-sensitive strings. They are not normalized or rewritten.
- Indexed lookup is the normal path and is expected to be O(1).
- If the index misses, `find_checkpoint()` performs a compatibility scan for newly added
  synthetic checkpoint IDs registered directly on `story_data`. Replacing or removing an
  already indexed checkpoint requires rebuilding the index.
- `start_checkpoint` wins when it names a valid checkpoint. Otherwise entry falls back to
  the first checkpoint in the lowest-numbered chapter. If that chapter has no checkpoints,
  the result is an empty string; lookup does not continue to later chapters.
- Duplicate checkpoint IDs are invalid. The validator and CI gates must reject them rather
  than relying on index overwrite order.

The nested chapter structure remains the authoring source of truth; the index is a runtime
lookup cache.

## Alternatives Considered

| Option | Why Considered | Why Rejected |
|---|---|---|
| Scan every chapter on every lookup | No derived state to maintain | Repeated work on choice, save and restore paths |
| Normalize IDs | More forgiving authoring | Breaks exact save references and hides content mistakes |
| Store only a flat story | Simpler lookup | Loses chapter grouping required by authoring and validation |

## Consequences

**Positive:** Runtime lookup is fast and persisted checkpoint IDs keep exact semantics.

**Negative:** Duplicate IDs would overwrite in the index if validation were bypassed.

**Neutral:** The fallback scan preserves synthetic fixture compatibility but must not replace index maintenance in production code.

## References

- `autoload/StoryManager.gd`
- `addons/story_validator/StoryValidator.gd`
- `tools/ci_checks.py`
- `assets/data/story.json`
- Issue #34
