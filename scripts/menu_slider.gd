class_name MenuSlider
extends MenuRow
## A menu row with a bar. Left and right change it, or drag it with the mouse.

var read: Callable
var write: Callable
var words := Callable()      ## optional: turns 0..1 into the text at the end
const BAR := 180.0

func _bar() -> Rect2: return Rect2(size.x - BAR - 82, size.y / 2 - 3, BAR, 6)

func _draw() -> void:
	_back(); var v: float = read.call(); var b := _bar(); var me := has_focus(); _say(Vector2(16, size.y / 2 + 6), text, SabotHud.INK)
	draw_rect(b, Color(SabotHud.INK, 0.18)); draw_rect(Rect2(b.position, Vector2(b.size.x * v, b.size.y)), SabotHud.RED)
	draw_circle(Vector2(b.position.x + b.size.x * v, size.y / 2), 9.0 if me else 7.0, SabotHud.INK, true, -1.0, true)
	draw_string(FONT, Vector2(size.x - 78, size.y / 2 + 6), words.call(v) if words.is_valid() else "%d" % roundi(v * 100), HORIZONTAL_ALIGNMENT_RIGHT, 66, 17, SabotHud.INK)

func nudge(d: float) -> void: write.call(clampf(snappedf(read.call() + d, 0.05), 0.0, 1.0)); queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed) or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var b := _bar(); write.call(clampf((e.position.x - b.position.x) / b.size.x, 0.0, 1.0)); queue_redraw()
