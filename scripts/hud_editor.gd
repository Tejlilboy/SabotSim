class_name HudEditor
extends CanvasLayer
## Move, resize and hide the HUD parts, with the mouse or the controller. The game is paused behind it.

const NEAR := 9.0          # snaps within this many units of the 1600 x 900 screen
const EDGE := 24.0
const GRIP := 13.0
var hud: SabotHud
var menu: GameMenu
var chosen := "sense"
var held := false          ## controller: the part follows the stick
var _c := Control.new()
var _before := {}          # what B returns to
var _raw := Rect2()        # where the hand is, before snapping
var _drag := ""            # mouse: "move", or a corner as "00", "10", "01", "11"
var _lines := []           # snap lines to show: [vertical?, place]
var _stick_free := true
var font: Font = load("res://fonts/ChakraPetch.ttf")

func setup(h: SabotHud, m: GameMenu) -> void:
	hud = h; menu = m; layer = 6; process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_c); _c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _c.mouse_filter = Control.MOUSE_FILTER_STOP; _c.draw.connect(_paint); _c.gui_input.connect(_mouse); hide()

func open() -> void:
	menu.hide(); show(); hud.editing = true; held = false; _drag = ""; _lines = []; _stick_free = false
	if not hud.shown(chosen): chosen = "sense"

func close() -> void:
	if held: cancel()
	hud.editing = false; hud.holding = false; HudLayout.save(); hide(); menu.show(); menu.show_page("hud")

# --- the parts ------------------------------------------------------------------------------------------------------
func screen() -> Vector2: return hud.get_viewport().get_visible_rect().size
func rect(id: String) -> Rect2: var c: Control = hud.parts[id]; return Rect2(c.position, c.size * c.scale)
func _size_of(id: String, size: float) -> Vector2: return Vector2(1, 9.0 / 16.0) * screen().x * size if id == "sense" else (hud.parts[id] as Control).size * size

func grab() -> void:
	_before = HudLayout.of(hud.look, chosen).duplicate(); _before.changed = HudLayout.changed(hud.look, chosen); _raw = rect(chosen); held = true; hud.holding = true

func let_go() -> void: held = false; _drag = ""; hud.holding = false; _lines = []; HudLayout.save()

func cancel() -> void:
	var on: bool = HudLayout.of(hud.look, chosen).on
	if _before.changed: HudLayout.put(hud.look, chosen, {"x": _before.x, "y": _before.y, "size": _before.size})
	else: HudLayout.reset(hud.look, chosen); HudLayout.put(hud.look, chosen, {"on": on})
	held = false; _drag = ""; hud.holding = false; _lines = []

func toggle(id := chosen) -> void: HudLayout.put(hud.look, id, {"on": not hud.shown(id)}); HudLayout.save()
func normal() -> void: HudLayout.reset(hud.look, chosen); HudLayout.save()

func next(d: int) -> void: var all: Array = HudLayout.PARTS.keys(); chosen = all[posmod(all.find(chosen) + d, all.size())]

## Goes to the nearest part in the direction of the stick.
func look_for(way: Vector2) -> void:
	var from := rect(chosen).get_center(); var best := INF; var to := chosen
	for id: String in HudLayout.PARTS:
		var d := rect(id).get_center() - from
		if id == chosen or d.length() < 1.0 or way.dot(d.normalized()) < 0.5: continue
		var cost := d.length() * (2.0 - way.dot(d.normalized())); if cost < best: best = cost; to = id
	chosen = to

