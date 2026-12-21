# RunForge

![RunForge level-up screen](media/screenshot_levelup.png)

Level-up upgrades, rarity and weighted drafts, stat modifiers, run state and saves for **Godot 4.6+** roguelikes and survivor-likes. Pure GDScript, MIT licensed.

You describe upgrades as Resources in the Inspector. RunForge decides what to offer, applies the stats, tracks the run, and saves it.

## Features

- **Upgrades as Resources** (`RFUpgradeDef`): rarity, weight, tags, max stacks, prerequisites, tag requirements, mutual exclusions.
- **Rarity tiers** (`RFRarityDef`) with per-level weight growth, so rare picks get likelier as a run goes on.
- **Seeded, weighted drafter**: rolls a rarity per slot, then an upgrade within it, never the same one twice in an offer, with a fallback upgrade when the pool runs dry.
- **Stat modifiers**: flat, percent, multiply and override, stacked per upgrade, with min and max clamps (`RFStatBlock`).
- **Mechanic upgrades**: attach an `RFUpgradeEffect` script for anything that is more than a number.
- **RunManager autoload**: XP curve, several level-ups in a row, rerolls, run start and end signals.
- **Saves**: versioned JSON, written safely, split into sections any system can register. Mid-run saves resume with the same upcoming drafts.
- **Drop-in level-up screen** (`RFLevelUpPanel`) and a small playable demo.

## Install

1. Copy `addons/runforge` into your project (or install it from the Asset Library).
2. **Project → Project Settings → Plugins**, enable **RunForge**. This adds the `RunManager` autoload.

## Quick start

1. Create an `RFStatSchema` with your stats, for example `max_hp = 100`, `move_speed = 200`.
2. Create some `RFRarityDef`s and an `RFRarityTable` that lists them.
3. Create `RFUpgradeDef`s and add them to an `RFUpgradePool`.
4. Start a run and feed it XP:

```gdscript
const POOL := preload("res://data/pool.tres")
const SCHEMA := preload("res://data/stats.tres")

func _ready() -> void:
	var run := RunManager.start_run(POOL, SCHEMA)
	run.stats.stat_changed.connect(_on_stat_changed)

func _on_enemy_died() -> void:
	RunManager.add_xp(1)

func _physics_process(delta: float) -> void:
	velocity = input_dir * RunManager.run.stats.get_value(&"move_speed")
```

5. Add an `RFLevelUpPanel` under a `CanvasLayer`, or build your own UI on `RunManager.level_up(level, choices)` and call `RunManager.choose(upgrade)`.
6. When the player dies, call `RunManager.end_run({"kills": kills})`.

## How a draft is picked

1. Drop upgrades that are maxed, banished, missing a requirement, or excluded by something owned. Run any `RFPoolFilter`s.
2. For each slot, roll a rarity tier among tiers that still have candidates (weights from the rarity table, adjusted by any `RFDraftWeightModifier`s).
3. Pick an upgrade in that tier by `base_weight`.
4. Remove it so an offer never repeats, and fill any empty slots with the pool's `fallback_upgrade`.

All randomness uses the run's seeded `RandomNumberGenerator`.

## Stats

```
final = clamp((base + sum of FLAT) * (1 + sum of PERCENT_ADD) * product of MULTIPLY)
```

An `OVERRIDE` modifier replaces the result. With N stacks, FLAT and PERCENT_ADD count N times and MULTIPLY is raised to the Nth power.

## Saving

```gdscript
RunManager.save_service.register_section(&"game", func(): return {"gold": gold}, func(d): gold = d.gold)
RunManager.save_service.save()

# Later:
RunManager.save_service.load()
if RunManager.has_saved_run():
	RunManager.resume_run(POOL, SCHEMA, XP_CURVE, self)
```

Upgrades are saved by `id`, so moving or renaming `.tres` files does not break saves. Bump `save_service.version` and override `migrate()` when your data changes shape.

## Extending

- `RFDraftWeightModifier`: change rarity or upgrade weights (luck, pity, character bonuses).
- `RFPoolFilter`: hide upgrades (unlock systems, character-specific pools).
- `RFUpgradeEffect`: run code when an upgrade is taken, stacked or removed. `run.context` is whatever you passed to `start_run`.

## Demo

Open the project and press Play. Move with WASD or arrows; you shoot automatically. Data lives in `demo/data/`, and `tools/generate_demo_data.gd` rebuilds it.

## Tests

Tests use [GUT](https://github.com/bitwes/Gut) 9.6.1, included under `addons/gut` (not part of the plugin download).

```
godot --headless --import
godot --headless -s addons/gut/gut_cmdln.gd
```

## RunForge Pro

A paid add-on adds meta progression (currencies and an unlock tree), synergies and evolutions, luck and pity, banish and skip, save slots with migrations, editor tools (upgrade browser and drop-rate simulator) and a full demo. Details coming soon.

## License

MIT. See [LICENSE](LICENSE).
