class_name MenuRow
extends Button
## One line of the menu. Text like "Name: value" is split: the name left, the value right. on and off become a switch.

const FONT := preload("res://fonts/ChakraPetch.ttf")
var choice := false        ## left and right change it
var leads := false         ## opens another page

func _init() -> void:
	for s: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())
	for c: String in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color"]: add_theme_color_override(c, Color(0, 0, 0, 0))     # drawn below
	add_theme_font_size_override("font_size", 1); focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw)

func _back() -> void:
	if not has_focus(): return
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([Color(SabotHud.RED, 0.42), Color(SabotHud.RED, 0.10), Color(SabotHud.RED, 0.10), Color(SabotHud.RED, 0.42)])); draw_rect(Rect2(0, 0, 4, size.y), SabotHud.RED)

func _say(at: Vector2, t: String, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void: draw_string(FONT, at, t, align, w, 19, color)

func _arrow(x: float, way: float) -> void:
	var y := size.y / 2; var c := Color(SabotHud.INK, 0.9 if has_focus() else 0.35); draw_polyline(PackedVector2Array([Vector2(x - way * 3, y - 6), Vector2(x + way * 3, y), Vector2(x - way * 3, y + 6)]), c, 2.0, true)

func _draw() -> void:
	_back(); var y := size.y / 2 + 6; var cut := text.find(": ") if choice else -1
	if cut < 0:
		_say(Vector2(16, y), text, SabotHud.INK)
		if leads: _arrow(size.x - 16, 1.0)
		return
	var value := text.substr(cut + 2); _say(Vector2(16, y), text.left(cut), SabotHud.INK)
	if value in ["on", "off"]:
		var on := value == "on"; var r := Rect2(size.x - 58, size.y / 2 - 10, 44, 20); var b := StyleBoxFlat.new(); b.set_corner_radius_all(10); b.bg_color = SabotHud.RED if on else Color(SabotHud.INK, 0.18); b.anti_aliasing = true
		draw_style_box(b, r); draw_circle(Vector2(r.end.x - 10 if on else r.position.x + 10, size.y / 2), 7.0, Color.WHITE if on else Color(SabotHud.INK, 0.8), true, -1.0, true); return
	var w := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x; _arrow(size.x - 16, 1.0); _arrow(size.x - 44 - w, -1.0); _say(Vector2(size.x - 30 - w, y), value, SabotHud.INK)
