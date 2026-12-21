class_name RFDraftWeightModifier
extends RefCounted
## Extension point: adjusts draft odds. Add instances to RFUpgradeDrafter.weight_modifiers.
## Override only what you need; the defaults change nothing.


## Weight of rolling a rarity tier for one slot.
func modify_rarity_weight(_rarity: RFRarityDef, weight: float, _run: RFRunState) -> float:
	return weight


## Weight of one upgrade within its tier.
func modify_upgrade_weight(_upgrade: RFUpgradeDef, weight: float, _run: RFRunState) -> float:
	return weight


## Called once per finished draft with the offered upgrades.
func on_draft_finished(_choices: Array[RFUpgradeDef], _run: RFRunState) -> void:
	pass
