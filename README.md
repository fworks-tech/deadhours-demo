# DEAD HOURS

**At 3:47 AM, the city went quiet. You didn't.**

<p align="center">
  <img src="assets/images/backgrounds/ch1_bedroom.png" alt="A rain-soaked apartment at night, with a lit phone on the desk and an open door leading into darkness" width="100%">
</p>

**Dead Hours** is a single-player, narrative-driven top-down zombie survival game for Android and iOS, built with **Godot 4.3**. Painterly cutscenes and consequential choices meet fast, one-hit-kill combat across three chapters and seven endings.

`Godot 4.3` · `Android + iOS` · `Main story: English + português (Brasil)` · `Single-player`

## The first night

The outbreak starts at 3:47 AM. You wake to screaming outside your apartment, a message from someone you trust, and a decision that cannot be taken back.

Over three chapters, you move from your apartment to a roadside gas station and finally to Riverside, a walled settlement promising safety. Every door you open, person you save, and life you take changes what waits for you at the end.

Dead Hours combines the branching tension of *Until Dawn* with the speed and lethality of *Hotline Miami*: story first, but the violent beats are playable.

## The game

- **Choices that stay with you.** Trust, corruption, inventory, relationships, and mission outcomes feed directly into the story and ending logic.
- **Combat where one mistake matters.** Both you and the infected die in one hit. Position, sound, timing, and escape matter more than health bars.
- **A world that reacts.** Gunfire raises alarms, kills leave permanent consequences, and the story remembers how you completed each mission.
- **Mobile-first action.** Twin-stick touch controls sit alongside keyboard and mouse controls for desktop play.
- **Seven endings.** Heroic, quiet, selfish, and terrible outcomes emerge from the state you carry through the story.

## Chapters

| Chapter | Setting | Story focus | Playable mission |
|---|---|---|---|
| **1 — The First Night** | Your apartment building | Get out alive and decide who comes with you | The Fire Escape / The Stairwell |
| **2 — The Gas Station** | Route 9 | Cross an unfamiliar group and learn the cost of making noise | Route 9 |
| **3 — Riverside** | A walled settlement in the forest | Face the people who claim to keep you safe and decide what survival means | Story-driven finale |

<table>
  <tr>
    <td width="33%" valign="top"><img src="assets/images/backgrounds/ch1_hallway_peephole.png" alt="Chapter 1 apartment hallway seen through a peephole" width="100%"><br><sub>Chapter 1 — The First Night</sub></td>
    <td width="33%" valign="top"><img src="assets/images/backgrounds/ch2_station_night.png" alt="Chapter 2 roadside interior atmosphere" width="100%"><br><sub>Chapter 2 — The Gas Station</sub></td>
    <td width="33%" valign="top"><img src="assets/images/backgrounds/ch3_riverside_night.png" alt="Chapter 3 moonlit forest atmosphere" width="100%"><br><sub>Chapter 3 — Riverside</sub></td>
  </tr>
</table>

## Play

### From source

