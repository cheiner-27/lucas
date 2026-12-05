class_name UiTheme
## Shared look for menus and overlays, built in code so the prototype needs
## no theme assets.

const BG := Color(0.07, 0.05, 0.13, 0.9)
const ACCENT := Color(1.0, 0.78, 0.28)
const CYAN := Color(0.45, 0.9, 1.0)
const TEXT := Color(0.96, 0.94, 1.0)
const DIM := Color(0.7, 0.66, 0.82)
const OUTLINE := Color(0.08, 0.05, 0.16)


static func make() -> Theme:
	var t := Theme.new()
	t.default_font_size = 17
	var panel := StyleBoxFlat.new()
	panel.bg_color = BG
	panel.set_corner_radius_all(12)
	panel.set_content_margin_all(18)
	panel.border_color = Color(1, 1, 1, 0.08)
	panel.set_border_width_all(1)
	t.set_stylebox("panel", "PanelContainer", panel)

	var button := StyleBoxFlat.new()
	button.bg_color = Color(1, 1, 1, 0.07)
	button.set_corner_radius_all(8)
	button.set_content_margin_all(8)
	var hover := button.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1, 1, 1, 0.16)
	var pressed := button.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(ACCENT, 0.35)
	t.set_stylebox("normal", "Button", button)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", ACCENT)
	t.set_color("font_color", "Label", TEXT)
	# CheckBox would otherwise inherit the Button boxes and fill when checked.
	for box: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		t.set_stylebox(box, "CheckBox", StyleBoxEmpty.new())
	# The default unchecked box is a dark outline that vanishes on our dark
	# panels, so draw a light one.
	t.set_icon("unchecked", "CheckBox", _box_icon(16, Color(1, 1, 1, 0.7)))
	t.set_color("checkbox_checked_color", "CheckBox", ACCENT)

	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.12)
	track.set_corner_radius_all(3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = Color(CYAN, 0.75)
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	return t


## A square outline with clipped corners, for the unchecked CheckBox.
static func _box_icon(size: int, border: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0.06))
	for y in size:
		for x in size:
			var on_x := x < 2 or x >= size - 2
			var on_y := y < 2 or y >= size - 2
			if on_x and on_y and (x == 0 or x == size - 1) and (y == 0 or y == size - 1):
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif on_x or on_y:
				img.set_pixel(x, y, border)
	return ImageTexture.create_from_image(img)


static func label(text: String, size: int, color := TEXT, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	var s := LabelSettings.new()
	s.font_size = size
	s.font_color = color
	if outline > 0:
		s.outline_size = outline
		s.outline_color = OUTLINE
	l.label_settings = s
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
