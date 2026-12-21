extends RFUpgradeEffect
## Mechanic upgrade example: each stack adds a blade that circles the player.
## run.context is the demo arena, which knows how to spawn and clear blades.


func on_apply(run: RFRunState, _upgrade: RFUpgradeDef) -> void:
	run.context.add_orbiter()


func on_stack(run: RFRunState, _upgrade: RFUpgradeDef, _stacks: int) -> void:
	run.context.add_orbiter()


func on_remove(run: RFRunState, _upgrade: RFUpgradeDef) -> void:
	if is_instance_valid(run.context):
		run.context.clear_orbiters()
