class_name TuningPanel
extends PanelContainer
## Live tuning (F1), one page per settings resource: Movement, Spells, and
## Enemies and Run in the combat run. Buttons along the top switch pages. Every
## exported range gets a slider, grouped like the inspector. Changes apply
## instantly, so you can keep running (WASD still works) while you drag.
## "Copy .tres" puts the page's changed values on the clipboard in the format
## of its defaults file.

## Each page: {"title", "settings", "defaults", "path", "list", "rows", "tab"}.
var _pages: Array[Dictionary] = []
var _current := 0
var _tabs: HBoxContainer
var _stack: Control
var _status: Label


## Add a page for `target`. `tres_path` is the defaults file that "Copy
## .tres" output is meant to replace.
func add_page(title: String, target: Resource, tres_path: String) -> void:
	if _tabs == null:
		_build()
	var page := {
		"title": title,
		"settings": target,
		"defaults": (target.get_script() as Script).new(),
		"path": tres_path,
		"rows": {},
	}
	var tab := Button.new()
	tab.text = title
	tab.toggle_mode = true
	tab.focus_mode = Control.FOCUS_NONE
	var index := _pages.size()
	tab.pressed.connect(func() -> void: show_page(index))
	_tabs.add_child(tab)
	page["tab"] = tab
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_stack.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)
	page["list"] = scroll
	_pages.append(page)
	_fill(page, list)
	show_page(_current if _current < _pages.size() else 0)


func show_page(index: int) -> void:
	_current = clampi(index, 0, _pages.size() - 1)
	for i in _pages.size():
		(_pages[i]["list"] as Control).visible = i == _current
		(_pages[i]["tab"] as Button).set_pressed_no_signal(i == _current)
	_status.text = ""


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	offset_left = 16.0
	offset_top = 16.0
	offset_bottom = -16.0
	custom_minimum_size = Vector2(430.0, 0.0)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var title := UiTheme.label("TUNING", 20, UiTheme.ACCENT)
	root.add_child(title)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	root.add_child(_tabs)
	root.add_child(UiTheme.label("Changes apply live. Gold names differ from the defaults.", 13, UiTheme.DIM))

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	root.add_child(buttons)
	_button(buttons, "Reset page", _reset_page)
	_button(buttons, "Copy .tres", _copy)
	_button(buttons, "Close", func() -> void: visible = false)
	_status = UiTheme.label("", 13, UiTheme.CYAN)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status)

	_stack = Control.new()
	_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_stack)


func _fill(page: Dictionary, list: VBoxContainer) -> void:
	var settings: Resource = page["settings"]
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
		_add_row(page, list, p)


func _add_row(page: Dictionary, list: VBoxContainer, p: Dictionary) -> void:
	var settings: Resource = page["settings"]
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
	var rows: Dictionary = page["rows"]
	rows[prop] = {"slider": slider, "value": value_label, "name": name_label, "suffix": suffix, "int": p["type"] == TYPE_INT}
	slider.value_changed.connect(func(v: float) -> void: _set_value(page, prop, v))
	_refresh_row(page, prop)


func _set_value(page: Dictionary, prop: String, v: float) -> void:
	var settings: Resource = page["settings"]
	var row: Dictionary = page["rows"][prop]
	if row["int"]:
		settings.set(prop, int(v))
	else:
		settings.set(prop, v)
	settings.emit_changed()
	_refresh_row(page, prop)


func _refresh_row(page: Dictionary, prop: String) -> void:
	var settings: Resource = page["settings"]
	var defaults: Resource = page["defaults"]
	var row: Dictionary = page["rows"][prop]
	var v: float = float(settings.get(prop))
	var step: float = (row["slider"] as HSlider).step
	var text := str(int(v)) if row["int"] else String.num(v, 0 if step >= 1.0 else (1 if step >= 0.1 else 2))
	var suffix: String = row["suffix"]
	(row["value"] as Label).text = text + (" " + suffix if suffix != "" else "")
	var changed := not is_equal_approx(v, float(defaults.get(prop)))
	(row["name"] as Label).label_settings.font_color = UiTheme.ACCENT if changed else UiTheme.TEXT


func _reset_page() -> void:
	var page := _pages[_current]
	var defaults: Resource = page["defaults"]
	var rows: Dictionary = page["rows"]
	for prop: String in rows:
		(rows[prop]["slider"] as HSlider).value = float(defaults.get(prop))
	_status.text = "%s back to defaults." % page["title"]


func _copy() -> void:
	var page := _pages[_current]
	var settings: Resource = page["settings"]
	var defaults: Resource = page["defaults"]
	var script := settings.get_script() as Script
	var lines := PackedStringArray([
		'[gd_resource type="Resource" script_class="%s" format=3]' % script.get_global_name(),
		"",
		'[ext_resource type="Script" path="%s" id="1_settings"]' % script.resource_path,
		"",
		"[resource]",
		'script = ExtResource("1_settings")',
	])
	var changed := 0
	for prop: String in page["rows"]:
		var v: Variant = settings.get(prop)
		if not is_equal_approx(float(v), float(defaults.get(prop))):
			lines.append("%s = %s" % [prop, var_to_str(v)])
			changed += 1
	DisplayServer.clipboard_set("\n".join(lines) + "\n")
	_status.text = "Copied %d changed %s value%s. Paste over %s." % [
		changed, str(page["title"]).to_lower(), "" if changed == 1 else "s", str(page["path"]).trim_prefix("res://")]


func _button(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
