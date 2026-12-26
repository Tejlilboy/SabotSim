class_name GameMenu
extends CanvasLayer
## Pause menu: fast travel, resets, settings and help. Works with controller, keyboard and mouse.
## Controller: stick or D-pad moves, left and right change a setting, A chooses, B goes back, Menu closes.

const FIRST_WAIT := 0.35      # holding a direction: first pause, then steps
const NEXT_WAIT := 0.09
var game: Sandbox
var page := ""
var _panel := PanelContainer.new()
var _box := StyleBoxFlat.new()
var _shade := ColorRect.new()
var _foot := Control.new()      # what the buttons do, at the bottom of the panel
var _side := MenuSide.new()     # map and explanations, right of the panel
var _slide := 1.0
const WIDE := 500.0
const LEFT := 70.0
var _pages := {}    # name -> {"box", "parent", "rows": [{"node", "text", "change", "to"}]}
var _building := ""
var _held := Vector2i.ZERO
var _wait := 0.0
var _move := AudioStreamPlayer.new()
var _press := AudioStreamPlayer.new()

func setup(g: Sandbox) -> void:
	game = g; layer = 5; process_mode = Node.PROCESS_MODE_ALWAYS
	for s: Array in [[_move, "ui_move"], [_press, "ui_press"]]: s[0].stream = load("res://sounds/%s.wav" % s[1]); s[0].bus = "Interface"; s[0].volume_db = -8; add_child(s[0])
	var blur := ShaderMaterial.new(); blur.shader = load("res://shaders/menu_blur.gdshader"); _shade.material = blur; _shade.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(_shade)
	_side.menu = self; add_child(_side); _side.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.border_width_top = 4; _box.set_content_margin_all(26); _box.content_margin_bottom = 58; _panel.add_theme_stylebox_override("panel", _box); add_child(_panel)
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE; _foot.draw.connect(_draw_foot); add_child(_foot)
	_build()
	hide()

func _build() -> void:
	for k: String in _pages: _pages[k].box.queue_free()
	_pages = {}
	_box.bg_color = Color(SabotHud.PAPER, 0.94); _box.shadow_color = Color(0, 0, 0, 0.35); _box.shadow_size = 24; _box.border_color = SabotHud.RED
	_main_page(); _settings_page(); _display_page(); _sound_page(); _play_page(); _help_page(); _build_page(); _physics_page(); _hud_page(); _battle_page()

func _main_page() -> void:
	_page("main", "Sabot Simulator")
	_button("Continue", close)
	_title("Go to", 18)
	for i in Sandbox.ZONES.size(): _button(Sandbox.ZONES[i].title, func() -> void: game.travel(i); close())
	_title("Put back", 18)
	_button("This zone", func() -> void: game.reset_zone(); close())
	_button("Everything", func() -> void: game.reset_all(); close())
	_title("Sandbox", 18)
	_link("Battle", "battle"); _link("Build", "build"); _link("Physics", "physics"); _link("Settings", "settings")
	_button("Quit", func() -> void: game.remember(); game.get_tree().quit())

func _battle_page() -> void:
	_page("battle", "Battle", "main"); var b := game.battle
	_option(func() -> String: return "Mission: " + Battle.MISSIONS[b.mission].name, func(d: int) -> void: if not b.running: b.mission = _next(Battle.MISSIONS.keys(), b.mission, d))
	_option(func() -> String: return "Difficulty: " + Battle.level().name, func(d: int) -> void: Settings.change("battle_level", _next(Battle.LEVELS.keys(), Settings.value("battle_level"), d)))
	_button("Start the mission", func() -> void: game.travel(game.zones.find(b.zone)); close(); b.start())
	_act(func() -> String: return "Stop the mission" if b.running else "No mission running", b.stop)
	var l := _label("", 17, Color(SabotHud.INK, 0.8)); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size = Vector2(WIDE - 52, 200); _pages["battle"].box.add_child(l); _pages["battle"].brief = l

