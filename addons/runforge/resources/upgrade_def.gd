class_name RFUpgradeDef
extends Resource
## One upgrade a player can be offered on level-up.

## Stable id used in saves. Never change it after release.
@export var id: StringName
@export var display_name: String
## Supports {stacks}, {next_stacks} and {mods} (the modifier list at the next stack).
@export_multiline var description: String
@export var icon: Texture2D
@export var rarity: RFRarityDef
## Relative chance of this upgrade within its rarity tier.
@export var base_weight: float = 1.0
@export var tags: Array[StringName] = []
@export var max_stacks: int = 1

@export_group("Requirements")
## Every upgrade listed here must be owned before this one can be offered.
@export var requires_all: Array[RFUpgradeDef] = []
## At least one owned upgrade must carry each tag listed here.
@export var requires_tags: Array[StringName] = []
## If any of these is owned, this upgrade is never offered (and vice versa).
@export var excludes: Array[RFUpgradeDef] = []

@export_group("Effects")
@export var modifiers: Array[RFStatModifier] = []
## Optional RFUpgradeEffect subclass for mechanic-changing upgrades.
@export var effect_script: Script


func get_description(current_stacks: int = 0) -> String:
	var next := current_stacks + 1
	var mods: PackedStringArray = []
	for m in modifiers:
		if m:
			mods.append(m.describe(next))
	return description.format({
		"stacks": current_stacks,
		"next_stacks": next,
		"mods": ", ".join(mods),
	})


func create_effect() -> RFUpgradeEffect:
	if effect_script == null:
		return null
	var e: Variant = effect_script.new()
	if e is RFUpgradeEffect:
		return e
	push_warning("RunForge: effect_script on '%s' does not extend RFUpgradeEffect" % id)
	return null
