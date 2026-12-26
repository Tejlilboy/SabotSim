class_name GameMenu
extends CanvasLayer
## Pause menu: fast travel, resets, settings and the sound page. Works with controller, keyboard and mouse.
## Controller: stick or D-pad moves, left and right change a setting, A chooses, B goes back, Menu closes.

const FIRST_WAIT := 0.35      # holding a direction: first pause, then steps
const NEXT_WAIT := 0.09
var game: Sandbox
var page := ""
var _panel := PanelContainer.new()
var _shade := ColorRect.new()
var _pages := {}    # name -> {"box", "rows": [{"node", "text", "change"}]}
var _building := ""
var _held := Vector2i.ZERO
var _wait := 0.0
var _move := AudioStreamPlayer.new()
var _press := AudioStreamPlayer.new()

func setup(g: Sandbox) -> void:
	game = g; layer = 5; process_mode = Node.PROCESS_MODE_ALWAYS
	for s: Array in [[_move, "ui_move"], [_press, "ui_press"]]: s[0].stream = load("res://sounds/%s.wav" % s[1]); s[0].bus = "Interface"; s[0].volume_db = -8; add_child(s[0])
	_shade.color = Color(0.05, 0.06, 0.08, 0.45); _shade.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(_shade)
	var box := StyleBoxFlat.new(); box.bg_color = Color(0.97, 0.97, 0.96, 0.97); box.border_color = SabotHud.RED; box.border_width_top = 4; box.set_content_margin_all(26)
	_panel.add_theme_stylebox_override("panel", box); add_child(_panel)
	_main_page(); _sound_page()
	hide()

func _main_page() -> void:
	_page("main", "Sabot Simulator")
	_button("Continue", close)
	_title("Go to", 18)
	for i in Sandbox.ZONES.size(): _button(Sandbox.ZONES[i].title, func() -> void: game.travel(i); close())
	_title("Put back", 18)
	_button("This zone", func() -> void: game.reset_zone(); close())
	_button("Everything", func() -> void: game.reset_all(); close())
	_title("Settings", 18)
	_button("Sound", show_page.bind("sound"))
	_option(func() -> String: return "Gravity: " + Sandbox.GRAVITY[game.pull][0], func(d: int) -> void: game.set_pull(posmod(game.pull + d, Sandbox.GRAVITY.size())))
	_option(func() -> String: return "Feel: " + game.player.feel.capitalize(), func(_d: int) -> void: game.player.feel = "arcade" if game.player.feel == "real" else "real"; game.player.gait.set_feel(game.player.feel))
	_option(func() -> String: return "Skin: " + game.player.skin.capitalize(), func(d: int) -> void: game.player.set_skin(_next(SabotRig.SKINS.keys(), game.player.skin, d)))
	_option(func() -> String: return "Aim arc: " + ("on" if game.player.show_arc else "off"), func(_d: int) -> void: game.player.show_arc = not game.player.show_arc)
	_button("Quit", func() -> void: game.get_tree().quit())

func _sound_page() -> void:
	_page("sound", "Sound")
	_button("Back", show_page.bind("main"))
	_title("Volume", 18)
	for v: Array in Sound.VOLUMES: _slider(v)
	_title("Cannon shot", 18)
	_option(func() -> String: return "Shot: " + ShotSound.STYLES[Sound.style], func(d: int) -> void: Sound.style = _next(ShotSound.STYLES.keys(), Sound.style, d); game.player.gun.sound.fire())
	for v: Array in Sound.SHOT: _slider(v)
	_button("Fire a test shot", func() -> void: game.player.gun.sound.fire())
	_button("Back to normal", func() -> void: Sound.reset(); Sound._apply())

static func _next(all: Array, now: String, d: int) -> String: return all[posmod(all.find(now) + d, all.size())]

# --- building blocks -------------------------------------------------------------------------------------------------
func _page(id: String, title: String) -> void:
	var b := VBoxContainer.new(); b.add_theme_constant_override("separation", 5); b.hide(); _panel.add_child(b)
	_building = id; _pages[id] = {"box": b, "rows": []}; _title(title, 30)

func _title(t: String, size: int) -> void:
	var l := Label.new(); l.text = t; var s := LabelSettings.new(); s.font = load("res://fonts/ChakraPetch.ttf"); s.font_size = size; s.font_color = SabotHud.RED if size > 20 else Color(0.35, 0.37, 0.40); l.label_settings = s; _pages[_building].box.add_child(l)