## Puts a part at a place on the screen with a size, inside the screen. With snapping it lines up with edges, the middle and other parts.
func place(id: String, at: Vector2, size: float, snap := true) -> void:
	var lim := HudLayout.limits(id); size = clampf(size, lim.x, lim.y); var s := screen(); var box := _size_of(id, size); _lines = []
	at = at.clamp(Vector2.ZERO, (s - box).max(Vector2.ZERO))
	if snap:
		for i in 2:
			var marks := [EDGE, s[i] / 2, s[i] - EDGE]
			for o: String in HudLayout.PARTS:
				if o != id and hud.shown(o): var r := rect(o); marks.append_array([r.position[i], r.get_center()[i], r.end[i]])
			var best := NEAR; var move := 0.0; var line := 0.0
			for m: float in marks:
				for own: float in [0.0, box[i] / 2, box[i]]: if absf(m - at[i] - own) < best: best = absf(m - at[i] - own); move = m - at[i] - own; line = m
			if best < NEAR: at[i] += move; _lines.append([i == 0, line])
		at = at.clamp(Vector2.ZERO, (s - box).max(Vector2.ZERO))
	var room := s - box; HudLayout.put(hud.look, id, {"x": at.x / room.x if room.x > 1.0 else 0.5, "y": at.y / room.y if room.y > 1.0 else 0.5, "size": size})

# --- mouse ----------------------------------------------------------------------------------------------------------
func _corner(at: Vector2) -> String:
	var r := rect(chosen)
	for c: String in ["00", "10", "01", "11"]: if at.distance_to(r.position + r.size * Vector2(int(c[0]), int(c[1]))) < GRIP * 1.3: return c
	return ""

func _mouse(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if not e.pressed:
			if _drag: let_go()
			return
		var c := _corner(e.position)
		if c: grab(); _drag = c; return
		var hit := ""; var small := INF
		for id: String in HudLayout.PARTS: var r := rect(id); if r.grow(4).has_point(e.position) and r.get_area() < small: small = r.get_area(); hit = id
		if hit: chosen = hit; grab(); _drag = "move"
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		for id: String in HudLayout.PARTS: if rect(id).has_point(e.position): chosen = id; toggle(); return
	elif e is InputEventMouseMotion and _drag:
		if _drag == "move": _raw.position += e.relative; place(chosen, _raw.position, HudLayout.of(hud.look, chosen).size); return
		# the opposite corner stays where it is, the shape stays the same
		var k := Vector2(int(_drag[0]), int(_drag[1])); var fixed := _raw.position + _raw.size * (Vector2.ONE - k); var d: Vector2 = ((e.position as Vector2) - fixed) * (k * 2.0 - Vector2.ONE)
		var grow := maxf(d.x / _raw.size.x, d.y / _raw.size.y); var lim := HudLayout.limits(chosen); var size := clampf(float(_before.size) * grow, lim.x, lim.y)
		place(chosen, fixed - _size_of(chosen, size) * (Vector2.ONE - k), size, false)

# --- controller and keys --------------------------------------------------------------------------------------------
func _input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventMouse: return
	get_viewport().set_input_as_handled()
	if not e.is_pressed() or e.is_echo(): return
	if e is InputEventJoypadButton: _do({JOY_BUTTON_A: "take", JOY_BUTTON_B: "back", JOY_BUTTON_X: "hide", JOY_BUTTON_Y: "normal", JOY_BUTTON_LEFT_SHOULDER: "last", JOY_BUTTON_RIGHT_SHOULDER: "next", JOY_BUTTON_START: "done"}.get(e.button_index, ""))
	elif e is InputEventKey: _do({KEY_ENTER: "take", KEY_SPACE: "take", KEY_ESCAPE: "back", KEY_H: "hide", KEY_R: "normal", KEY_TAB: "next"}.get(e.physical_keycode, ""))

func _do(what: String) -> void:
	match what:
		"take":
			if held: let_go()
			else: grab()
		"back":
			if held or _drag: cancel()
			else: close()
		"done":
			if held: let_go()
			close()
		"hide": toggle()
		"normal": if not held: normal()
		"next": if not held: next(1)
		"last": if not held: next(-1)

func _process(dt: float) -> void:
	if not visible: return
	_c.queue_redraw()
	var l := SabotGait.shape(Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)), 0.18); var r := SabotGait.shape(Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)), 0.18)
	var pad := Vector2(float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT)), float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP)))
	pad += Vector2(float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)), float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP)))
	if held and not _drag: step(dt, l * absf(l.length()) * 900.0 + pad * 90.0, r.x if absf(r.x) > absf(r.y) else -r.y); return
	var way := l + pad
	if way.length() < 0.4: _stick_free = true
	elif _stick_free and not _drag: _stick_free = false; look_for(way.normalized())