func _build_page() -> void:
	_page("build", "Build", "main"); var b := game.builder
	_act(func() -> String: return "Leave build mode" if b.active else "Start building", func() -> void: close(); (b.stop if b.active else b.start).call())
	_title("Layouts", 18)
	_option(func() -> String: var n := Builder.count(b.path(b.slot)); return "Slot %d: %s" % [b.slot, "empty" if n < 0 else "%d things" % n], func(d: int) -> void: b.slot = posmod(b.slot - 1 + d, Builder.SLOTS) + 1; _said = "")
	_act(func() -> String: return _ask("save", "Save what is on the map here", "Slot %d is used. Press again to replace it" % b.slot), _save_layout)
	_act(func() -> String: return _ask("load", "Load this slot", "This replaces what you built. Press again"), _load_layout)
	_act(func() -> String: return _ask("clear", "Remove everything I built", "Press again to remove %d things" % b.things.size()), _clear_layout)
	var l := _label("", 17, Color(SabotHud.INK, 0.75)); _pages["build"].box.add_child(l); _pages["build"].note = l

func _save_layout() -> void:
	var b := game.builder
	if Builder.count(b.path(b.slot)) >= 0 and not _sure_of("save"): return
	_said = "Saved in slot %d" % b.slot if b.write_to(b.path(b.slot)) else "Could not save"

func _load_layout() -> void:
	var b := game.builder
	if Builder.count(b.path(b.slot)) < 0: _said = "Slot %d is empty" % b.slot; return
	if b.things.size() > 0 and not _sure_of("load"): return
	b.read_from(b.path(b.slot)); _said = "Loaded slot %d" % b.slot

func _clear_layout() -> void:
	var b := game.builder
	if b.things.size() > 0 and not _sure_of("clear"): return
	b.clear(); _said = "Removed"

# deleting and replacing need a second press
var _asking := ""
var _said := ""
func _sure_of(what: String) -> bool:
	if _asking == what: _asking = ""; return true
	_asking = what; return false
func _ask(what: String, plain: String, warning: String) -> String: return warning if _asking == what else plain

func _physics_page() -> void:
	_page("physics", "Physics", "main"); var g := game; var gel: Dictionary = game.player.gun.t.gel
	_title("World", 18)
	_option(func() -> String: return "Gravity: " + Sandbox.GRAVITY[g.pull][0], func(d: int) -> void: g.set_pull(posmod(g.pull + d, Sandbox.GRAVITY.size())))
	_range("Own gravity", 0.0, 2.0, 0.05, func() -> float: return Settings.value("own_pull"), g.set_own_pull, func(v: float) -> String: return "%d%%" % roundi(v * 100))
	_range("Wind", 0.0, 12.0, 1.0, func() -> float: return g.wind, func(v: float) -> void: g.set_wind(v, g.wind_to), func(v: float) -> String: return "%d m/s" % roundi(v))
	_option(func() -> String: return "Wind blows " + Sandbox.WINDS[g.wind_to], func(d: int) -> void: g.set_wind(g.wind, g.wind_to + d))
	_option(func() -> String: return "Time: %d%%" % roundi(g.time * 100), func(d: int) -> void: g.set_time(Sandbox.TIMES[posmod(Sandbox.TIMES.find(g.time) + d, Sandbox.TIMES.size())]))
	_title("Gel", 18)
	_range("Size", 4.0, 20.0, 0.5, func() -> float: return gel.diameter_mm, func(v: float) -> void: g.set_gel("diameter_mm", v), func(v: float) -> String: return "%.1f mm" % v)
	_range("Speed", 10.0, 90.0, 5.0, func() -> float: return gel.muzzle_speed_m_s, func(v: float) -> void: g.set_gel("muzzle_speed_m_s", v), func(v: float) -> String: return "%d m/s" % roundi(v))
	_range("Bounce", 0.0, 0.95, 0.05, func() -> float: return gel.bounce, func(v: float) -> void: g.set_gel("bounce", v), func(v: float) -> String: return "%d%%" % roundi(v * 100))
	_option(func() -> String: return "On a hard hit: " + ("bursts" if gel.burst_speed_m_s < 100 else "bounces"), func(_d: int) -> void: g.set_gel("burst_speed_m_s", 12.0 if gel.burst_speed_m_s > 100 else 9999.0))
	_option(func() -> String: return "Heavy round: " + _yes(g.player.gun.heavy), func(_d: int) -> void: g.player.gun.heavy = not g.player.gun.heavy)
	_button("Back to normal", g.normal_physics)

func _settings_page() -> void:
	_page("settings", "Settings", "main")
	_link("Display", "display"); _link("HUD", "hud"); _link("Sound", "sound"); _link("Gameplay", "play"); _link("Help and controls", "help")