func _row(b: Button, text: Callable, change := Callable()) -> void:
	b.custom_minimum_size = Vector2(440, 36); b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", load("res://fonts/ChakraPetch.ttf")); b.add_theme_font_size_override("font_size", 19)
	for state: Array in [["normal", Color(0, 0, 0, 0.05)], ["hover", Color(0, 0, 0, 0.12)], ["pressed", Color(0.72, 0.07, 0.10, 0.35)], ["focus", Color(0, 0, 0, 0)]]:
		var s := StyleBoxFlat.new(); s.bg_color = state[1]; s.content_margin_left = 14; s.set_corner_radius_all(4)
		if state[0] == "focus": s.set_border_width_all(3); s.border_color = SabotHud.RED
		b.add_theme_stylebox_override(state[0], s)
	for c: String in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color"]: b.add_theme_color_override(c, SabotHud.INK)
	_pages[_building].box.add_child(b); _pages[_building].rows.append({"node": b, "text": text, "change": change})

func _button(text: String, act: Callable) -> void:
	var b := Button.new(); b.pressed.connect(func() -> void: _press.play(); act.call(); refresh())
	_row(b, func() -> String: return text)

## A setting with a few choices: A steps on, left and right go both ways.
func _option(text: Callable, change: Callable) -> void:
	var b := Button.new(); b.pressed.connect(func() -> void: _press.play(); change.call(1); refresh())
	_row(b, func() -> String: return "%s" % text.call(), change)

func _slider(v: Array) -> void:
	var s := MenuSlider.new(); s.read = Sound.value.bind(v[0]); s.write = func(to: float) -> void: Sound.change(v[0], to)
	_row(s, func() -> String: return v[1], func(d: int) -> void: s.nudge(d * 0.05))

# --- showing ---------------------------------------------------------------------------------------------------------
func refresh() -> void:
	if _pages.has(page):
		for r: Dictionary in _pages[page].rows: r.node.text = r.text.call(); r.node.queue_redraw()

func show_page(id: String) -> void:
	var from := page; page = id
	for k: String in _pages: _pages[k].box.visible = k == id
	refresh()
	_panel.reset_size(); _panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER); _panel.grow_horizontal = Control.GROW_DIRECTION_BOTH; _panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var rows: Array = _pages[id].rows; var to: Button = rows[0].node
	if from == "sound" and id == "main":
		for r: Dictionary in rows: if r.node.text == "Sound": to = r.node
	to.grab_focus()

func open() -> void:
	show(); get_tree().paused = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; page = ""; show_page("main")
	_held = _direction(); _wait = FIRST_WAIT     # a stick already held while walking does not move the menu at once
	Input.stop_joy_vibration(0)

func close() -> void:
	Sound.save(); hide(); get_tree().paused = false
	if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func back() -> void:
	if page == "main": close()
	else: _press.play(); Sound.save(); show_page("main")

# --- input -----------------------------------------------------------------------------------------------------------
func _input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventJoypadMotion: get_viewport().set_input_as_handled(); return    # read in _process instead
	if e is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if not e.pressed: return
		match e.button_index:
			JOY_BUTTON_A: _choose()
			JOY_BUTTON_B: back()
			JOY_BUTTON_START: close()
	elif e is InputEventKey and e.pressed:
		var way: Vector2i = {KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN, KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT}.get(e.keycode, Vector2i.ZERO)
		if way != Vector2i.ZERO: get_viewport().set_input_as_handled(); _step(way)
		elif e.physical_keycode == KEY_ESCAPE and not e.echo: get_viewport().set_input_as_handled(); back()

func _choose() -> void:
	var r := _current()
	if r: (r.node as Button).pressed.emit()

func _current() -> Dictionary:
	for r: Dictionary in _pages[page].rows: if r.node.has_focus(): return r
	return {}

func _step(way: Vector2i) -> void:
	var rows: Array = _pages[page].rows; var r := _current()
	if not r: rows[0].node.grab_focus(); return
	if way.y != 0: rows[posmod(rows.find(r) + way.y, rows.size())].node.grab_focus(); _move.play()
	elif r.change.is_valid(): r.change.call(way.x); refresh(); _move.play()

## Stick or D-pad of any connected controller, as one of four directions.
func _direction() -> Vector2i:
	for d: int in Input.get_connected_joypads() if Input.get_connected_joypads() else [0]:
		var v := Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
		v += Vector2(float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_LEFT)), float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_UP)))
		if v.length() > 0.5: return Vector2i(0, int(signf(v.y))) if absf(v.y) >= absf(v.x) else Vector2i(int(signf(v.x)), 0)
	return Vector2i.ZERO

func _process(dt: float) -> void:
	if not visible: return
	var way := _direction()
	if way == Vector2i.ZERO: _held = way; return
	if way != _held: _held = way; _wait = FIRST_WAIT; _step(way); return
	_wait -= dt
	if _wait <= 0.0: _wait = NEXT_WAIT; _step(way)
