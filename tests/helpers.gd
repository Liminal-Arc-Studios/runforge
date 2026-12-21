class_name RFTestHelpers
extends RefCounted
## Builders shared by the tests.


static func rarity(id: StringName, weight: float, order: int = 0) -> RFRarityDef:
	var r := RFRarityDef.new()
	r.id = id
	r.display_name = String(id).capitalize()
	r.weight = weight
	r.sort_order = order
	return r


static func upgrade(id: StringName, r: RFRarityDef = null, weight: float = 1.0, max_stacks: int = 1) -> RFUpgradeDef:
	var u := RFUpgradeDef.new()
	u.id = id
	u.display_name = String(id).capitalize()
	u.rarity = r
	u.base_weight = weight
	u.max_stacks = max_stacks
	return u


static func pool(upgrades: Array, rarities: Array = []) -> RFUpgradePool:
	var p := RFUpgradePool.new()
	for u in upgrades:
		p.upgrades.append(u)
	if not rarities.is_empty():
		p.rarity_table = RFRarityTable.new()
		for r in rarities:
			p.rarity_table.rarities.append(r)
	return p


static func schema(values: Dictionary) -> RFStatSchema:
	var s := RFStatSchema.new()
	for k in values:
		s.base_values[StringName(k)] = float(values[k])
	return s
