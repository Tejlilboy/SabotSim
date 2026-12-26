extends SceneTree
## godot --headless --fixed-fps 120 --path . -s tests/test_menu.gd -- 0..2
## 0 menu and sound settings, 1 normal gels, 2 heavy rounds
## Drives the menu with real controller events, checks the sound settings, and how far shot objects fly.
var failed := false
var game: Sandbox
func _initialize() -> void: _go.call_deferred()
func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: failed = true
func ticks(n: int) -> void:
	for i in n: await physics_frame
func press(b: JoyButton, hold := 4) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = down; Input.parse_input_event(e); await ticks(hold if down else 4)
func push(axis: JoyAxis, v: float, hold := 4) -> void:
	for x: float in [v, 0.0]:
		var e := InputEventJoypadMotion.new(); e.axis = axis; e.axis_value = x; Input.parse_input_event(e); await ticks(hold if x else 4)
func on() -> String:
	var r := game.menu._current(); return r.node.text if r else ""
func go(to: String) -> void:
	for i in 30: if on() != to: await press(JOY_BUTTON_DPAD_DOWN)

func _go() -> void:
	Scores.keep = false; Sound.keep = false
	game = load("res://scenes/sandbox.tscn").instantiate(); root.add_child(game); current_scene = game; await ticks(10)
	var only := OS.get_cmdline_user_args()
	for i in 3:
		if only and int(only[0]) != i: continue
		await [_menu, _knocks.bind(false), _knocks.bind(true)][i].call()
	HitSounds.silence(); game.player.quiet(); await ticks(40); game.queue_free(); await ticks(5); quit(1 if failed else 0)

func _menu() -> void:
	var m := game.menu; var p := game.player
	await press(JOY_BUTTON_START); check(m.visible and paused and on() == "Continue", "Menu button opens it on Continue")
	await press(JOY_BUTTON_DPAD_DOWN); check(on() == "Firing range", "D-pad moves one row: " + on())
	await push(JOY_AXIS_LEFT_Y, 1.0); check(on() == "Knockdown yard", "stick moves one row: " + on())
	await push(JOY_AXIS_LEFT_Y, 1.0, 100); check(on() != "Knockdown yard" and on() != "Obstacle course", "holding the stick keeps going: " + on())
	await go("Knockdown yard"); await press(JOY_BUTTON_A); check(not m.visible and not paused and game.zone == game.zones[1], "A chooses: went to the knockdown yard")
	await ticks(5); await press(JOY_BUTTON_START); await press(JOY_BUTTON_B); check(not m.visible, "B closes it")
	var mode := p.mode; var feel := p.feel
	await press(JOY_BUTTON_START); await press(JOY_BUTTON_LEFT_SHOULDER); await press(JOY_BUTTON_X); check(p.mode == mode and p.feel == feel, "buttons do not reach the robot while it is open")
	await go("Gravity: Floaty"); await press(JOY_BUTTON_DPAD_RIGHT); check(game.pull == 1, "right changes a setting"); await press(JOY_BUTTON_DPAD_LEFT); check(game.pull == 0, "left changes it back")
	await go("Sound"); await press(JOY_BUTTON_A); check(m.page == "sound", "sound page opens"); await go("Cannon motors")
	await push(JOY_AXIS_LEFT_X, -1.0); check(absf(Sound.value("Motors") - 0.55) < 0.001, "slider moves with the stick: %.2f" % Sound.value("Motors"))
	Sound.change("Motors", 0.0); check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Motors")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Steps")), "a slider at zero silences only its own channel")
	for i in ShotSound.STYLES.size():
		await go("Shot: " + ShotSound.STYLES[Sound.style]); await press(JOY_BUTTON_A); await ticks(5)
	check(Sound.style == "howitzer" and p.gun.sound._tails[p.gun.sound._turn].playing, "all shot sounds can be picked and heard in the menu")
	for id: String in m._pages:
		m.show_page(id); await ticks(3); check(m._panel.size.y < 900 and m._panel.global_position.y >= 0, "page %s fits: %d of 900" % [id, m._panel.size.y])
	m.show_page("sound"); await press(JOY_BUTTON_B); check(m.page == "main" and on() == "Sound", "B goes back a page"); await press(JOY_BUTTON_START); check(not m.visible, "Menu closes it")
	Sound.reset(); Sound._apply()
	for l: String in ShotSound.LAYERS:
		for s: String in ShotSound.STYLES:
			for n in ShotSound.LAYERS[l][0]: if not ResourceLoader.exists("res://sounds/shot_%s_%s_%d.wav" % [s, l, n + 1]): check(false, "missing sound %s %s" % [s, l])

## Shot objects must travel about as far as they really would, in every gravity.
func _knocks(heavy: bool) -> void:
	game.hands_off(); game.travel(0); var gun := game.player.gun
	for kind: String in ["paper_cup", "foam_block", "empty_can", "wood_block"]:
		var went := []; var top := 0.0
		for pull in [0, 2]:
			game.set_pull(pull); var far := 0.0
			for off: Vector3 in [Vector3.ZERO, Vector3(0.1, 0.15, 0), Vector3(-0.1, -0.1, 0)]:
				var b := Props.make(kind); game.add_child(b); b.global_position = Vector3(-20, Props.height(kind) / 2 + 0.02, 60); await ticks(40)
				var at := b.global_position; gun.heavy = heavy; gun.launch(at + off + Vector3(0, 0, 8), Vector3(0, 0, -gun.speed())); gun.heavy = false
				for i in 360: await physics_frame; top = maxf(top, b.linear_velocity.length() / (1.0 if pull else sqrt(0.2)))
				far = maxf(far, b.global_position.distance_to(at)); b.queue_free(); gun.clear()
			went.append(far / 10.0)
		var kg: float = gun.t.gel.mass_g * 0.001 * (gun.t.gel.heavy_factor if heavy else 1.0); var v: float = gun.t.gel.heavy_speed_m_s if heavy else gun.t.gel.muzzle_speed_m_s
		var most: float = v * kg / (kg + float(Props.TABLE[kind].mass)) * 10.0
		check(top < most * 1.15 and went[0] < (2.8 if heavy else 0.9) and went[1] < (3.6 if heavy else 0.9), "%s%s flies %.2f m in Floaty, %.2f m at true gravity, at most %.1f of %.1f m/s" % ["heavy round, " if heavy else "", kind, went[0], went[1], top / 10, most / 10])
	game.set_pull(0)
