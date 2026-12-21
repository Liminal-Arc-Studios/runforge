class_name RFRarityTable
extends Resource
## The rarity tiers a pool rolls between.

@export var rarities: Array[RFRarityDef] = []


func get_by_id(rarity_id: StringName) -> RFRarityDef:
	for r in rarities:
		if r and r.id == rarity_id:
			return r
	return null


func has_rarity(rarity: RFRarityDef) -> bool:
	return rarity != null and rarities.has(rarity)
