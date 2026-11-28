# Dead Hours — Story Validation Report

> Generated against `assets/data/story.json`; re-run with the commands below.
> Engine target: Godot 4.x

---

## Summary

| Check | Result |
|-------|--------|
| Total checkpoints | **51** (Ch1: 20, Ch2: 16, Ch3: 15) |
| Duplicate IDs | ✅ None |
| Total endings | **7** |
| Broken links (choice → next / checkpoint → next) | ✅ None |
| Reachability from `ch1_start` | ✅ **51/51** checkpoints reachable |
| All 7 endings reachable | ✅ Yes |
| Dead ends (non-ending with no exit) | ✅ None |
| Flag references vs `FlagsManager.gd` | ✅ All condition flags defined |
| CSV translation coverage | ✅ 208 rows (42 UI + 166 story), full en + pt-BR |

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

The repo gates (`tools/ci_checks.py` and `StoryValidator.validate_story()`) check:
1. **Uniqueness** — every checkpoint ID appears exactly once across all chapters
2. **Link integrity** — every `next` and choice target resolves to a real checkpoint ID
3. **Reachability** — BFS from `ch1_start`; flags any unreachable node
4. **Dead ends** — any non-ending checkpoint with no choices and no `next`
5. **Flag integrity** — every flag token referenced in conditions/set operations exists in `FlagsManager.gd` (73 flags defined)
6. **i18n coverage** — every `text`/`line`/`description`/`consequence_text` string in the story exists as a key in both `locale/en.csv` and `locale/pt_BR.csv`

---

## How to Re-run

```bash
python3 tools/ci_checks.py                       # presets, story graph, locale coverage
# In Godot: call StoryValidator.validate_story() (Script Editor > File > Run, or CI)
```

Extend the checks in `tools/ci_checks.py` when adding new text-bearing fields to the story schema.
