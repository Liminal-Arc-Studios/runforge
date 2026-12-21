class_name RFUpgradeCard
extends Button
## A clickable card showing one upgrade: rarity, name, next stack and description.
## Built in code so it works without a scene; restyle it with a Theme.

signal picked(upgrade: RFUpgradeDef)

var upgrade: RFUpgradeDef

var _rarity_label := Label.new()
var _name_label := Label.new()
var _stack_label := Label.new()
var _desc_label := Label.new()
var _icon_rect := TextureRect.new()


func _init() -> void:
	custom_minimum_size = Vector2(220, 300)
	focus_mode = Control.FOCUS_ALL
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	for c: Control in [_rarity_label, _icon_rect, _name_label, _stack_label, _desc_label]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(c)
	_rarity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 20)
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stack_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stack_label.modulate = Color(1, 1, 1, 0.7)
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_icon_rect.custom_minimum_size = Vector2(64, 64)
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pressed.connect(func(): picked.emit(upgrade))


func setup(p_upgrade: RFUpgradeDef, current_stacks: int) -> void:
	upgrade = p_upgrade
	var color := Color.WHITE
	if upgrade.rarity:
		color = upgrade.rarity.color
		_rarity_label.text = upgrade.rarity.display_name.to_upper()
	else:
		_rarity_label.text = ""
	_rarity_label.add_theme_color_override("font_color", color)
	_name_label.text = upgrade.display_name
	_icon_rect.texture = upgrade.icon
	_icon_rect.visible = upgrade.icon != null
	if current_stacks <= 0:
		_stack_label.text = "NEW"
	else:
		_stack_label.text = "Level %d to %d" % [current_stacks, current_stacks + 1]
	_desc_label.text = upgrade.get_description(current_stacks)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.1, 0.13, 0.95)
	sb.border_color = color
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	add_theme_stylebox_override("normal", sb)
	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.18, 0.18, 0.24, 0.98)
	hover.set_border_width_all(5)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("focus", hover)
	add_theme_stylebox_override("pressed", hover)
