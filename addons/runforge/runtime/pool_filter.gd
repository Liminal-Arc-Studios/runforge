class_name RFPoolFilter
extends RefCounted
## Extension point: hides upgrades from drafts (for example ones not yet unlocked).
## Add instances to RFUpgradeDrafter.pool_filters.


func is_allowed(_upgrade: RFUpgradeDef, _run: RFRunState) -> bool:
	return true
