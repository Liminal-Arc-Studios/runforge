# RunForge

![RunForge level-up screen](https://raw.githubusercontent.com/Liminal-Arc-Studios/runforge/main/media/screenshot_levelup.png)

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

1. Download this repo (**Code → Download ZIP**) or the free download on the [itch.io page](https://liminalarc.itch.io/runforge-pro), and copy `addons/runforge` into your project.
2. **Project → Project Settings → Plugins**, enable **RunForge**. This adds the `RunManager` autoload.

## Quick start

1. Create an `RFStatSchema` with your stats, for example `max_hp = 100`, `move_speed = 200`.
2. Create some `RFRarityDef`s and an `RFRarityTable` that lists them.
3. Create `RFUpgradeDef`s and add them to an `RFUpgradePool`. Set the pool's `rarity_table`.
4. Create an `RFXpCurve`. Without one, the first level takes 100 XP.
5. Start a run and feed it XP:

```gdscript
extends CharacterBody2D

const POOL := preload("res://data/pool.tres")
const SCHEMA := preload("res://data/stats.tres")
const XP_CURVE := preload("res://data/xp_curve.tres")

func _ready() -> void:
	# -1 picks a random seed. The last argument is handed to upgrade effects as run.context.
	var run := RunManager.start_run(POOL, SCHEMA, XP_CURVE, -1, self)
	run.stats.stat_changed.connect(_on_stat_changed)

func _on_stat_changed(stat: StringName, old_value: float, new_value: float) -> void:
	print("%s: %s -> %s" % [stat, old_value, new_value])

func _on_enemy_died() -> void:
	RunManager.add_xp(1)

func _physics_process(_delta: float) -> void:
	if not RunManager.is_running():
		return  # RunManager.run is null once the run has ended.
	var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	velocity = input_dir * RunManager.run.stats.get_value(&"move_speed")
	move_and_slide()
```

6. Add an `RFLevelUpPanel` under a `CanvasLayer`, or build your own UI on `RunManager.level_up(level, choices)` and call `RunManager.choose(upgrade)`.
7. When the player dies, call `RunManager.end_run({"kills": kills})`. The `run_ended` signal passes that dictionary on with the level, seed and upgrades added.

Also useful:

- `RunManager.rerolls_per_run`: rerolls granted at the start of each run (1 by default).
- `RunManager.grant(upgrade)`: give an upgrade outside a level-up, for chests, shops or starting kits.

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

An `OVERRIDE` modifier replaces the result before the clamp. With N stacks, FLAT and PERCENT_ADD count N times and MULTIPLY is raised to the Nth power.

## Saving

```gdscript
RunManager.save_service.register_section(&"game", func(): return {"gold": gold}, func(d): gold = int(d.gold))
RunManager.save_service.save()

# Save and quit in the middle of a run. This does not count as the run ending:
RunManager.suspend_run()

# Later:
RunManager.save_service.load()
if RunManager.has_saved_run():
	RunManager.resume_run(POOL, SCHEMA, XP_CURVE, self)
```

The game also saves when a run ends, unless you set `RunManager.autosave_on_run_end = false`. Saves go to `user://runforge_save.json`; change `save_service.path` to move them.

Upgrades are saved by `id`, so moving or renaming `.tres` files does not break saves.

When your data changes shape, extend `RFSaveService`, set a higher `version`, and override `migrate()`. Swap your service in at boot, before loading, and register the run section on it so mid-run saves keep working:

```gdscript
var saves := MySaveService.new()
saves.register_section(RFRunManager.SAVE_SECTION, RunManager._save_run, RunManager._load_run)
RunManager.save_service = saves
```

## Extending

- `RFDraftWeightModifier`: change rarity or upgrade weights (luck, pity, character bonuses). Add instances to `RunManager.drafter.weight_modifiers`.
- `RFPoolFilter`: hide upgrades (unlock systems, character-specific pools). Add instances to `RunManager.drafter.pool_filters`.
- `RFUpgradeEffect`: run code when an upgrade is taken, stacked or removed. `run.context` is whatever you passed to `start_run`.

## Demo

Open the project and press Play. Move with WASD or arrows; you shoot automatically, and R starts a new run after you die. Data lives in `demo/data/`, and `tools/generate_demo_data.gd` rebuilds it.

## Tests

The downloads leave the tests out, so clone the [GitHub repo](https://github.com/Liminal-Arc-Studios/runforge) to run them. They use [GUT](https://github.com/bitwes/Gut) 9.6.1, included under `addons/gut`.

```
godot --headless --import
godot --headless -s addons/gut/gut_cmdln.gd
```

## RunForge Pro

[RunForge Pro](https://liminalarc.itch.io/runforge-pro) is a paid add-on ($9.99 on itch.io) that builds on this core. It adds:

- Meta progression: currencies, a permanent unlock tree and playable characters
- Synergies and evolutions
- Luck, a pity timer, Banish and Skip
- Save slots with backups, optional encryption and migrations
- Drop-in meta shop and character select screens
- An editor dock with an upgrade browser and a drop-rate simulator
- A full demo with a title screen, save slots and a shop

## License

MIT. See [LICENSE](LICENSE).
