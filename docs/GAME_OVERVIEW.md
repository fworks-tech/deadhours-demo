# Dead Hours — Game Overview

> **At 3:47 AM, the city went quiet. You didn't.**

## Premise

Dead Hours is a single-player narrative survival game that moves between painterly, choice-driven scenes and playable top-down combat. The zombie outbreak begins in your apartment building, pulls you through a roadside gas station, and ends at Riverside, a walled settlement that may be the last safe place left.

The first night is only the beginning. The consequences are not.

## Design pillars

### 1. The story remembers

Trust, corruption, inventory, relationships, and mission results are persistent story state. A choice can close a route, open an ending, change how a character treats you, or make a later conversation impossible.

The game does not present morality as a score bar. It presents it through people, doors, alarms, and the cost of getting out alive.

### 2. Violence is fast and consequential

Top-down missions use one-hit kills for both the player and enemies. There are no health bars to hide behind. Dash, positioning, sound, and the decision to use a gun are the core survival verbs.

Fists are silent, bats and knives make localized noise, and gunfire alerts the floor. Every kill can raise corruption and change the story that follows.

### 3. Mobile first, desktop friendly

Touch controls use two floating sticks and dedicated attack, dash, and interact buttons. Keyboard and mouse support mirrors the same actions for development and desktop play.

Missions are designed as short, restartable bursts inside a larger narrative session.

## Core loop

1. **Explore and listen.** Read the room, find supplies, and decide who to trust.
2. **Choose.** Dialogue and story choices apply flags immediately and shape later options.
3. **Fight or avoid.** Enter short top-down missions where noise, route, and weapon choice matter.
4. **Return to the story.** Mission results feed back into the checkpoint graph.
5. **Reach the end.** The final state determines which of seven endings you earn.

## Chapters

### Chapter 1 — The First Night

**Location:** your apartment building  
**Goal:** get outside alive  
**Pressure:** the hallway is no longer safe, and not every voice outside the door deserves your trust

Playable routes:

- **The Fire Escape** — descend the building through rusted metal and close quarters
- **The Stairwell** — an alternative descent where raising the alarm changes your reputation

### Chapter 2 — The Gas Station

**Location:** Route 9  
**Goal:** reach the back office and learn what happened to the people who came before you  
**Pressure:** strangers control the building, and a single shot can turn negotiation into a fight

Playable mission:

- **Route 9** — sneak into the back office; alarms can make Garcia hostile

### Chapter 3 — Riverside

**Location:** a walled settlement in the forest  
**Goal:** decide whether safety is worth the price Riverside asks  
**Pressure:** the people in charge have their own definition of who gets to survive

Weeks pass inside Riverside before a radio message announces an approaching convoy. The chapter brings the accumulated trust, corruption, alliances, and mission outcomes into the final choice web.

## Cast

| Character | Role in the night |
|---|---|
| **Elena** | A survivor trapped in the building with you |
| **Danny** | A bitten survivor whose fate may shape the search for a cure |
| **Garcia** | A guarded leader at Route 9 who treats every unexpected movement as a threat |
| **Dr. Chen** | The medical authority screening arrivals at Riverside |
| **Priya** | A Riverside insider who understands how power works inside the walls |
| **Marcus** | A voice from the hallway asking to be let in |

## Combat language

- **One hit kills.** The player and infected share the same lethality.
- **Dash is defense.** There is no block; escape is movement.
- **Sound is a story system.** Fists stay quiet, bats and knives emit localized noise, and guns trigger alarms and hostility.
- **Death leaves evidence.** Blood, scorch, bodies, and mission flags persist for the encounter.
- **Restart is cheap.** Missions are short enough to learn through failure.

Desktop controls use WASD, mouse aim, left click, Space/Shift, and E. Touch controls use left/right sticks plus HIT/FIRE, DASH, and USE buttons; releasing the aim stick enables nearest-target assist. The full reference lives in [Top-Down Gameplay](TOPDOWN_GAMEPLAY.md).

## Choice and consequence

The narrative engine tracks state through flags rather than scripted branches. Important systems include:

- `trust_*` — relationship scores that unlock or close cooperative options
- `corruption_level` — the moral weight of violent and selfish actions
- `has_*` — inventory and story items
- `met_*` — characters encountered
- mission result flags — completion, kills, alarms, and elapsed time
- ending unlocks — kept across saves and across runs in one session; after an application restart, they return only when loading a save that contains them

Dialogue requirements and story choices use the same eligibility engine, so an operator such as `{ "trust_garcia": { ">=": 2 } }` behaves consistently everywhere.

## Endings and replayability

Seven endings span good, neutral, and bad outcomes. They are not chosen from a menu; they emerge from the final story state.

Replay value comes from:

- different companions and alliances
- quiet versus loud mission routes
- trust and corruption trade-offs
- optional knowledge and item discovery
- the moral cost of surviving

Ending details are kept behind spoilers in the main README.

## Presentation

The game contrasts two visual modes:

- **Narrative scenes:** painterly backgrounds, character portraits, restrained UI, and typewriter dialogue
- **Playable missions:** neon-noir top-down spaces, painted zombie sheets, Elena's baked player sheet, procedural NPC figures, particles, decals, and camera shake

Audio combines synthesized chapter music, environmental beds, weapon and impact effects, alarms, and speaker-specific voice blips. The main story includes English and Brazilian Portuguese localization; NPC dialogue and mission UI localization are still in progress.

## Current status

The story graph, save/load flow, mission integration, dialogue eligibility, and core regression suite are implemented and covered by automated checks.

The project is not yet store-release ready. Signed builds, device QA, performance evidence, full playthroughs of all seven endings, store assets, privacy/age-rating work, and release automation remain open release gates.
