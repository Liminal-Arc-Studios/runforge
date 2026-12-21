class_name RFUpgradeEffect
extends RefCounted
## Base class for upgrades that change behavior rather than (or as well as) stats.
## Extend it, then assign your script to RFUpgradeDef.effect_script.
##
## run.context is whatever object your game passed to RunManager.start_run (for example the player).


## Called the first time the upgrade is taken.
func on_apply(_run: RFRunState, _upgrade: RFUpgradeDef) -> void:
	pass


## Called when an owned upgrade gains a stack (stacks is the new count, 2 or more).
func on_stack(_run: RFRunState, _upgrade: RFUpgradeDef, _stacks: int) -> void:
	pass


## Called when the upgrade is removed, and for every owned upgrade when a run ends.
func on_remove(_run: RFRunState, _upgrade: RFUpgradeDef) -> void:
	pass
