class_name RFUpgradeDrafter
extends RefCounted
## Builds level-up offers: filter, roll a rarity per slot, pick by weight, no repeats.

var pool: RFUpgradePool
var weight_modifiers: Array[RFDraftWeightModifier] = []
var pool_filters: Array[RFPoolFilter] = []


func _init(p_pool: RFUpgradePool = null) -> void:
	pool = p_pool


## True if the upgrade may be offered to this run right now.
func is_eligible(upgrade: RFUpgradeDef, run: RFRunState) -> bool:
	if upgrade == null:
		return false
	if run.is_banished(upgrade):
		return false
	if run.get_stacks(upgrade) >= upgrade.max_stacks:
		return false
	for req in upgrade.requires_all:
		if req and run.get_stacks(req) <= 0:
			return false
	if not upgrade.requires_tags.is_empty():
		var owned := run.get_owned_tags()
		for t in upgrade.requires_tags:
			if not owned.has(t):
				return false
	for ex in upgrade.excludes:
		if ex and run.get_stacks(ex) > 0:
			return false
	# Exclusions work both ways: an owned upgrade can exclude this one.
	for id in run.stacks:
		var owned_up := run.get_owned_def(id)
		if owned_up and owned_up.excludes.has(upgrade):
			return false
	for f in pool_filters:
		if not f.is_allowed(upgrade, run):
			return false
	return true


func get_candidates(run: RFRunState) -> Array[RFUpgradeDef]:
	var out: Array[RFUpgradeDef] = []
	if pool == null:
		return out
	for u in pool.upgrades:
		if is_eligible(u, run):
			out.append(u)
	return out


## Returns up to count upgrades (pool.choices_per_draft when count < 0).
## Empty slots are filled with pool.fallback_upgrade when one is set.
func draft(run: RFRunState, count: int = -1) -> Array[RFUpgradeDef]:
	var choices: Array[RFUpgradeDef] = []
	if pool == null:
		return choices
	if count < 0:
		count = pool.choices_per_draft
	var rng := run.rng
	var remaining := get_candidates(run)

	while choices.size() < count and not remaining.is_empty():
		# Group what is left by rarity tier.
		var groups := {}  # RFRarityDef (or null) -> Array[RFUpgradeDef]
		for u in remaining:
			var key: Variant = u.rarity
			if not groups.has(key):
				groups[key] = []
			groups[key].append(u)
		var tiers: Array = groups.keys()
		var tier_weights: Array[float] = []
		for r in tiers:
			tier_weights.append(_rarity_weight(r, run))
		var ti := weighted_index(tier_weights, rng)
		if ti < 0:
			break
		var group: Array = groups[tiers[ti]]
		var up_weights: Array[float] = []
		for u in group:
			up_weights.append(_upgrade_weight(u, run))
		var ui := weighted_index(up_weights, rng)
		if ui < 0:
			# Every upgrade in this tier has zero weight: drop the tier and try again.
			for u in group:
				remaining.erase(u)
			continue
		var picked: RFUpgradeDef = group[ui]
		choices.append(picked)
		remaining.erase(picked)

	if pool.fallback_upgrade:
		while choices.size() < count:
			choices.append(pool.fallback_upgrade)

	for m in weight_modifiers:
		m.on_draft_finished(choices, run)
	return choices


func _rarity_weight(rarity: RFRarityDef, run: RFRunState) -> float:
	var w := 1.0
	if rarity:
		w = rarity.weight_at_level(run.level)
	for m in weight_modifiers:
		w = m.modify_rarity_weight(rarity, w, run)
	return maxf(w, 0.0)


func _upgrade_weight(upgrade: RFUpgradeDef, run: RFRunState) -> float:
	var w := upgrade.base_weight
	for m in weight_modifiers:
		w = m.modify_upgrade_weight(upgrade, w, run)
	return maxf(w, 0.0)


## Picks an index with probability proportional to its weight. -1 if all weights are 0.
static func weighted_index(weights: Array[float], rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for w in weights:
		total += maxf(w, 0.0)
	if total <= 0.0:
		return -1
	var roll := rng.randf() * total
	var acc := 0.0
	for i in weights.size():
		acc += maxf(weights[i], 0.0)
		if roll < acc:
			return i
	# Floating point edge: return the last index with weight.
	for i in range(weights.size() - 1, -1, -1):
		if weights[i] > 0.0:
			return i
	return -1
