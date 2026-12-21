class_name RFRarityDef
extends Resource
## A rarity tier such as Common, Rare or Legendary.

@export var id: StringName
@export var display_name: String
@export var color: Color = Color.WHITE
## Relative chance of rolling this tier for a draft slot.
@export var weight: float = 1.0
## Added to the weight each level after the first, as a fraction of weight.
## 0.05 means +5% of weight per level, so rare tiers can become likelier as a run goes on.
@export var weight_growth_per_level: float = 0.0
## Lower sorts first (Common 0, Legendary 3). Used by UIs and luck modifiers.
@export var sort_order: int = 0


func weight_at_level(level: int) -> float:
	return maxf(0.0, weight * (1.0 + weight_growth_per_level * maxi(level - 1, 0)))
