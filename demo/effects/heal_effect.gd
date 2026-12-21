extends RFUpgradeEffect
## Fallback example: heals instead of granting a permanent bonus.


func on_apply(run: RFRunState, _upgrade: RFUpgradeDef) -> void:
	run.context.heal(30)


func on_stack(run: RFRunState, _upgrade: RFUpgradeDef, _stacks: int) -> void:
	run.context.heal(30)
