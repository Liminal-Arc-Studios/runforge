class_name RFStatBlock
extends RefCounted
## Holds base stats plus modifiers grouped by source, and computes final values.
##
## Sources are strings such as "upgrade:quick_feet" or "meta:vitality", so a whole
## group can be replaced or removed at once.

signal stat_changed(stat: StringName, old_value: float, new_value: float)

var schema: RFStatSchema

var _base: Dictionary = {}       # StringName -> float
var _sources: Dictionary = {}    # StringName source -> Array of [RFStatModifier, scale]
var _cache: Dictionary = {}      # StringName -> float
var _dirty := true


func _init(p_schema: RFStatSchema = null) -> void:
	schema = p_schema
	if schema:
		for k in schema.base_values:
			_base[StringName(k)] = float(schema.base_values[k])


func get_value(stat: StringName) -> float:
	if _dirty:
		_recompute()
	return _cache.get(stat, 0.0)


func get_int(stat: StringName) -> int:
	return roundi(get_value(stat))


func get_base(stat: StringName) -> float:
	return _base.get(stat, 0.0)


func set_base(stat: StringName, value: float) -> void:
	var before := _snapshot()
	_base[stat] = value
	_dirty = true
	_emit_changes(before)


## Replaces every modifier from source with mods. scale stacks them:
## FLAT and PERCENT_ADD are multiplied by scale, MULTIPLY is raised to the power of scale.
func set_source(source: StringName, mods: Array, scale: float = 1.0) -> void:
	var before := _snapshot()
	var entries: Array = []
	for m in mods:
		if m is RFStatModifier:
			entries.append([m, scale])
	if entries.is_empty():
		_sources.erase(source)
	else:
		_sources[source] = entries
	_dirty = true
	_emit_changes(before)


func add_modifier(source: StringName, mod: RFStatModifier, scale: float = 1.0) -> void:
	var before := _snapshot()
	if not _sources.has(source):
		_sources[source] = []
	_sources[source].append([mod, scale])
	_dirty = true
	_emit_changes(before)


func remove_source(source: StringName) -> void:
	if not _sources.has(source):
		return
	var before := _snapshot()
	_sources.erase(source)
	_dirty = true
	_emit_changes(before)


func has_source(source: StringName) -> bool:
	return _sources.has(source)


func clear_modifiers() -> void:
	var before := _snapshot()
	_sources.clear()
	_dirty = true
	_emit_changes(before)


## Every known stat and its final value.
func get_all() -> Dictionary:
	if _dirty:
		_recompute()
	return _cache.duplicate()


func _known_stats() -> Dictionary:
	var keys := {}
	for k in _base:
		keys[k] = true
	for src in _sources:
		for e in _sources[src]:
			keys[e[0].stat] = true
	return keys


func _recompute() -> void:
	var flat := {}
	var pct := {}
	var mult := {}
	var override := {}
	for src in _sources:
		for e in _sources[src]:
			var m: RFStatModifier = e[0]
			var s: float = e[1]
			match m.op:
				RFStatModifier.Op.FLAT:
					flat[m.stat] = flat.get(m.stat, 0.0) + m.value * s
				RFStatModifier.Op.PERCENT_ADD:
					pct[m.stat] = pct.get(m.stat, 0.0) + m.value * s
				RFStatModifier.Op.MULTIPLY:
					mult[m.stat] = mult.get(m.stat, 1.0) * pow(m.value, s)
				RFStatModifier.Op.OVERRIDE:
					override[m.stat] = m.value
	_cache.clear()
	for stat in _known_stats():
		var v: float
		if override.has(stat):
			v = override[stat]
		else:
			v = (_base.get(stat, 0.0) + flat.get(stat, 0.0)) * (1.0 + pct.get(stat, 0.0)) * mult.get(stat, 1.0)
		if schema:
			if schema.min_values.has(stat):
				v = maxf(v, schema.min_values[stat])
			if schema.max_values.has(stat):
				v = minf(v, schema.max_values[stat])
		_cache[stat] = v
	_dirty = false


func _snapshot() -> Dictionary:
	if stat_changed.get_connections().is_empty():
		return {}
	return get_all()


func _emit_changes(before: Dictionary) -> void:
	if stat_changed.get_connections().is_empty():
		return
	var after := get_all()
	for stat in after:
		var old: float = before.get(stat, 0.0)
		if not is_equal_approx(old, after[stat]):
			stat_changed.emit(stat, old, after[stat])
	for stat in before:
		if not after.has(stat) and not is_zero_approx(before[stat]):
			stat_changed.emit(stat, before[stat], 0.0)
