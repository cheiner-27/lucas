class_name TuningPanel
extends PanelContainer
## Live movement tuning (F1 / Tab). Every exported range in MovementSettings
## gets a slider, grouped like the inspector. Changes apply instantly, so you
## can keep running (WASD still works) while you drag. "Copy .tres" puts the
## changed values on the clipboard in the format of movement_default.tres.

var settings: MovementSettings

var _defaults := MovementSettings.new()
var _rows: Dictionary = {}
var _status: Label


func setup(target: MovementSettings) -> void:
	settings = target
	_build()


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	offset_left = 16.0
	offset_top = 16.0
	offset_bottom = -16.0
	custom_minimum_size = Vector2(430.0, 0.0)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var title := UiTheme.label("MOVEMENT TUNING", 20, UiTheme.ACCENT)
	root.add_child(title)
	root.add_child(UiTheme.label("Changes apply live. Gold names differ from the defaults.", 13, UiTheme.DIM))

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	root.add_child(buttons)
	_button(buttons, "Reset all", _reset_all)
	_button(buttons, "Copy .tres", _copy)
	_button(buttons, "Close", func() -> void: visible = false)
	_status = UiTheme.label("", 13, UiTheme.CYAN)
	root.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)

	# Group headers are only added once a slider follows them, which skips
	# the built-in Resource group.
	var pending_header := ""
	for p: Dictionary in settings.get_property_list():
		var usage: int = p["usage"]
		if usage & PROPERTY_USAGE_GROUP:
			pending_header = str(p["name"])
			continue
		if not (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or not (usage & PROPERTY_USAGE_EDITOR):
			continue
		if p["type"] != TYPE_FLOAT and p["type"] != TYPE_INT:
			continue
		if p["hint"] != PROPERTY_HINT_RANGE:
			continue
		if pending_header != "":
			var header := UiTheme.label(pending_header.to_upper(), 14, UiTheme.CYAN)
			header.custom_minimum_size.y = 30.0
			header.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			list.add_child(header)
			pending_header = ""
		_add_row(list, p)


func _add_row(list: VBoxContainer, p: Dictionary) -> void:
	var prop: String = p["name"]
	var parts := str(p["hint_string"]).split(",")
	var suffix := ""
	for part in parts:
		if part.begins_with("suffix:"):
			suffix = part.trim_prefix("suffix:")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name_label := UiTheme.label(prop.capitalize(), 14)
	name_label.custom_minimum_size.x = 170.0
	name_label.clip_text = true
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = parts[0].to_float()
	slider.max_value = parts[1].to_float()
	slider.step = parts[2].to_float() if parts.size() > 2 and parts[2].is_valid_float() else 1.0
	slider.value = float(settings.get(prop))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE # keep the keyboard for running around
	row.add_child(slider)
	var value_label := UiTheme.label("", 14, UiTheme.DIM)
	value_label.custom_minimum_size.x = 86.0
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	list.add_child(row)
	_rows[prop] = {"slider": slider, "value": value_label, "name": name_label, "suffix": suffix, "int": p["type"] == TYPE_INT}
	slider.value_changed.connect(func(v: float) -> void: _set_value(prop, v))
	_refresh_row(prop)


func _set_value(prop: String, v: float) -> void:
	var row: Dictionary = _rows[prop]
	settings.set(prop, int(v) if row["int"] else v)
	settings.emit_changed()
	_refresh_row(prop)


func _refresh_row(prop: String) -> void:
	var row: Dictionary = _rows[prop]
	var v: float = float(settings.get(prop))
	var step: float = (row["slider"] as HSlider).step
	var text := str(int(v)) if row["int"] else String.num(v, 0 if step >= 1.0 else (1 if step >= 0.1 else 2))
	var suffix: String = row["suffix"]
	(row["value"] as Label).text = text + (" " + suffix if suffix != "" else "")
	var changed := not is_equal_approx(v, float(_defaults.get(prop)))
	(row["name"] as Label).label_settings.font_color = UiTheme.ACCENT if changed else UiTheme.TEXT


func _reset_all() -> void:
	for prop: String in _rows:
		(_rows[prop]["slider"] as HSlider).value = float(_defaults.get(prop))
	_status.text = "Back to defaults."


func _copy() -> void:
	var lines := PackedStringArray([
		'[gd_resource type="Resource" script_class="MovementSettings" format=3]',
		"",
		'[ext_resource type="Script" path="res://player/movement_settings.gd" id="1_settings"]',
		"",
		"[resource]",
		'script = ExtResource("1_settings")',
	])
	var changed := 0
	for prop: String in _rows:
		var v: Variant = settings.get(prop)
		if not is_equal_approx(float(v), float(_defaults.get(prop))):
			lines.append("%s = %s" % [prop, var_to_str(v)])
			changed += 1
	DisplayServer.clipboard_set("\n".join(lines) + "\n")
	_status.text = "Copied %d changed value%s. Paste over player/movement_default.tres." % [changed, "" if changed == 1 else "s"]


func _button(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
