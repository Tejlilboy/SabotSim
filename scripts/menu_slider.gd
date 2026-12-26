class_name MenuSlider
extends Button
## A menu row with a bar. Left and right change it, or drag it with the mouse.

var read: Callable
var write: Callable
var words := Callable()      ## optional: turns 0..1 into the text at the end
const BAR := 210.0

func _bar() -> Rect2: return Rect2(size.x - BAR - 70, size.y / 2 - 5, BAR, 10)

func _draw() -> void:
	var v: float = read.call(); var b := _bar()
	draw_rect(b, Color(SabotHud.INK, 0.16)); draw_rect(Rect2(b.position, Vector2(b.size.x * v, b.size.y)), SabotHud.RED)
	draw_rect(Rect2(b.position.x + b.size.x * v - 4, b.position.y - 5, 8, 20), SabotHud.INK)
	draw_string(get_theme_font("font"), Vector2(size.x - 68, size.y / 2 + 7), words.call(v) if words.is_valid() else "%d" % roundi(v * 100), HORIZONTAL_ALIGNMENT_RIGHT, 58, 18, SabotHud.INK)

func nudge(d: float) -> void: write.call(clampf(snappedf(read.call() + d, 0.05), 0.0, 1.0)); queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed) or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var b := _bar(); write.call(clampf((e.position.x - b.position.x) / b.size.x, 0.0, 1.0)); queue_redraw()
