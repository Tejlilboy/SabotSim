class_name BuilderHud
extends CanvasLayer
## What build mode shows: groups on top, the thing in the hand at the bottom, and the buttons at the side.

const KEYS := [["A", "Put down, take", "Left click"], ["Y", "Copy", "C"], ["X", "Delete", "X"], ["LT RT", "Turn", "Q E"], ["LB RB", "Group", "Tab"], ["< >", "Next thing", "Wheel"], ["L3", "Link", "L"], ["R3", "Snap to grid", "G"], ["B", "Let go, leave", "Right click"]]
var builder: Builder
var _c := Control.new()
var font: Font = load("res://fonts/ChakraPetch.ttf")

func _ready() -> void: hide(); _c.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_c); _c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _c.draw.connect(_draw)
func _process(_dt: float) -> void: if visible: _c.queue_redraw()

func _text(at: Vector2, t: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void: _c.draw_string(font, at, t, align, w, size, color)
func _card(r: Rect2, line: Color) -> void: _c.draw_rect(r, SabotHud.PAPER); _c.draw_rect(Rect2(r.position, Vector2(r.size.x, 3)), line)

func _draw() -> void:
	var b := builder; var s := _c.size; var ink := SabotHud.INK
	# groups
	var names := Catalog.groups(); var w := 150.0; var x := s.x / 2 - w * names.size() / 2
	_card(Rect2(x, 16, w * names.size(), 46), SabotHud.RED)
	for i in names.size():
		if i == b.group: _c.draw_rect(Rect2(x + i * w, 19, w, 43), SabotHud.RED)
		_text(Vector2(x + i * w, 47), names[i], 20, Color.WHITE if i == b.group else ink, HORIZONTAL_ALIGNMENT_CENTER, w)
	# the thing in the hand, with its neighbours in the list
	var all := ["Empty hand"] + b.list().map(func(t: Array) -> String: return t[1]); var r := Rect2(s.x / 2 - 370, s.y - 104, 740, 80); _card(r, SabotHud.RED)
	for d: int in [-1, 0, 1]:
		var t: String = all[posmod(b.pick + d, all.size())]
		if d == 0 and b._moving: t = "Moving: " + Catalog.title(b._moving.id)
		_text(r.position + Vector2(20 + (d + 1) * 235, 47), t, 26 if d == 0 else 18, ink if d == 0 else Color(ink, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 230)
	_text(r.position + Vector2(20, 47), "<", 24, SabotHud.RED); _text(r.position + Vector2(706, 47), ">", 24, SabotHud.RED)
	var below := "Point at something you built to take it" if not b.holding() else ("Snaps to the grid" if b.snap else "Free placing")
	if not b.holding() and b._over: below = Catalog.title(b._over.id) + (", linked" if b._over.links else "")
	_text(r.position + Vector2(20, 70), below, 15, Color(ink, 0.7), HORIZONTAL_ALIGNMENT_CENTER, 700)
	# buttons
	var k := Rect2(28, s.y - 24 - (54 + KEYS.size() * 27), 330, 54 + KEYS.size() * 27); _card(k, ink); _text(k.position + Vector2(18, 34), "Build", 26, SabotHud.RED); _text(k.position + Vector2(100, 34), "%d placed" % b.things.size(), 17, ink, HORIZONTAL_ALIGNMENT_RIGHT, 212)
	for i in KEYS.size():
		var y := k.position.y + 62 + i * 27; _text(Vector2(k.position.x + 18, y), KEYS[i][0], 16, ink); _text(Vector2(k.position.x + 84, y), KEYS[i][1], 16, Color(ink, 0.85)); _text(Vector2(k.position.x + 212, y), KEYS[i][2], 14, Color(ink, 0.55), HORIZONTAL_ALIGNMENT_RIGHT, 100)
	if b.note:
		var n := font.get_string_size(b.note, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 40; _c.draw_rect(Rect2(s.x / 2 - n / 2, 78, n, 38), SabotHud.PAPER); _text(Vector2(s.x / 2 - n / 2, 104), b.note, 20, ink, HORIZONTAL_ALIGNMENT_CENTER, n)
