extends SceneTree
## Headless smoke test for the demo: loads the arena, gives XP, picks upgrades, ends the run.
##   godot --headless -s tools/smoke_demo.gd

var _frames := 0
var _arena: Node


func _initialize() -> void:
	_arena = load("res://demo/arena.tscn").instantiate()
	root.add_child(_arena)


func _process(_delta: float) -> bool:
	_frames += 1
	var rm := root.get_node("RunManager") as RFRunManager
	if _frames % 20 == 0 and rm.state == RFRunManager.State.ACTIVE:
		rm.add_xp(40)
	if rm.state == RFRunManager.State.DRAFTING:
		rm.choose(rm.current_choices[_frames % rm.current_choices.size()])
	if _frames == 600:
		print("level=", rm.run.level, " upgrades=", rm.run.stacks, " orbiters=", _arena.orbit_count, " hp=", _arena.hp)
		print("stats=", rm.run.stats.get_all())
		_arena.hp = -1.0
	if _frames == 610:
		print("state=", rm.state, " end_visible=", _arena._end_label.visible, " paused=", paused)
		return true
	return false