1. Install [Godot 4.3 stable](https://godotengine.org/download/archive/4.3-stable/).
2. Clone the repository:

   ```bash
   git clone https://github.com/fworks-tech/deadhours-demo.git
   cd deadhours-demo
   ```

3. Open `project.godot` in Godot and press **F5**.
4. Choose **New Game** from the main menu.

The project uses the GL Compatibility renderer and includes Android, iOS, and Web export presets. Signing and store packaging are covered in the [Export Guide](docs/EXPORT_GUIDE.md).

### Controls

| Action | Desktop | Touch |
|---|---|---|
| Move | `WASD` / arrow keys | Left stick |
| Aim | Mouse | Right stick; release for target assist |
| Attack / shoot | Left click / `J` | **HIT / FIRE** button |
| Dash | `Space` / `Shift` | **DASH** button |
| Interact | `E` | **USE** button |
| Restart after death | `R` | On-screen restart |

One hit kills, both ways. Fists are silent, bats and knives make localized noise, and guns alert the room. For the complete combat and level reference, see [Top-Down Gameplay](docs/TOPDOWN_GAMEPLAY.md).

## Seven endings

Endings are earned through the story state you build: who you trust, how violent you become, what you learn, and what you refuse to do.

<details>
<summary><strong>Spoilers: ending list</strong></summary>

| Ending | Type | Path |
|---|---|---|
| `ending_hero` | Good | Hold the gate at Riverside or fight the horde outside |
| `ending_survivor` | Neutral | Evacuate through the north tunnel |
| `ending_martyr` | Good | Draw the horde away alone with low corruption |
| `ending_drifter` | Bad | Steal a vehicle and leave with high corruption |
| `ending_coward` | Bad | Hide inside Riverside during the attack |
| `ending_cure` | Good | Save Danny and release the experimental treatment |
| `ending_silence` | Neutral | Stay silent at Riverside and let the walls hold or fall without you |

</details>

## Project status

Dead Hours is in active demo development. The repository includes:

- 3 chapters, 51 checkpoints, 13 choice points, 41 choices, and 7 endings
- 3 playable top-down missions
- English and Brazilian Portuguese localization for the main story; NPC dialogue and mission UI localization are still in progress
- Painterly backgrounds, character portraits, painted zombie sheets, and synthesized audio
- Headless regression tests, story validation, a combat smoke test, and packed-export CI

**Store release is not yet cleared.** Signed builds, real-device QA, worst-case performance evidence, complete seven-ending playthroughs, store assets, privacy/age-rating work, and the release checklist remain required.

## Under the hood

The narrative is data-driven. Chapters, checkpoints, dialogue, choices, requirements, effects, and endings live in [`assets/data/story.json`](assets/data/story.json), not in GDScript. Background selection is also data-driven through [`assets/data/background_map.json`](assets/data/background_map.json).

### Validation

```bash
python tools/ci_checks.py
```

Run `tests/TestRunner.tscn` headless with Godot 4.3 for the full regression suite. The CI workflow also runs `tools/TopDownSmokeTest.tscn` and a packed export smoke check.

### Documentation

- [Game Overview](docs/GAME_OVERVIEW.md) — pitch, pillars, chapters, cast, and game loop
- [Story Authoring Guide](docs/STORY_AUTHORING_GUIDE.md) — write and validate story content
- [Top-Down Gameplay](docs/TOPDOWN_GAMEPLAY.md) — controls, missions, level format, art, and audio
- [Export Guide](docs/EXPORT_GUIDE.md) — Android, iOS, and Web export workflows
- [Device QA](docs/DEVICE_QA.md) — mobile playtest checklist
- [Release Readiness Spec](docs/RELEASE_READINESS_SPEC.md) — release gates and evidence requirements

## Contributing

1. Create an issue for the change.
2. Branch from `main` using `type/issue-N-description`.
3. Keep one concern per branch and use Conventional Commits.
4. Run the static checks and relevant Godot tests.
5. Open a PR with **What / Why / How to test** and wait for CI and review.

<details>
<summary><strong>Project map</strong></summary>

```text
.
├── project.godot                 # Godot configuration and autoloads
├── export_presets.cfg            # Android, iOS, and Web presets
├── autoload/                     # Game, story, flags, saves, audio, scenes, settings, backgrounds
├── scenes/                       # Core, narrative, gameplay, and UI scenes
├── scripts/                      # GDScript gameplay and UI controllers
├── assets/
│   ├── data/                     # story.json, background_map.json, levels, dialogues
│   ├── images/                   # backgrounds, portraits, sprites, textures
│   └── audio/                    # music, ambience, SFX, voice blips
├── tests/                        # Headless regression runner
├── tools/                        # Validators, smoke tests, asset and deploy tools
├── docs/                         # Game, engineering, art, QA, and release documentation
└── addons/story_validator/       # Editor-side story validation
```

</details>

## Credits

- **Game design, narrative, and development:** Fabio Ritzel Borges
- **Engine:** Godot 4.3

## License

Proprietary — all rights reserved.