func _display_page() -> void:
	_page("display", "Display", "settings")
	_title("World", 18)
	_option(func() -> String: return "World style: " + WorldLook.STYLES[WorldLook.now].name, func(d: int) -> void: game.set_style(_next(WorldLook.STYLES.keys(), WorldLook.now, d)))
	_option(func() -> String: return "Sabot's skin: " + ("Camo" if game.player.skin == "camo" else "Red and white"), func(d: int) -> void: game.player.set_skin(_next(SabotRig.SKINS.keys(), game.player.skin, d)))
	_option(func() -> String: return "Aim arc: " + _yes(game.player.show_arc), func(_d: int) -> void: game.player.show_arc = not game.player.show_arc)
	_title("Screen", 18)
	_switch("Full screen", "fullscreen"); _switch("V-sync", "vsync")
	_option(func() -> String: return "Frame limit: %d" % Settings.value("limit"), func(d: int) -> void: Settings.change("limit", Sandbox.LIMITS[posmod(Sandbox.LIMITS.find(int(Settings.value("limit"))) + d, Sandbox.LIMITS.size())]); game.apply_screen())
	_option(func() -> String: return "Smooth edges: " + ["off", "2x", "4x", "8x"][Settings.value("smooth")], func(d: int) -> void: Settings.change("smooth", posmod(int(Settings.value("smooth")) + d, 4)); game.apply_screen())
	_switch("Show frame rate", "fps")

func _hud_page() -> void:
	_page("hud", "HUD", "settings")
	_option(func() -> String: return "HUD style: " + SabotHud.STYLES[SabotHud.look].name, func(d: int) -> void: set_hud(_next(SabotHud.STYLES.keys(), SabotHud.look, d)))
	_button("Move and resize parts", func() -> void: game.hud_editor.open())
	_title("Shown in this style", 18)
	for id: String in HudLayout.PARTS: _option(func() -> String: return "%s: %s" % [HudLayout.PARTS[id], _yes(game.hud.shown(id))], func(_d: int) -> void: HudLayout.put(SabotHud.look, id, {"on": not game.hud.shown(id)}))
	_title("Layout", 18)
	_act(func() -> String: return _ask("hud", "Reset layout", "Press again to reset the %s layout" % SabotHud.STYLES[SabotHud.look].name), func() -> void: if _sure_of("hud"): HudLayout.reset(SabotHud.look); HudLayout.save())

func set_hud(id: String) -> void: Settings.change("hud", id); SabotHud.use(id); restyle()

func _play_page() -> void:
	_page("play", "Gameplay", "settings")
	_title("World", 18)
	_option(func() -> String: return "Gravity: " + Sandbox.GRAVITY[game.pull][0], func(d: int) -> void: game.set_pull(posmod(game.pull + d, Sandbox.GRAVITY.size())))
	_option(func() -> String: return "Heavy round: " + _yes(game.player.gun.heavy), func(_d: int) -> void: game.player.gun.heavy = not game.player.gun.heavy)
	_title("Driving", 18)
	_option(func() -> String: return "Front tool: " + ("Gripper arm" if game.player.arm_fitted else "Cannon"), func(_d: int) -> void: game.player.set_tool(not game.player.arm_fitted))
	_option(func() -> String: return "Feel: " + game.player.feel.capitalize(), func(_d: int) -> void: game.player.feel = "arcade" if game.player.feel == "real" else "real"; game.player.gait.set_feel(game.player.feel))
	_slider("Aim speed", func() -> float: return Settings.value("aim_speed"), func(v: float) -> void: Settings.change("aim_speed", v))
	_switch("Flip aim up and down", "invert"); _switch("Controller rumble", "rumble")

func _help_page() -> void:
	_page("help", "Help and controls", "settings")
	var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 34); g.add_theme_constant_override("v_separation", 2); _pages["help"].box.add_child(g)
	for r: Array in [["", "Xbox controller", "Keyboard and mouse"]] + Sandbox.CONTROLS:
		for i in 3: g.add_child(_label(r[i], 18, SabotHud.RED if r[0] == "" else (SabotHud.INK if i == 0 else Color(SabotHud.INK, 0.72))))

