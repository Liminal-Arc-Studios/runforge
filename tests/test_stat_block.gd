extends GutTest

const H = preload("res://tests/helpers.gd")


func test_formula_order() -> void:
	var sb := RFStatBlock.new(H.schema({"damage": 10}))
	sb.add_modifier(&"a", RFStatModifier.create(&"damage", RFStatModifier.Op.FLAT, 5))
	sb.add_modifier(&"b", RFStatModifier.create(&"damage", RFStatModifier.Op.PERCENT_ADD, 0.5))
	sb.add_modifier(&"c", RFStatModifier.create(&"damage", RFStatModifier.Op.PERCENT_ADD, 0.5))
	sb.add_modifier(&"d", RFStatModifier.create(&"damage", RFStatModifier.Op.MULTIPLY, 2.0))
	# (10 + 5) * (1 + 1.0) * 2 = 60
	assert_almost_eq(sb.get_value(&"damage"), 60.0, 0.001)


func test_scale_stacks_modifiers() -> void:
	var sb := RFStatBlock.new(H.schema({"speed": 100}))
	sb.set_source(&"up", [RFStatModifier.create(&"speed", RFStatModifier.Op.PERCENT_ADD, 0.1)], 3.0)
	assert_almost_eq(sb.get_value(&"speed"), 130.0, 0.001)
	sb.set_source(&"up", [RFStatModifier.create(&"speed", RFStatModifier.Op.MULTIPLY, 2.0)], 3.0)
	assert_almost_eq(sb.get_value(&"speed"), 800.0, 0.001)


func test_override_and_clamp() -> void:
	var s := H.schema({"crit": 0.05})
	s.max_values[&"crit"] = 1.0
	var sb := RFStatBlock.new(s)
	sb.add_modifier(&"a", RFStatModifier.create(&"crit", RFStatModifier.Op.FLAT, 5.0))
	assert_almost_eq(sb.get_value(&"crit"), 1.0, 0.001)
	sb.add_modifier(&"b", RFStatModifier.create(&"crit", RFStatModifier.Op.OVERRIDE, 0.25))
	assert_almost_eq(sb.get_value(&"crit"), 0.25, 0.001)


func test_remove_source_and_signal() -> void:
	var sb := RFStatBlock.new(H.schema({"hp": 100}))
	watch_signals(sb)
	sb.add_modifier(&"meta", RFStatModifier.create(&"hp", RFStatModifier.Op.FLAT, 20))
	assert_signal_emitted_with_parameters(sb, "stat_changed", [&"hp", 100.0, 120.0])
	sb.remove_source(&"meta")
	assert_almost_eq(sb.get_value(&"hp"), 100.0, 0.001)
	assert_signal_emit_count(sb, "stat_changed", 2)


func test_unknown_stat_is_zero() -> void:
	var sb := RFStatBlock.new()
	assert_eq(sb.get_value(&"nope"), 0.0)
