class_name GameMenu
extends CanvasLayer
## Pause menu: fast travel, resets and the settings that exist so far. Works with controller, keyboard and mouse.

var game: Sandbox
var _panel := PanelContainer.new()
var _list := VBoxContainer.new()
var _shade := ColorRect.new()
var _first: Button
var _live := []     # [button, function that gives its text]

func setup(g: Sandbox) -> void:
	game = g; layer = 5; process_mode = Node.PROCESS_MODE_ALWAYS
	_shade.color = Color(0.05, 0.06, 0.08, 0.45); _shade.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(_shade)
	var box := StyleBoxFlat.new(); box.bg_color = Color(0.97, 0.97, 0.96, 0.97); box.border_color = SabotHud.RED; box.border_width_top = 4; box.set_content_margin_all(28)
	_panel.add_theme_stylebox_override("panel", box); add_child(_panel); _panel.add_child(_list); _list.add_theme_constant_override("separation", 6)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER); _panel.grow_horizontal = Control.GROW_DIRECTION_BOTH; _panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_title("Sabot Simulator", 30)
	_first = _button(func() -> String: return "Continue", close)
	_title("Go to", 18)
	for i in Sandbox.ZONES.size(): _button(func() -> String: return Sandbox.ZONES[i].title, func() -> void: game.travel(i); close())
	_title("Put back", 18)
	_button(func() -> String: return "This zone", func() -> void: game.reset_zone(); close())
	_button(func() -> String: return "Everything", func() -> void: game.reset_all(); close())
	_title("Settings", 18)
	_button(func() -> String: return "Gravity: " + Sandbox.GRAVITY[game.pull][0], func() -> void: game.set_pull((game.pull + 1) % Sandbox.GRAVITY.size()))
	_button(func() -> String: return "Feel: " + game.player.feel.capitalize(), func() -> void: game.player.feel = "arcade" if game.player.feel == "real" else "real"; game.player.gait.set_feel(game.player.feel))
	_button(func() -> String: return "Skin: " + game.player.skin.capitalize(), func() -> void:
		var s := SabotRig.SKINS.keys(); game.player.set_skin(s[(s.find(game.player.skin) + 1) % s.size()]))
	_button(func() -> String: return "Aim arc: " + ("on" if game.player.show_arc else "off"), func() -> void: game.player.show_arc = not game.player.show_arc)
	_button(func() -> String: return "Quit", func() -> void: game.get_tree().quit())
	hide()

func _title(t: String, size: int) -> void:
	var l := Label.new(); l.text = t; var s := LabelSettings.new(); s.font = load("res://fonts/ChakraPetch.ttf"); s.font_size = size; s.font_color = SabotHud.RED if size > 20 else Color(0.35, 0.37, 0.40); l.label_settings = s; _list.add_child(l)

func _button(text: Callable, act: Callable) -> Button:
	var b := Button.new(); b.custom_minimum_size = Vector2(380, 40); b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", load("res://fonts/ChakraPetch.ttf")); b.add_theme_font_size_override("font_size", 20)
	for state: Array in [["normal", Color(0, 0, 0, 0.05), SabotHud.INK], ["hover", Color(0, 0, 0, 0.12), SabotHud.INK], ["pressed", SabotHud.RED, Color.WHITE], ["focus", Color(0, 0, 0, 0), SabotHud.INK]]:
		var s := StyleBoxFlat.new(); s.bg_color = state[1]; s.content_margin_left = 14; s.set_corner_radius_all(4)
		if state[0] == "focus": s.set_border_width_all(3); s.border_color = SabotHud.RED
		b.add_theme_stylebox_override(state[0], s)
	for c: String in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(c, SabotHud.INK)
	b.pressed.connect(func() -> void: act.call(); refresh())
	_list.add_child(b); _live.append([b, text]); return b

func refresh() -> void:
	for l: Array in _live: l[0].text = l[1].call()

func open() -> void:
	refresh(); show(); get_tree().paused = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; _first.grab_focus()

func close() -> void:
	hide(); get_tree().paused = false
	if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(e: InputEvent) -> void:
	if not visible or e.is_echo() or not e.is_pressed(): return
	if (e is InputEventJoypadButton and e.button_index in [JOY_BUTTON_START, JOY_BUTTON_B]) or (e is InputEventKey and e.physical_keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled(); close()
