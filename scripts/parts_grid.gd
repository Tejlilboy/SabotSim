class_name PartsGrid
extends Control
## Every part of build mode on one screen, one group per row, each with a picture of the real thing.
## The list is Catalog, so a new part shows up here by itself. The pictures are made the first time it opens and again after a change of world style.

const NAMES := 128.0         # room for the group names at the left
const ACROSS := 10
var builder: Builder
var at := 0                  ## which part is lit
var cells := []              # {"id", "title", "group", "pick", "row", "col"}
var pictures := {}           # id -> texture
var font: Font = load("res://fonts/ChakraPetch.ttf")
var _rows := 0
var _style := ""
var _busy := false
var _wait := 0.0
var _held := Vector2i.ZERO

func _ready() -> void:
	hide(); mouse_filter = MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for g in Catalog.groups().size():
		var all := Catalog.things(Catalog.groups()[g])
		for i in all.size(): cells.append({"id": all[i][0], "title": all[i][1], "group": g, "pick": i + 1, "row": _rows + i / ACROSS, "col": i % ACROSS})
		_rows += ceili(all.size() / float(ACROSS))

func open() -> void:
	for i in cells.size(): if cells[i].group == builder.group and cells[i].pick == maxi(builder.pick, 1): at = i
	_held = _way(); _wait = 0.4; show(); _make_pictures()

func close() -> void:
	hide()
	if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func take() -> void: builder.hold(cells[at].group, cells[at].pick); close()

# --- moving around --------------------------------------------------------------------------------------------------
func move(d: Vector2i) -> void:
	var c: Dictionary = cells[at]
	if d.x: at = posmod(at + d.x, cells.size()); return
	var row := posmod(int(c.row) + d.y, _rows); var best := at
	for i in cells.size(): if cells[i].row == row and cells[i].col <= c.col: best = i      # a short row: its last part
	at = best

func move_group(d: int) -> void:
	var g := posmod(int(cells[at].group) + d, Catalog.groups().size())
	for i in cells.size(): if cells[i].group == g: at = i; return

func input(e: InputEvent) -> void:
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		var under := -1; var m := get_local_mouse_position()
		for i in cells.size(): if _cell(i).has_point(m): under = i
		if under >= 0: at = under
		if e is InputEventMouseButton and e.pressed:
			if e.button_index == MOUSE_BUTTON_LEFT and under >= 0: take()
			elif e.button_index == MOUSE_BUTTON_RIGHT: close()
		return
	if not e.is_pressed(): return
	if e is InputEventJoypadButton:
		match e.button_index:
			JOY_BUTTON_A: take()
			JOY_BUTTON_B: close()
			JOY_BUTTON_LEFT_SHOULDER: move_group(-1)
			JOY_BUTTON_RIGHT_SHOULDER: move_group(1)
			JOY_BUTTON_DPAD_LEFT: _go(Vector2i.LEFT)
			JOY_BUTTON_DPAD_RIGHT: _go(Vector2i.RIGHT)
			JOY_BUTTON_DPAD_UP: _go(Vector2i.UP)
			JOY_BUTTON_DPAD_DOWN: _go(Vector2i.DOWN)
	elif e is InputEventKey:
		match e.physical_keycode:
			KEY_LEFT, KEY_A: move(Vector2i.LEFT)
			KEY_RIGHT, KEY_D: move(Vector2i.RIGHT)
			KEY_UP, KEY_W: move(Vector2i.UP)
			KEY_DOWN, KEY_S: move(Vector2i.DOWN)
			KEY_ENTER, KEY_SPACE: if not e.echo: take()
			KEY_TAB: if not e.echo: close()

func _go(d: Vector2i) -> void: _held = d; _wait = 0.35; move(d)

static func _way() -> Vector2i:
	for b: Array in [[JOY_BUTTON_DPAD_LEFT, Vector2i.LEFT], [JOY_BUTTON_DPAD_RIGHT, Vector2i.RIGHT], [JOY_BUTTON_DPAD_UP, Vector2i.UP], [JOY_BUTTON_DPAD_DOWN, Vector2i.DOWN]]: if Input.is_joy_button_pressed(0, b[0]): return b[1]
	var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)); if v.length() < 0.5: return Vector2i.ZERO
	return Vector2i(int(signf(v.x)), 0) if absf(v.x) > absf(v.y) else Vector2i(0, int(signf(v.y)))

