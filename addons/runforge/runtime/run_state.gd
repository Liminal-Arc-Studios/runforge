class_name RFRunState
extends RefCounted
## Everything about the current run: level, XP, owned upgrades, stats and the seeded RNG.

signal xp_changed(xp: int, xp_to_next: int)
signal leveled_up(new_level: int)

var pool: RFUpgradePool
var stats: RFStatBlock
var xp_curve: RFXpCurve
var rng := RandomNumberGenerator.new()
## Whatever object the game passed to start_run, for RFUpgradeEffect scripts (often the player).
var context: Object

var level: int = 1
var xp: int = 0
var stacks: Dictionary = {}     # StringName id -> int
var banished: Dictionary = {}   # StringName id -> true
var drafts_taken: int = 0
var rerolls_left: int = 0
## When false, upgrade effect scripts are not run (simulations and balancing tools).
var run_effects: bool = true
## Free-form game data that is saved with the run (must be JSON-safe).
var custom: Dictionary = {}

var _effects: Dictionary = {}   # StringName id -> RFUpgradeEffect


func _init(p_pool: RFUpgradePool = null, p_schema: RFStatSchema = null, p_xp_curve: RFXpCurve = null, p_seed: int = -1) -> void:
	pool = p_pool
	stats = RFStatBlock.new(p_schema)
	xp_curve = p_xp_curve if p_xp_curve else RFXpCurve.new()
	if p_seed < 0:
		rng.randomize()
	else:
		rng.seed = p_seed


var run_seed: int:
	get:
		return rng.seed


func xp_to_next() -> int:
	return xp_curve.xp_for_level(level)


func is_max_level() -> bool:
	return xp_curve.max_level > 0 and level >= xp_curve.max_level


## Adds XP and returns how many levels were gained (one big gem can give several).
func add_xp(amount: int) -> int:
	if amount <= 0 or is_max_level():
		return 0
	xp += amount
	var gained := 0
	while not is_max_level() and xp >= xp_to_next():
		xp -= xp_to_next()
		level += 1
		gained += 1
		leveled_up.emit(level)
	if is_max_level():
		xp = 0
	xp_changed.emit(xp, xp_to_next())
	return gained


func get_stacks(upgrade: RFUpgradeDef) -> int:
	return stacks.get(upgrade.id, 0) if upgrade else 0


func has_upgrade(upgrade: RFUpgradeDef) -> bool:
	return get_stacks(upgrade) > 0


func get_owned_def(upgrade_id: StringName) -> RFUpgradeDef:
	return pool.find_by_id(upgrade_id) if pool else null


## Tag -> number of owned upgrades carrying it.
func get_owned_tags() -> Dictionary:
	var out := {}
	for id in stacks:
		var u := get_owned_def(id)
		if u:
			for t in u.tags:
				out[t] = out.get(t, 0) + 1
	return out


func is_banished(upgrade: RFUpgradeDef) -> bool:
	return upgrade != null and banished.has(upgrade.id)


func banish(upgrade: RFUpgradeDef) -> void:
	if upgrade:
		banished[upgrade.id] = true


## Takes one stack of an upgrade. Returns the new stack count.
func apply_upgrade(upgrade: RFUpgradeDef) -> int:
	var n := get_stacks(upgrade) + 1
	stacks[upgrade.id] = n
	_refresh_modifiers(upgrade)
	if not run_effects:
		return n
	if n == 1:
		var e := upgrade.create_effect()
		if e:
			_effects[upgrade.id] = e
			e.on_apply(self, upgrade)
	elif _effects.has(upgrade.id):
		_effects[upgrade.id].on_stack(self, upgrade, n)
	return n


## Removes every stack of an upgrade.
func remove_upgrade(upgrade: RFUpgradeDef) -> void:
	if not has_upgrade(upgrade):
		return
	stacks.erase(upgrade.id)
	stats.remove_source(source_for(upgrade))
	if _effects.has(upgrade.id):
		_effects[upgrade.id].on_remove(self, upgrade)
		_effects.erase(upgrade.id)


## Calls on_remove on every effect. RunManager does this when a run ends.
func dispose() -> void:
	for id in _effects:
		var u := get_owned_def(id)
		_effects[id].on_remove(self, u)
	_effects.clear()


static func source_for(upgrade: RFUpgradeDef) -> StringName:
	return StringName("upgrade:%s" % upgrade.id)


func _refresh_modifiers(upgrade: RFUpgradeDef) -> void:
	stats.set_source(source_for(upgrade), upgrade.modifiers, float(get_stacks(upgrade)))


func to_dict() -> Dictionary:
	# RNG seed and state are 64-bit; JSON numbers are doubles, so store them as strings.
	return {
		"seed": str(rng.seed),
		"rng_state": str(rng.state),
		"level": level,
		"xp": xp,
		"stacks": _ids_to_strings(stacks),
		"banished": banished.keys().map(func(k): return String(k)),
		"drafts_taken": drafts_taken,
		"rerolls_left": rerolls_left,
		"custom": custom,
	}


## Restores a run saved with to_dict. Upgrades whose ids are no longer in the pool are skipped.
## Effects get on_apply (and on_stack for extra stacks) so the game can rebuild their nodes.
func load_dict(data: Dictionary) -> void:
	rng.seed = int(str(data.get("seed", "0")))
	rng.state = int(str(data.get("rng_state", "0")))
	level = int(data.get("level", 1))
	xp = int(data.get("xp", 0))
	drafts_taken = int(data.get("drafts_taken", 0))
	rerolls_left = int(data.get("rerolls_left", 0))
	custom = data.get("custom", {})
	banished.clear()
	for id in data.get("banished", []):
		banished[StringName(id)] = true
	stacks.clear()
	var saved: Dictionary = data.get("stacks", {})
	for id in saved:
		var u := get_owned_def(StringName(id))
		if u == null:
			push_warning("RunForge: saved upgrade '%s' is not in the pool; skipped" % id)
			continue
		for i in int(saved[id]):
			apply_upgrade(u)


static func _ids_to_strings(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[String(k)] = d[k]
	return out
