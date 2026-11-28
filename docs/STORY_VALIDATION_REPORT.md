# Dead Hours — Story Validation Report

> Generated against `assets/data/story.json`; re-run with the commands below.
> Engine target: Godot 4.x

---

## Summary

| Check | Result |
|-------|--------|
| Total checkpoints | **51** (Ch1: 22, Ch2: 11, Ch3: 18) |
| Duplicate IDs | ✅ None |
| Total endings | **7** |
| Broken links (choice → next / checkpoint → next) | ✅ None |
| Reachability from `ch1_start` | ✅ **51/51** checkpoints reachable |
| All 7 endings reachable | ✅ Yes |
| Dead ends (non-ending with no exit) | ✅ None |
| Flag references vs `FlagsManager.gd` | ✅ All condition flags defined |
| CSV translation coverage | ✅ 228 rows (44 UI + 184 story), full en + pt-BR |

---

## Endings Reachability

| Ending | Reachable | Route |
|--------|-----------|-------|
| `ending_hero` | ✅ | Hold the gate for 3 hours → convoy arrives |
| `ending_survivor` | ✅ | Evacuate through north tunnel |
| `ending_martyr` | ✅ | Draw the horde away alone |
| `ending_drifter` | ✅ | Refuse Riverside screening → survive outside walls |
| `ending_coward` | ✅ | Sneak in during the horde chaos / stay silent |
| `ending_cure` | ✅ | Danny survives experimental treatment → cure released |
| `ending_silence` | ✅ | Stealth-steal supplies → leave alone (fixed) |

**Fix applied this session:** `ending_silence` was previously unreachable — the `ch3_convergence` checkpoint had no branch leading to the stealth/silence route. A choice link was added; all 51 checkpoints now verify as reachable with zero dead ends.

---

## Chapter Structure

- **Chapter 1 — The Apartment** (`ch1_*`): Elena's arrival, Marcus's imitation at the door, escape route decision, Danny at the truck.
- **Chapter 2 — Route 9** (`ch2_*`): Garcia's gas station group — truth/lie/stealth triangle, Danny's verdict, the road north.
- **Chapter 3 — Riverside** (`ch3_*`): Dr. Chen's medical screening, Danny's fever outcome, the horde, the final convergence with 6 ending choices.

---

## Validation Method

`tools/ci_checks.py` checks:
1. **Uniqueness** — every checkpoint ID appears exactly once across all chapters, and JSON objects contain no duplicate keys
2. **Link integrity** — every `next` and choice target resolves to a real checkpoint ID; blank choice destinations are errors
3. **Dead ends** — any non-ending checkpoint with no choices and no `next`
4. **Flag integrity** — every flag token referenced in conditions/set operations exists in `FlagsManager.gd` (85 flags defined)
5. **i18n coverage** — every `text`/`line`/`description`/`consequence_text` string in the story exists as a key in `locale/en.csv`, and every CSV row has a unique key plus nonempty `en` and `pt_BR` cells
6. **Export presets** — required filters, identifiers, versions, and placeholder values

`StoryValidator.validate_story()` additionally checks scene references, ending metadata, choice structure, and reachability/orphans from the runtime entry checkpoint.

---

## How to Re-run

```bash
python3 -m unittest discover -s tools -p "test_*.py" -v
python3 tools/ci_checks.py                       # presets, story graph, locale coverage
# In Godot: call StoryValidator.validate_story() (Script Editor > File > Run, or CI)
```

These commands validate the current files; they do not regenerate this report. After changing story data or locale rows, manually refresh the summary counts, chapter breakdown, ending routes, and CSV row counts above.

Extend the checks in `tools/ci_checks.py` when adding new text-bearing fields to the story schema.