func _sound_page() -> void:
	_page("sound", "Sound", "settings")
	_title("Volume", 18)
	for v: Array in Sound.VOLUMES: _slider(v[1], Sound.value.bind(v[0]), func(to: float) -> void: Sound.change(v[0], to))
	_title("Cannon shot", 18)
	_option(func() -> String: return "Shot: " + ShotSound.STYLES[Sound.style], func(d: int) -> void: Sound.style = _next(ShotSound.STYLES.keys(), Sound.style, d); game.player.gun.sound.fire())
	for v: Array in Sound.SHOT: _slider(v[1], Sound.value.bind(v[0]), func(to: float) -> void: Sound.change(v[0], to))
	_button("Fire a test shot", func() -> void: game.player.gun.sound.fire())
	_button("Back to normal", func() -> void: Sound.reset(); Sound._apply())

static func _yes(v: bool) -> String: return "on" if v else "off"
static func _next(all: Array, now: String, d: int) -> String: return all[posmod(all.find(now) + d, all.size())]

# --- building blocks -------------------------------------------------------------------------------------------------
func _page(id: String, title: String, parent := "") -> void:
	var b := VBoxContainer.new(); b.add_theme_constant_override("separation", 3); b.hide(); _panel.add_child(b)
	_building = id; _pages[id] = {"box": b, "parent": parent, "rows": []}; _title(title, 34)
	if parent: _button("Back", back)

func _title(t: String, size: int) -> void:
	var l := _label(t if size > 20 else t.to_upper(), size if size > 20 else 13, SabotHud.INK if size > 20 else Color(SabotHud.RED, 1.0))
	if size <= 20: l.custom_minimum_size.y = 24; l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_pages[_building].box.add_child(l)

func _label(t: String, size: int, color: Color) -> Label:
	var l := Label.new(); l.text = t; var s := LabelSettings.new(); s.font = load("res://fonts/ChakraPetch.ttf"); s.font_size = size; s.font_color = color; l.label_settings = s; return l

func _row(b: MenuRow, text: Callable, change := Callable()) -> void:
	b.custom_minimum_size = Vector2(WIDE - 52, 34); b.mouse_entered.connect(func() -> void: if visible: b.grab_focus()); b.choice = change.is_valid()
	_pages[_building].box.add_child(b); _pages[_building].rows.append({"node": b, "text": text, "change": change, "to": ""})

func _button(text: String, act: Callable) -> void:
	var b := MenuRow.new(); b.pressed.connect(func() -> void: _press.play(); act.call(); refresh())
	_row(b, func() -> String: return text)

## Like a button, but its text can change.
func _act(text: Callable, act: Callable) -> void:
	var b := MenuRow.new(); b.pressed.connect(func() -> void: _press.play(); act.call(); refresh()); _row(b, text)

## Slider over real numbers.
func _range(text: String, low: float, high: float, step: float, read: Callable, write: Callable, show_as: Callable) -> void:
	var s := MenuSlider.new(); s.read = func() -> float: return clampf(inverse_lerp(low, high, read.call()), 0.0, 1.0)
	s.write = func(v: float) -> void: write.call(snappedf(lerpf(low, high, v), step))
	s.words = func(_v: float) -> String: return show_as.call(read.call())
	_row(s, func() -> String: return text, func(d: int) -> void: write.call(clampf(snappedf(read.call() + d * step, step), low, high)))

func _link(text: String, to: String) -> void:
	_button(text, show_page.bind(to)); _pages[_building].rows[-1].to = to; _pages[_building].rows[-1].node.leads = true

func _switch(text: String, key: String) -> void:
	_option(func() -> String: return "%s: %s" % [text, _yes(Settings.on(key))], func(_d: int) -> void: Settings.change(key, not Settings.on(key)); game.apply_screen())

## A setting with a few choices: A steps on, left and right go both ways.
func _option(text: Callable, change: Callable) -> void:
	var b := MenuRow.new(); b.pressed.connect(func() -> void: _press.play(); change.call(1); refresh())
	_row(b, func() -> String: return "%s" % text.call(), change)

func _slider(text: String, read: Callable, write: Callable) -> void:
	var s := MenuSlider.new(); s.read = read; s.write = write
	_row(s, func() -> String: return text, func(d: int) -> void: s.nudge(d * 0.05))

