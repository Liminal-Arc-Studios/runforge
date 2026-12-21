class_name RFStatModifier
extends Resource
## One change to one stat. Upgrades carry a list of these.
##
## Final value = clamp((base + sum FLAT) * (1 + sum PERCENT_ADD) * product MULTIPLY).
## An OVERRIDE replaces the result (the last one added wins).

enum Op { FLAT, PERCENT_ADD, MULTIPLY, OVERRIDE }

## Stat name, as declared in your RFStatSchema (for example &"max_hp").
@export var stat: StringName
@export var op: Op = Op.FLAT
## FLAT: added. PERCENT_ADD: 0.1 means +10%. MULTIPLY: 1.5 means x1.5. OVERRIDE: the new value.
@export var value: float = 0.0


static func create(p_stat: StringName, p_op: Op, p_value: float) -> RFStatModifier:
	var m := RFStatModifier.new()
	m.stat = p_stat
	m.op = p_op
	m.value = p_value
	return m


## Human-readable text such as "+10% Move Speed".
func describe(stacks: int = 1) -> String:
	var label := String(stat).capitalize()
	match op:
		Op.FLAT:
			var v := value * stacks
			return "%s%s %s" % ["+" if v >= 0.0 else "", _fmt(v), label]
		Op.PERCENT_ADD:
			var p := value * stacks * 100.0
			return "%s%s%% %s" % ["+" if p >= 0.0 else "", _fmt(p), label]
		Op.MULTIPLY:
			return "x%s %s" % [_fmt(pow(value, stacks)), label]
		_:
			return "%s = %s" % [label, _fmt(value)]


static func _fmt(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return str(int(roundf(v)))
	return String.num(v, 2)
