class_name RFLevelUpPanel
extends Control
## Drop-in level-up screen. Add it under a CanvasLayer; it listens to the RunManager
## autoload, pauses the tree while choosing, and calls RunManager.choose().

## Pause the SceneTree while the player is choosing.
@export var pause_tree: bool = true
@export var title_text: String = "LEVEL UP"

var _paused_by_panel := false
var _title := Label.new()
var _cards := HBoxContainer.new()
var _reroll := Button.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 20)
	center.add_child(col)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 36)
	col.add_child(_title)
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards.add_theme_constant_override("separation", 18)
	col.add_child(_cards)
	_reroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_reroll.pressed.connect(_on_reroll)
	col.add_child(_reroll)

	var rm := _run_manager()
	if rm:
		rm.level_up.connect(_on_level_up)
		rm.choices_changed.connect(_show_choices)
		rm.state_changed.connect(_on_state_changed)


func _run_manager() -> RFRunManager:
	var rm := get_node_or_null(^"/root/RunManager") as RFRunManager
	if rm == null:
		push_warning("RFLevelUpPanel: RunManager autoload not found. Enable the RunForge plugin.")
	return rm


func _on_level_up(level: int, choices: Array[RFUpgradeDef]) -> void:
	_title.text = "%s  %d" % [title_text, level]
	_show_choices(choices)
	visible = true
	if pause_tree and not get_tree().paused:
		get_tree().paused = true
		_paused_by_panel = true


func _show_choices(choices: Array[RFUpgradeDef]) -> void:
	for c in _cards.get_children():
		c.queue_free()
	var rm := _run_manager()
	for u in choices:
		var card := RFUpgradeCard.new()
		_cards.add_child(card)
		card.setup(u, rm.run.get_stacks(u) if rm and rm.run else 0)
		card.picked.connect(_on_picked)
	var left: int = rm.run.rerolls_left if rm and rm.run else 0
	_reroll.text = "Reroll (%d)" % left
	_reroll.disabled = left <= 0
	_reroll.visible = rm != null and rm.rerolls_per_run > 0
	_focus_first_card.call_deferred()


func _focus_first_card() -> void:
	if not visible:
		return
	for c in _cards.get_children():
		if c is Control and c.is_inside_tree() and not c.is_queued_for_deletion():
			c.grab_focus()
			return


func _on_picked(upgrade: RFUpgradeDef) -> void:
	var rm := _run_manager()
	if rm:
		rm.choose(upgrade)


func _on_reroll() -> void:
	var rm := _run_manager()
	if rm:
		rm.reroll()


func _on_state_changed(state: RFRunManager.State) -> void:
	if state != RFRunManager.State.DRAFTING:
		visible = false
		# Only undo a pause this panel made, so a game-over pause stays.
		if _paused_by_panel:
			get_tree().paused = false
			_paused_by_panel = false