# --- showing ---------------------------------------------------------------------------------------------------------
func refresh() -> void:
	if _pages.has(page):
		for r: Dictionary in _pages[page].rows: r.node.text = r.text.call(); r.node.queue_redraw()
		if page == "battle":
			var best := {"sweep": "district", "deathmatch": "deathmatch", "stand": "stand"}[game.battle.mission] as String; var v := Scores.best(best)
			_pages.battle.brief.text = "%s%s\n\nHit tanks from the side or from behind: the front is thick. Red barrels hurt them too. Alleys are too narrow for a tank, and green pads repair your armor." % [Battle.MISSIONS[game.battle.mission].brief, "\nBest: " + (CourseZone.clock(v) if best == "district" else ("wave %d" % int(v) if best == "stand" else "%d points" % int(v))) if v > 0 else ""]
		if _pages[page].has("note"): _pages[page].note.text = _said

func show_page(id: String) -> void:
	var from := page; page = id; _asking = ""; _said = ""
	for k: String in _pages: _pages[k].box.visible = k == id
	refresh()
	_slide = 0.0; _settle(); (_shade.material as ShaderMaterial).set_shader_parameter("clear", 1.0 if id in ["hud", "display"] else 0.0)     # here he must see what he changes
	var rows: Array = _pages[id].rows; var to: Button = rows[0].node
	for r: Dictionary in rows: if from and r.to == from: to = r.node      # coming back: stay on the row he came from
	to.grab_focus()

## New colors after a change of world style. Stays on the same row.
func restyle() -> void:
	var at: int = _pages[page].rows.find(_current()) if _pages.has(page) else 0
	_build()
	if not visible: return
	var keep_page := page; page = ""; show_page(keep_page); _pages[page].rows[maxi(at, 0)].node.grab_focus()

func open(at := "main") -> void:
	show(); Engine.time_scale = 1.0; game.limit_frames(true); get_tree().paused = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; page = ""; show_page(at)
	_held = _direction(); _wait = FIRST_WAIT     # a stick already held while walking does not move the menu at once
	Input.stop_joy_vibration(0)

func close() -> void:
	Sound.save(); game.remember(); hide(); game.set_time(game.time); game.limit_frames(); get_tree().paused = false
	if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func back() -> void:
	if page == "main": close()
	else: _press.play(); Sound.save(); show_page(_pages[page].parent)

## The panel stands at the left, in the middle of the height, and glides in when a page opens.
func _settle() -> void:
	_panel.reset_size(); var s := get_viewport().get_visible_rect().size; var e := 1.0 - pow(1.0 - _slide, 3.0)
	_panel.position = Vector2(LEFT - 26.0 * (1.0 - e), maxf((s.y - _panel.size.y) / 2, 0.0)); _panel.modulate.a = lerpf(0.2, 1.0, e)
	_foot.position = _panel.position + Vector2(26, _panel.size.y - 46); _foot.size = Vector2(_panel.size.x - 52, 32); _foot.modulate.a = e; _foot.queue_redraw(); _side.queue_redraw()

func _draw_foot() -> void:
	var f: Font = load("res://fonts/ChakraPetch.ttf"); var x := 0.0; var r := _current() if visible and _pages.has(page) else {}
	_foot.draw_line(Vector2.ZERO, Vector2(_foot.size.x, 0), Color(SabotHud.INK, 0.14), 1.0)
	var keys := [["A", "Change" if r and r.change.is_valid() else "Choose", Color(0.20, 0.55, 0.28)], ["B", "Back" if page != "main" else "Close", Color(0.72, 0.17, 0.15)]]
	for k: Array in keys:
		_foot.draw_circle(Vector2(x + 11, 20), 11, k[2], true, -1.0, true); _foot.draw_string(f, Vector2(x, 25), k[0], HORIZONTAL_ALIGNMENT_CENTER, 22, 14, Color.WHITE)
		_foot.draw_string(f, Vector2(x + 29, 25), k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(SabotHud.INK, 0.75)); x += 48 + f.get_string_size(k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	if r and r.change.is_valid(): _foot.draw_string(f, Vector2(x, 25), "<  >   Adjust", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(SabotHud.INK, 0.75))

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
			JOY_BUTTON_START, JOY_BUTTON_BACK: close()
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
	if way.y != 0: _asking = ""; refresh(); rows[posmod(rows.find(r) + way.y, rows.size())].node.grab_focus(); _move.play()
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
	_slide = minf(_slide + dt / 0.16, 1.0); _settle()
	var way := _direction()
	if way == Vector2i.ZERO: _held = way; return
	if way != _held: _held = way; _wait = FIRST_WAIT; _step(way); return
	_wait -= dt
	if _wait <= 0.0: _wait = NEXT_WAIT; _step(way)