## Left stick moves, right stick resizes around the middle.
func step(dt: float, move: Vector2, grow: float) -> void:
	if move == Vector2.ZERO and grow == 0.0: return
	var size: float = HudLayout.of(hud.look, chosen).size
	if grow != 0.0:
		var lim := HudLayout.limits(chosen); var mid := _raw.get_center(); size = clampf(size * exp(grow * dt * 1.1), lim.x, lim.y); _raw.size = _size_of(chosen, size); _raw.position = mid - _raw.size / 2
	_raw.position = (_raw.position + move * dt).clamp(-_raw.size * 0.2, screen() - _raw.size * 0.8); place(chosen, _raw.position, size)

# --- picture --------------------------------------------------------------------------------------------------------
func _paint() -> void:
	var s := _c.size; var red := SabotHud.RED
	_c.draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.04, 0.06, 0.28))
	for l: Array in _lines:
		if l[0]: _c.draw_dashed_line(Vector2(l[1], 0), Vector2(l[1], s.y), Color(0.3, 0.85, 1.0, 0.9), 2.0, 10.0)
		else: _c.draw_dashed_line(Vector2(0, l[1]), Vector2(s.x, l[1]), Color(0.3, 0.85, 1.0, 0.9), 2.0, 10.0)
	for id: String in HudLayout.PARTS:
		var r := rect(id).grow(3); var me := id == chosen
		_c.draw_rect(r, Color(1, 1, 1, 0.9 if me else 0.35), false, 3.0 if me else 1.5)
		if not me: continue
		if held: _c.draw_rect(r, Color(0.3, 0.85, 1.0, 0.16))
		for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]: _c.draw_circle(r.position + r.size * k, GRIP * 0.62, red, true, -1.0, true); _c.draw_arc(r.position + r.size * k, GRIP * 0.62, 0, TAU, 20, Color.WHITE, 2.0, true)
		var size: float = HudLayout.of(hud.look, id).size; var t := "%s   %d%%%s" % [HudLayout.PARTS[id], roundi(size * 100), "" if hud.shown(id) else "   hidden"]
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 24; var at := Vector2(clampf(r.position.x, 4, s.x - w - 4), r.position.y - 38 if r.position.y > 44 else r.end.y + 8)
		_c.draw_rect(Rect2(at, Vector2(w, 30)), red); _c.draw_string(font, at + Vector2(12, 21), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	# the buttons, in the middle where no part sits by default
	var keys := [["A", "Put down" if held else "Pick up"], ["Left stick", "Move" if held else "Choose"], ["Right stick", "Resize"], ["X", "Show, hide"], ["Y", "Back to normal"], ["B", "Cancel" if held else "Done"]]
	var b := Rect2(s.x / 2 - 250, s.y * 0.30, 500, 214)
	if (held or _drag) and b.intersects(rect(chosen)): return      # never in the way of what he is moving
	_c.draw_rect(b, Color(SabotHud.PAPER, 0.93)); _c.draw_rect(Rect2(b.position, Vector2(b.size.x, 3)), red)
	_c.draw_string(font, b.position + Vector2(22, 36), "Move and resize", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, red); _c.draw_string(font, b.position + Vector2(250, 36), SabotHud.STYLES[hud.look].name + " style", HORIZONTAL_ALIGNMENT_RIGHT, 228, 17, Color(SabotHud.INK, 0.7))
	for i in keys.size():
		var at := b.position + Vector2(22 + (i % 2) * 240, 74 + i / 2 * 32); _c.draw_string(font, at, keys[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, SabotHud.INK); _c.draw_string(font, at + Vector2(96, 0), keys[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(SabotHud.INK, 0.75))
	_c.draw_line(b.position + Vector2(22, 158), b.position + Vector2(478, 158), Color(SabotHud.INK, 0.15), 1.0)
	_c.draw_string(font, b.position + Vector2(22, 180), "Mouse: drag a part, drag a corner to resize, right-click to hide.", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(SabotHud.INK, 0.75)); _c.draw_string(font, b.position + Vector2(22, 201), "Keys: Tab, Enter, arrows, H to hide, R to reset, Esc when done.", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(SabotHud.INK, 0.75))
