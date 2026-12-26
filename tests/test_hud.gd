extends SceneTree
## godot --headless --fixed-fps 120 --path . -s tests/test_hud.gd -- 0..2
## 0 styles and servo monitor, 1 moving parts with the controller, 2 mouse, saving and damaged files
var failed := false
var game: Sandbox
var ed: HudEditor
func _initialize() -> void: _go.call_deferred()
func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: failed = true
func ticks(n: int) -> void:
	for i in n: await physics_frame
	await process_frame
func press(b: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = down; Input.parse_input_event(e); await ticks(4)
func push(axis: JoyAxis, v: float, hold: int) -> void:
	for x: float in [v, 0.0]:
		var e := InputEventJoypadMotion.new(); e.axis = axis; e.axis_value = x; Input.parse_input_event(e); await ticks(hold if x else 4)
func click(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new(); e.button_index = button; e.pressed = down; e.position = at; e.global_position = at; root.push_input(e, true); await ticks(2)
func drag(from: Vector2, to: Vector2) -> void:
	await click(from, true); var last := from
	for i in range(1, 11):
		var e := InputEventMouseMotion.new(); var q := from.lerp(to, i / 10.0); e.position = q; e.global_position = q; e.relative = q - last; e.button_mask = MOUSE_BUTTON_MASK_LEFT; last = q; root.push_input(e, true); await ticks(1)
	await click(to, false)
func go(to: String) -> void:
	for i in 40: if game.menu._current().node.text != to: await press(JOY_BUTTON_DPAD_DOWN)
func inside(r: Rect2) -> bool: return Rect2(Vector2.ZERO, ed.screen()).grow(0.6).encloses(r)

func _go() -> void:
	Scores.keep = false; Sound.keep = false; Settings.keep = false; Builder.keep = false; HudLayout.keep = false
	game = load("res://scenes/sandbox.tscn").instantiate(); root.add_child(game); current_scene = game; root.size = Vector2i(1600, 900); ed = game.hud_editor; await ticks(10)
	var only := OS.get_cmdline_user_args()
	for i in 3:
		if only and int(only[0]) != i: continue
		await [_styles, _controller, _mouse][i].call()
	HitSounds.silence(); game.player.quiet(); await ticks(40); game.queue_free(); await ticks(5); quit(1 if failed else 0)

func _styles() -> void:
	var hud := game.hud; var m := game.menu; var want := {"standard": ["sense", "mode", "dial", "compass"], "minimal": ["sense", "mode"], "military": ["sense", "mode", "dial", "compass"], "engineer": ["sense", "mode", "dial", "compass", "servo"]}
	m.open("hud"); await ticks(5); await go("HUD style: Standard")
	for id: String in ["minimal", "military", "engineer", "standard"]:
		await press(JOY_BUTTON_DPAD_RIGHT); var on := []
		for q: String in ["sense", "mode", "dial", "compass", "servo"]: if hud.parts[q].visible: on.append(q)
		check(SabotHud.look == id and on == want[id] and m._current().node.text == "HUD style: " + SabotHud.STYLES[id].name, "%s shows %s" % [id, on])
		for w: String in WorldLook.STYLES:
			game.set_style(w) if game.has_method("set_style") else WorldLook.use(w); await ticks(2)
			check(absf(SabotHud.INK.get_luminance() - SabotHud.PAPER.get_luminance()) > 0.45, "%s is readable in %s" % [id, w])
		for q: String in hud.parts: if hud.parts[q].visible and not inside(ed.rect(q)): check(false, "%s sticks out in %s" % [q, id])
	m.close(); await ticks(3)
	var p := game.player; var lim: Dictionary = p.rig.rig.leg_limits_deg; var a: Dictionary = p.rig.angles["FL"]; var was: float = a.knee
	check(not hud.at_limit("FL", "knee"), "a normal stance shows no servo at its limit"); a.knee = lim.knee_out[1]; check(hud.at_limit("FL", "knee"), "a servo at the end of its range turns red"); a.knee = was

func _controller() -> void:
	var m := game.menu; m.open("hud"); await ticks(5); await go("Move and resize parts"); await press(JOY_BUTTON_A); await ticks(5)
	check(ed.visible and not m.visible and paused, "the editor opens from the menu, the game stays paused")
	var pos := game.player.gait.pos
	ed.chosen = "compass"; await ticks(3); var r := ed.rect("compass"); await press(JOY_BUTTON_A); check(ed.held, "A picks up"); await push(JOY_AXIS_LEFT_Y, 1.0, 40); check(ed.rect("compass").position.y > r.position.y + 100, "left stick moves it")
	await push(JOY_AXIS_RIGHT_X, 1.0, 40); check(ed.rect("compass").size.x > r.size.x * 1.15, "right stick makes it bigger")
	await press(JOY_BUTTON_B); await ticks(3); check(not ed.held and ed.visible and ed.rect("compass").is_equal_approx(r), "B puts it back and stays in the editor")
	await press(JOY_BUTTON_A); await push(JOY_AXIS_LEFT_X, -1.0, 300); await press(JOY_BUTTON_A); check(not ed.held and inside(ed.rect("compass")) and ed.rect("compass").position.x < 30, "A puts it down, at the edge it stays on screen")
	ed.chosen = "sense"; await press(JOY_BUTTON_A); await push(JOY_AXIS_RIGHT_X, 1.0, 400); r = ed.rect("sense"); check(absf(r.size.x / ed.screen().x - 0.60) < 0.001 and absf(r.size.x / r.size.y - 16.0 / 9.0) < 0.001 and inside(r), "Sense view stops at 60% of the width and keeps its shape")
	await push(JOY_AXIS_RIGHT_X, -1.0, 500); r = ed.rect("sense"); check(absf(r.size.x / ed.screen().x - 0.15) < 0.001 and absf(r.size.x / r.size.y - 16.0 / 9.0) < 0.001, "and at 15% when made smaller"); await press(JOY_BUTTON_A); await ticks(5)
	check(absf(game.player.inset_view.size.x - r.size.x) < 9, "Sense view is drawn at the size it is shown: %d of %d" % [game.player.inset_view.size.x, r.size.x])
	await press(JOY_BUTTON_X); check(not game.hud.shown("sense"), "X hides"); await press(JOY_BUTTON_X); await press(JOY_BUTTON_Y); await ticks(3); check(absf(ed.rect("sense").size.x / ed.screen().x - 0.25) < 0.001, "Y brings back the normal size")
	var seen := {}; for i in HudLayout.PARTS.size(): seen[ed.chosen] = true; await press(JOY_BUTTON_RIGHT_SHOULDER)
	check(seen.size() == HudLayout.PARTS.size(), "RB goes through all parts")
	await press(JOY_BUTTON_B); await ticks(3); check(not ed.visible and m.visible and m.page == "hud" and paused, "B leaves, back to the HUD page"); check(game.player.gait.pos.is_equal_approx(pos), "Sabot did not move")
	await go("Reset layout"); await press(JOY_BUTTON_A); check(HudLayout.changed("standard", "compass"), "one press does not reset yet"); await press(JOY_BUTTON_A); check(not HudLayout.changed("standard", "compass"), "the second press resets the layout")
	m.close(); await ticks(3); check(not paused, "the game goes on")

func _mouse() -> void:
	game.menu.open("hud"); await ticks(3); ed.open(); await ticks(3); var s := ed.screen()
	var r := ed.rect("dial"); await drag(r.get_center(), r.get_center() + Vector2(-400, -200)); check(ed.rect("dial").position.distance_to(r.position + Vector2(-400, -200)) < 14, "dragging moves a part")
	r = ed.rect("dial"); await drag(r.end, r.end + Vector2(80, 80)); var b := ed.rect("dial"); check(b.size.x > r.size.x + 50 and b.position.distance_to(r.position) < 2 and absf(b.size.aspect() - r.size.aspect()) < 0.01, "a corner resizes it, the opposite corner stays")
	var w := b.size.x; ed.place("dial", Vector2(21.0, 300), HudLayout.of("standard", "dial").size); await ticks(2); check(absf(ed.rect("dial").position.x - HudEditor.EDGE) < 0.5, "it snaps to the edge line"); ed.place("dial", Vector2(s.x / 2 - w / 2 + 5, 300), HudLayout.of("standard", "dial").size); await ticks(2); check(absf(ed.rect("dial").get_center().x - s.x / 2) < 0.5, "and to the middle")
	await click(ed.rect("compass").get_center(), true, MOUSE_BUTTON_RIGHT); check(not game.hud.shown("compass"), "right-click hides")
	check(HudLayout.of("military", "dial") == HudLayout.normal("military", "dial"), "every style has its own layout")
	# other window shapes: still where it belongs, still on screen
	var was := root.size; var share: float = HudLayout.of("standard", "dial").x
	for z: Vector2i in [Vector2i(2560, 1080), Vector2i(1280, 1024), Vector2i(1280, 720)]:
		root.size = z; await ticks(4)
		for q: String in game.hud.parts: if not inside(ed.rect(q)): check(false, "%s sticks out at %s" % [q, z])
	root.size = was; await ticks(4); check(HudLayout.of("standard", "dial").x == share, "other window shapes keep the layout")
	# saving, in a file of its own
	HudLayout.file = "user://test_hud.json"; HudLayout.keep = true; HudLayout.save(); var before := HudLayout.of("standard", "dial"); HudLayout._own = {}; HudLayout._read = false
	var after := HudLayout.of("standard", "dial"); check(absf(after.x - before.x) < 1e-4 and absf(after.size - before.size) < 1e-4 and not HudLayout.of("standard", "compass").on, "the layout is saved and read back")
	for bad: String in ["{broken", "[1,2]", '{"standard": {"dial": {"x": "a", "size": 900.0, "on": 3}, "sense": 4, "compass": {"x": 7.0, "y": -3.0}}}']:
		var f := FileAccess.open(HudLayout.file, FileAccess.WRITE); f.store_string(bad); f.close(); HudLayout._own = {}; HudLayout._read = false; await ticks(3); var fine := true
		for q: String in game.hud.parts: if not inside(ed.rect(q)): fine = false
		check(fine and HudLayout.of("standard", "dial").on, "a damaged file does no harm: " + bad.left(12))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(HudLayout.file)); HudLayout.keep = false; HudLayout._own = {}; ed.close()