func _process(real: float) -> void:
	if not visible: return
	if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# holding the stick or the D-pad keeps going
	var d := _way(); _wait -= real / maxf(Engine.time_scale, 0.01)
	if d != _held: _held = d; if d: _go(d)
	elif d and _wait <= 0.0: _wait = 0.11; move(d)
	queue_redraw()

# --- looks ----------------------------------------------------------------------------------------------------------
func _frame() -> Rect2: var s := Vector2(minf(size.x - 60.0, 1500.0), size.y - 50.0); return Rect2((size - s) / 2, s)
func _cell(i: int) -> Rect2:
	var f := _frame(); var gaps := (Catalog.groups().size() - 1) * 8.0; var w := (f.size.x - NAMES - 44.0) / ACROSS; var h := minf((f.size.y - 118.0 - gaps) / _rows, w * 0.92)
	return Rect2(f.position + Vector2(NAMES + 22.0 + cells[i].col * w, 62.0 + cells[i].row * h + cells[i].group * 8.0), Vector2(w - 6.0, h - 6.0))

func _text(p: Vector2, t: String, big: int, color: Color, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void: draw_string(font, p, t, align, w, big, color)

func _draw() -> void:
	var f := _frame(); var ink := SabotHud.INK; draw_rect(f, Color(SabotHud.PAPER, 0.96)); draw_rect(Rect2(f.position, Vector2(f.size.x, 4)), SabotHud.RED)
	_text(f.position + Vector2(24, 42), "All parts", 28, ink); _text(f.position + Vector2(24, 42), cells[at].title, 24, SabotHud.RED, f.size.x - 48, HORIZONTAL_ALIGNMENT_RIGHT)
	var last := -1
	for i in cells.size():
		var c: Dictionary = cells[i]; var r := _cell(i)
		if c.group != last: last = c.group; _text(r.position - Vector2(NAMES - 2.0, -r.size.y / 2 - 6), Catalog.groups()[last], 19, SabotHud.RED if last == cells[at].group else ink)
		draw_rect(r, Color(ink, 0.07))
		var name_high := 20.0
		if pictures.has(c.id):
			var room := Rect2(r.position + Vector2(3, 3), r.size - Vector2(6, name_high + 4)); var k := minf(room.size.x / 256.0, room.size.y / 176.0); var s := Vector2(256, 176) * k; draw_texture_rect(pictures[c.id], Rect2(room.get_center() - s / 2, s), false)
		if i == at: draw_rect(Rect2(r.position.x, r.end.y - name_high, r.size.x, name_high), SabotHud.RED); draw_rect(r.grow(1), SabotHud.RED, false, 3.0)
		var small := 14; while small > 10 and font.get_string_size(c.title, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x > r.size.x - 6: small -= 1
		_text(Vector2(r.position.x + 2, r.end.y - 5), c.title, small, Color.WHITE if i == at else Color(ink, 0.85), r.size.x - 4, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(f.position.x + 24, f.end.y - 18), "D-pad or stick  Move       A  Take it       LB RB  Next group       B  Close       Mouse: click a part, right click closes", 16, Color(ink, 0.65))

## Photographs every part once, one per frame, in a small world of its own.
func _make_pictures() -> void:
	if _busy or DisplayServer.get_name() == "headless" or _style == WorldLook.now: return
	_busy = true; _style = WorldLook.now;
	var v := SubViewport.new(); v.own_world_3d = true; v.transparent_bg = true; v.msaa_3d = Viewport.MSAA_4X; v.size = Vector2i(256, 176); v.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(v)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0, 0); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.85, 0.9, 1.0); env.ambient_light_energy = 0.55
	var c := Camera3D.new(); c.fov = 24.0; c.environment = env; v.add_child(c); var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, 20, 0); sun.light_energy = 1.1; v.add_child(sun)
	for q: Dictionary in cells:
		var b := Built.new(); b.player = builder.game.player; b.setup(q.id, Transform3D(Basis(Vector3.UP, PI if q.id.begins_with("tank") else 0.0), Vector3(0, -500, 0)), true); v.add_child(b); b.build()
		var box := b.global_transform * b.box; var way := Vector3(0.62, 0.5, 1.0).normalized(); c.look_at_from_position(box.get_center() + way * maxf(box.size.length() * 0.5, 0.2) / sin(deg_to_rad(c.fov / 2)) * 0.95, box.get_center())
		v.render_target_update_mode = SubViewport.UPDATE_ONCE; await RenderingServer.frame_post_draw
		if not is_inside_tree(): return
		pictures[q.id] = ImageTexture.create_from_image(v.get_texture().get_image()); b.free()
	v.queue_free(); _busy = false
