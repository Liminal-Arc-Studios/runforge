extends GutTest

const H = preload("res://tests/helpers.gd")


func test_xp_curve_and_multi_level() -> void:
	var run := RFRunState.new(H.pool([]), null, null, 1)
	# Default curve: 100 * 1^1.3 = 100 to reach level 2, 100 * 2^1.3 = 246 to reach 3.
	assert_eq(run.xp_to_next(), 100)
	var gained := run.add_xp(100 + 246 + 10)
	assert_eq(gained, 2)
	assert_eq(run.level, 3)
	assert_eq(run.xp, 10)


func test_max_level_caps() -> void:
	var curve := RFXpCurve.new()
	curve.max_level = 2
	var run := RFRunState.new(H.pool([]), null, curve, 1)
	run.add_xp(100000)
	assert_eq(run.level, 2)
	assert_eq(run.add_xp(1000), 0)


func test_apply_upgrade_stacks_modifiers() -> void:
	var u := H.upgrade(&"swift", null, 1.0, 5)
	u.modifiers = [RFStatModifier.create(&"speed", RFStatModifier.Op.PERCENT_ADD, 0.1)] as Array[RFStatModifier]
	var run := RFRunState.new(H.pool([u]), H.schema({"speed": 200}), null, 1)
	run.apply_upgrade(u)
	run.apply_upgrade(u)
	assert_eq(run.get_stacks(u), 2)
	assert_almost_eq(run.stats.get_value(&"speed"), 240.0, 0.001)
	run.remove_upgrade(u)
	assert_almost_eq(run.stats.get_value(&"speed"), 200.0, 0.001)


class CountingEffect extends RFUpgradeEffect:
	static var log: Array = []
	func on_apply(_r: RFRunState, u: RFUpgradeDef) -> void:
		log.append("apply:%s" % u.id)
	func on_stack(_r: RFRunState, u: RFUpgradeDef, n: int) -> void:
		log.append("stack:%s:%d" % [u.id, n])
	func on_remove(_r: RFRunState, u: RFUpgradeDef) -> void:
		log.append("remove:%s" % u.id)


func test_effect_callbacks() -> void:
	CountingEffect.log.clear()
	var u := H.upgrade(&"orbit", null, 1.0, 3)
	u.effect_script = CountingEffect
	var run := RFRunState.new(H.pool([u]), null, null, 1)
	run.apply_upgrade(u)
	run.apply_upgrade(u)
	run.dispose()
	assert_eq(CountingEffect.log, ["apply:orbit", "stack:orbit:2", "remove:orbit"])


func test_dict_round_trip_keeps_rng() -> void:
	var a := H.upgrade(&"a", null, 1.0, 3)
	var b := H.upgrade(&"b")
	var pool := H.pool([a, b, H.upgrade(&"c"), H.upgrade(&"d")])
	var run := RFRunState.new(pool, null, null, 555)
	run.add_xp(150)
	run.apply_upgrade(a)
	run.apply_upgrade(a)
	run.banish(b)
	run.custom = {"gold": 12}
	var data := JSON.parse_string(JSON.stringify(run.to_dict())) as Dictionary
	var restored := RFRunState.new(pool, null, null, 0)
	restored.load_dict(data)
	assert_eq(restored.level, run.level)
	assert_eq(restored.xp, run.xp)
	assert_eq(restored.get_stacks(a), 2)
	assert_true(restored.is_banished(b))
	assert_eq(int(restored.custom["gold"]), 12)
	var d := RFUpgradeDrafter.new(pool)
	assert_eq(d.draft(restored, 2), d.draft(run, 2), "same upcoming draft after reload")
