extends SceneTree
## Regenerates the demo's .tres files. Run from the project folder:
##   godot --headless -s tools/generate_demo_data.gd

const DIR := "res://demo/data/"
const F := RFStatModifier.Op.FLAT
const P := RFStatModifier.Op.PERCENT_ADD
const M := RFStatModifier.Op.MULTIPLY


func _init() -> void:
	var common := _rarity(&"common", "Common", Color("#c8c8c8"), 60, 0.0, 0)
	var uncommon := _rarity(&"uncommon", "Uncommon", Color("#5fd35f"), 25, 0.02, 1)
	var rare := _rarity(&"rare", "Rare", Color("#4fa3ff"), 12, 0.05, 2)
	var legendary := _rarity(&"legendary", "Legendary", Color("#ffb21f"), 3, 0.10, 3)
	var table := RFRarityTable.new()
	table.rarities = [common, uncommon, rare, legendary] as Array[RFRarityDef]
	_save(table, "rarity_table.tres")

	var schema := RFStatSchema.new()
	schema.base_values = {
		&"max_hp": 100.0, &"move_speed": 220.0, &"damage": 10.0, &"fire_rate": 2.0,
		&"projectile_speed": 520.0, &"projectile_count": 1.0, &"pickup_radius": 70.0,
		&"regen": 0.0, &"orbit_speed": 3.0,
	}
	schema.min_values = {&"max_hp": 1.0, &"move_speed": 40.0, &"fire_rate": 0.2}
	schema.max_values = {&"fire_rate": 20.0, &"projectile_count": 8.0}
	_save(schema, "stat_schema.tres")

	var curve := RFXpCurve.new()
	curve.base = 5.0
	curve.exponent = 1.25
	_save(curve, "xp_curve.tres")

	var u := {}
	u.swift = _up(&"swift_boots", "Swift Boots", "{mods}", common, 5, [[&"move_speed", P, 0.10]])
	u.sharp = _up(&"sharpened", "Sharpened", "{mods}", common, 5, [[&"damage", P, 0.15]])
	u.trigger = _up(&"quick_trigger", "Quick Trigger", "{mods}", common, 5, [[&"fire_rate", P, 0.12]])
	u.vital = _up(&"vitality", "Vitality", "{mods}", common, 5, [[&"max_hp", F, 20.0]])
	u.magnet = _up(&"magnet", "Magnet", "{mods}", common, 3, [[&"pickup_radius", P, 0.30]])
	u.regen = _up(&"regeneration", "Regeneration", "{mods} per second", uncommon, 3, [[&"regen", F, 1.0]])
	u.velocity = _up(&"velocity", "Velocity", "{mods}", uncommon, 3, [[&"projectile_speed", P, 0.25]])
	u.fortress = _up(&"fortress", "Fortress", "{mods}. Cannot be taken with Glass Cannon.", uncommon, 1, [[&"max_hp", F, 50.0], [&"move_speed", P, -0.10]])
	u.multi = _up(&"multishot", "Multishot", "{mods}", rare, 3, [[&"projectile_count", F, 1.0]])
	u.glass = _up(&"glass_cannon", "Glass Cannon", "{mods}. Cannot be taken with Fortress.", rare, 1, [[&"damage", M, 1.5], [&"max_hp", P, -0.25]])
	u.orbit = _up(&"orbit_blade", "Orbit Blade", "A blade circles you and cuts enemies. Each level adds a blade.", rare, 3, [])
	u.orbit.tags = [&"orbital"] as Array[StringName]
	u.orbit.effect_script = load("res://demo/effects/orbit_blade_effect.gd")
	u.orbit_speed = _up(&"orbit_speed", "Centrifuge", "{mods}. Needs an orbital upgrade.", uncommon, 3, [[&"orbit_speed", P, 0.5]])
	u.orbit_speed.requires_tags = [&"orbital"] as Array[StringName]
	u.overdrive = _up(&"overdrive", "Overdrive", "{mods}. Needs Quick Trigger.", legendary, 1, [[&"fire_rate", M, 2.0], [&"damage", M, 1.25]])
	u.overdrive.requires_all = [u.trigger] as Array[RFUpgradeDef]
	u.fortress.excludes = [u.glass] as Array[RFUpgradeDef]
	var snack := _up(&"snack", "Snack", "Heal 30 HP.", null, 9999, [])
	snack.effect_script = load("res://demo/effects/heal_effect.gd")

	# Save leaves first so references between upgrades become external resources.
	var order := ["swift", "sharp", "trigger", "vital", "magnet", "regen", "velocity", "multi", "glass", "orbit", "orbit_speed", "fortress", "overdrive"]
	var list: Array[RFUpgradeDef] = []
	for k in order:
		_save(u[k], "upgrades/%s.tres" % u[k].id)
		list.append(u[k])
	_save(snack, "upgrades/snack.tres")

	var pool := RFUpgradePool.new()
	pool.upgrades = list
	pool.rarity_table = table
	pool.fallback_upgrade = snack
	pool.choices_per_draft = 3
	_save(pool, "demo_pool.tres")
	print("Demo data written to ", DIR)
	quit()


func _rarity(id: StringName, name: String, color: Color, weight: float, growth: float, order: int) -> RFRarityDef:
	var r := RFRarityDef.new()
	r.id = id
	r.display_name = name
	r.color = color
	r.weight = weight
	r.weight_growth_per_level = growth
	r.sort_order = order
	_save(r, "rarity_%s.tres" % id)
	return r


func _up(id: StringName, name: String, desc: String, rarity: RFRarityDef, stacks: int, mods: Array) -> RFUpgradeDef:
	var x := RFUpgradeDef.new()
	x.id = id
	x.display_name = name
	x.description = desc
	x.rarity = rarity
	x.max_stacks = stacks
	for m in mods:
		x.modifiers.append(RFStatModifier.create(m[0], m[1], m[2]))
	return x


func _save(res: Resource, rel: String) -> void:
	var path := DIR + rel
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("Could not save %s: %s" % [path, error_string(err)])
	res.take_over_path(path)
