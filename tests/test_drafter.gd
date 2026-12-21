extends GutTest

const H = preload("res://tests/helpers.gd")


func _run(pool: RFUpgradePool, seed_value: int = 1) -> RFRunState:
	return RFRunState.new(pool, null, null, seed_value)


func test_no_duplicates_in_one_draft() -> void:
	var ups := []
	for i in 6:
		ups.append(H.upgrade(StringName("u%d" % i)))
	var pool := H.pool(ups)
	var d := RFUpgradeDrafter.new(pool)
	var run := _run(pool)
	for i in 200:
		var c := d.draft(run, 3)
		assert_eq(c.size(), 3)
		var ids := {}
		for u in c:
			ids[u.id] = true
		assert_eq(ids.size(), 3, "draft had a duplicate")


func test_rarity_odds_match_weights() -> void:
	var common := H.rarity(&"common", 75)
	var rare := H.rarity(&"rare", 25)
	var pool := H.pool([H.upgrade(&"c1", common), H.upgrade(&"r1", rare)], [common, rare])
	var d := RFUpgradeDrafter.new(pool)
	var run := _run(pool, 42)
	var rare_count := 0
	var n := 10000
	for i in n:
		if d.draft(run, 1)[0].rarity == rare:
			rare_count += 1
	assert_almost_eq(float(rare_count) / n, 0.25, 0.02)


func test_upgrade_weight_within_rarity() -> void:
	var common := H.rarity(&"common", 1)
	var heavy := H.upgrade(&"heavy", common, 3.0)
	var light := H.upgrade(&"light", common, 1.0)
	var pool := H.pool([heavy, light], [common])
	var d := RFUpgradeDrafter.new(pool)
	var run := _run(pool, 7)
	var heavy_count := 0
	var n := 10000
	for i in n:
		if d.draft(run, 1)[0] == heavy:
			heavy_count += 1
	assert_almost_eq(float(heavy_count) / n, 0.75, 0.02)


func test_seed_is_deterministic() -> void:
	var ups := []
	for i in 10:
		ups.append(H.upgrade(StringName("u%d" % i)))
	var pool := H.pool(ups)
	var d := RFUpgradeDrafter.new(pool)
	var a := d.draft(_run(pool, 123), 3)
	var b := d.draft(_run(pool, 123), 3)
	assert_eq(a, b)


func test_max_stacks_excluded() -> void:
	var u := H.upgrade(&"once", null, 1.0, 1)
	var other := H.upgrade(&"other")
	var pool := H.pool([u, other])
	var run := _run(pool)
	run.apply_upgrade(u)
	var d := RFUpgradeDrafter.new(pool)
	assert_false(d.is_eligible(u, run))
	assert_eq(d.get_candidates(run), [other] as Array[RFUpgradeDef])


func test_requires_all_and_tags() -> void:
	var base := H.upgrade(&"orb")
	base.tags = [&"orbital"] as Array[StringName]
	var needs_orb := H.upgrade(&"orb_plus")
	needs_orb.requires_all = [base] as Array[RFUpgradeDef]
	var needs_tag := H.upgrade(&"orbit_speed")
	needs_tag.requires_tags = [&"orbital"] as Array[StringName]
	var pool := H.pool([base, needs_orb, needs_tag])
	var run := _run(pool)
	var d := RFUpgradeDrafter.new(pool)
	assert_false(d.is_eligible(needs_orb, run))
	assert_false(d.is_eligible(needs_tag, run))
	run.apply_upgrade(base)
	assert_true(d.is_eligible(needs_orb, run))
	assert_true(d.is_eligible(needs_tag, run))


func test_excludes_both_ways() -> void:
	var fire := H.upgrade(&"fire")
	var ice := H.upgrade(&"ice")
	fire.excludes = [ice] as Array[RFUpgradeDef]
	var pool := H.pool([fire, ice])
	var d := RFUpgradeDrafter.new(pool)
	var run_a := _run(pool)
	run_a.apply_upgrade(ice)
	assert_false(d.is_eligible(fire, run_a), "owned ice blocks fire")
	var run_b := _run(pool)
	run_b.apply_upgrade(fire)
	assert_false(d.is_eligible(ice, run_b), "owned fire blocks ice")


func test_fallback_fills_empty_slots() -> void:
	var only := H.upgrade(&"only")
	var gold := H.upgrade(&"gold", null, 1.0, 999)
	var pool := H.pool([only])
	pool.fallback_upgrade = gold
	var d := RFUpgradeDrafter.new(pool)
	var c := d.draft(_run(pool), 3)
	assert_eq(c.size(), 3)
	assert_eq(c[0], only)
	assert_eq(c[1], gold)
	assert_eq(c[2], gold)


func test_banished_not_offered() -> void:
	var a := H.upgrade(&"a")
	var pool := H.pool([a, H.upgrade(&"b")])
	var run := _run(pool)
	run.banish(a)
	assert_false(RFUpgradeDrafter.new(pool).is_eligible(a, run))


class OnlyIdFilter extends RFPoolFilter:
	var allowed: StringName
	func is_allowed(u: RFUpgradeDef, _run: RFRunState) -> bool:
		return u.id == allowed


class DoubleRare extends RFDraftWeightModifier:
	func modify_rarity_weight(r: RFRarityDef, w: float, _run: RFRunState) -> float:
		return w * 3.0 if r and r.id == &"rare" else w


func test_extension_points() -> void:
	var common := H.rarity(&"common", 75)
	var rare := H.rarity(&"rare", 25)
	var pool := H.pool([H.upgrade(&"c1", common), H.upgrade(&"r1", rare)], [common, rare])
	var d := RFUpgradeDrafter.new(pool)
	d.weight_modifiers.append(DoubleRare.new())
	var run := _run(pool, 9)
	var rare_count := 0
	for i in 10000:
		if d.draft(run, 1)[0].rarity == rare:
			rare_count += 1
	# 75 vs 75 after tripling rare.
	assert_almost_eq(rare_count / 10000.0, 0.5, 0.02)
	var f := OnlyIdFilter.new()
	f.allowed = &"c1"
	d.pool_filters.append(f)
	assert_eq(d.get_candidates(run).size(), 1)


func test_weight_growth_per_level() -> void:
	var r := H.rarity(&"rare", 10)
	r.weight_growth_per_level = 0.1
	assert_almost_eq(r.weight_at_level(1), 10.0, 0.001)
	assert_almost_eq(r.weight_at_level(11), 20.0, 0.001)
