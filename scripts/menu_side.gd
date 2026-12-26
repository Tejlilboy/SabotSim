class_name MenuSide
extends Control
## Right of the menu: on the first page a map of the sandbox with Sabot on it and the chosen zone lit up.

const FONT := preload("res://fonts/ChakraPetch.ttf")
var menu: GameMenu

func _ready() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	if menu.page != "main": return
	var game := menu.game; var from := menu.LEFT + menu.WIDE + 60; var room := Rect2(from, 110, minf(size.x - from - 70, 860), size.y - 220)
	if room.size.x < 300: return
	# the whole map without the empty end of the long lane
	var all := Rect2(); var first := true; var boxes := []
	for z: Dictionary in Sandbox.ZONES:
		var a: Rect2 = z.area; a.position += Vector2(z.at.x, z.at.z); var top := maxf(a.position.y, -62.0) if a.size.y > a.size.x * 3.0 else a.position.y; a = Rect2(a.position.x, top, a.size.x, a.end.y - top); boxes.append(a); all = a if first else all.merge(a); first = false
	var k := minf(room.size.x / all.size.x, (room.size.y - 80) / all.size.y); var o := room.get_center() - all.get_center() * k - Vector2(0, 40)
	var row := menu._current(); var lit := -1
	for i in boxes.size(): if row and row.node.text == Sandbox.ZONES[i].title: lit = i
	var here := game.zones.find(game.zone)
	for i in boxes.size():
		var r := Rect2(o + boxes[i].position * k, boxes[i].size * k).grow(-3); var on := i == lit
		draw_rect(r, Color(SabotHud.RED, 0.55) if on else Color(SabotHud.PAPER, 0.80)); draw_rect(r, SabotHud.INK if on else Color(SabotHud.INK, 0.55 if i == here else 0.25), false, 2.5 if on else 1.5)
		draw_string(FONT, Vector2(r.position.x, r.get_center().y + 6), Sandbox.ZONES[i].short, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18 if r.size.x > 95 else (14 if r.size.x > 70 else 11), Color.WHITE if on else SabotHud.INK)
	var g := game.player.gait; var at := o + Vector2(g.pos.x, g.pos.z) * k; var way := Vector2(-sin(g.yaw), -cos(g.yaw)); var side := way.orthogonal()
	draw_circle(at, 13, Color(0, 0, 0, 0.45), true, -1.0, true); draw_colored_polygon(PackedVector2Array([at + way * 11, at - way * 7 + side * 7, at - way * 3, at - way * 7 - side * 7]), Color(0.98, 0.72, 0.22))
	var t: String = "You are in: " + Sandbox.ZONES[here].title; var about := ""
	if lit >= 0: t = Sandbox.ZONES[lit].title; about = Sandbox.ZONES[lit].about
	var y := o.y + all.end.y * k + 44
	draw_string(FONT, Vector2(room.position.x, y), t, HORIZONTAL_ALIGNMENT_CENTER, room.size.x, 26, Color.WHITE); draw_string(FONT, Vector2(room.position.x, y + 30), about, HORIZONTAL_ALIGNMENT_CENTER, room.size.x, 18, Color(1, 1, 1, 0.8))
