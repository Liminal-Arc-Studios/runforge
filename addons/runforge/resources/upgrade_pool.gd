class_name RFUpgradePool
extends Resource
## Everything that can be offered in a run.

@export var upgrades: Array[RFUpgradeDef] = []
@export var rarity_table: RFRarityTable
@export var choices_per_draft: int = 3
## Offered to fill empty slots when nothing else is eligible (for example "+25 gold").
## It may appear in several slots of one offer and ignores max_stacks.
@export var fallback_upgrade: RFUpgradeDef


func find_by_id(upgrade_id: StringName) -> RFUpgradeDef:
	for u in upgrades:
		if u and u.id == upgrade_id:
			return u
	if fallback_upgrade and fallback_upgrade.id == upgrade_id:
		return fallback_upgrade
	return null


## Returns problems such as duplicate or empty ids. Empty means the pool is valid.
func validate() -> PackedStringArray:
	var problems: PackedStringArray = []
	var seen := {}
	for i in upgrades.size():
		var u := upgrades[i]
		if u == null:
			problems.append("upgrades[%d] is empty" % i)
			continue
		if u.id == &"":
			problems.append("upgrades[%d] (%s) has no id" % [i, u.display_name])
		elif seen.has(u.id):
			problems.append("duplicate id '%s'" % u.id)
		seen[u.id] = true
		if u.max_stacks < 1:
			problems.append("'%s' has max_stacks < 1" % u.id)
		if rarity_table and u.rarity and not rarity_table.has_rarity(u.rarity):
			problems.append("'%s' uses a rarity that is not in the rarity table" % u.id)
	return problems
