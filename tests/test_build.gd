extends SceneTree
## Build mode, layouts, physics panel, crosshair. godot --headless --fixed-fps 120 --path . -s tests/test_build.gd -- 0..3
var failed := false
var game: Sandbox
var b: Builder
var p: SabotPlayer
func _initialize() -> void: _go.call_deferred()
func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: failed = true
func ticks(n: int) -> void:
	for i in n: await physics_frame
func press(k: JoyButton) -> void:
	for down in [true, false]: var e := InputEventJoypadButton.new(); e.button_index = k; e.pressed = down; Input.parse_input_event(e); await ticks(4)
func axis(a: JoyAxis, v: float) -> void: var e := InputEventJoypadMotion.new(); e.axis = a; e.axis_value = v; Input.parse_input_event(e); await ticks(3)
func on() -> String: var r := game.menu._current(); return r.node.text if r else ""
func go(to: String) -> void: for i in 30: if not on().begins_with(to): await press(JOY_BUTTON_DPAD_DOWN)
func _pick(id: String) -> void:
	await press(JOY_BUTTON_DPAD_RIGHT); var g := b._panel.grid; g.at = g.cells.map(func(c: Dictionary) -> String: return c.id).find(id); await press(JOY_BUTTON_A)
func at(v: Vector3) -> void: b.cursor = v; b._free = v; await ticks(3)

func _go() -> void:
	Scores.keep = false; Sound.keep = false; Settings.keep = false; Builder.keep = false; HudLayout.keep = false; Builder.folder = "user://test_layouts_%s/" % "".join(OS.get_cmdline_user_args())
	game = load("res://scenes/sandbox.tscn").instantiate(); root.add_child(game); current_scene = game; b = game.builder; p = game.player; await ticks(10)
	var only := OS.get_cmdline_user_args(); var all := [_drive, _every, _rules, _cross]
	for i in all.size(): if not only or int(only[0]) == i: await all[i].call()
	HitSounds.silence(); p.quiet(); await ticks(40); game.queue_free(); await ticks(5); quit(1 if failed else 0)

## Everything by controller, the way he does it.
func _drive() -> void:
	await press(JOY_BUTTON_START); await go("Build"); await press(JOY_BUTTON_A); check(on() == "Back", "build page opens"); await go("Start building"); await press(JOY_BUTTON_A)
	check(b.active and not game.menu.visible and b.cam.current, "build mode starts"); var stood := p.gait.pos
	var g := b._panel.grid; var ids := g.cells.map(func(c: Dictionary) -> String: return c.id); var all := []; for n: String in Catalog.groups(): all.append_array(Catalog.things(n).map(func(t: Array) -> String: return t[0]))
	check(g.visible and ids == all, "it opens with all %d parts" % ids.size()); var over := 0
	for i in ids.size(): for k in i: if g._cell(i).intersects(g._cell(k)): over += 1
	check(over == 0 and range(ids.size()).all(func(i: int) -> bool: return g._frame().encloses(g._cell(i))), "all of them on one screen, none over another"); await press(JOY_BUTTON_DPAD_RIGHT); check(g.at == 1, "D-pad moves in the grid")
	await press(JOY_BUTTON_DPAD_LEFT); await press(JOY_BUTTON_DPAD_LEFT); check(g.at == ids.size() - 1, "and goes round"); await press(JOY_BUTTON_DPAD_DOWN); check(g.cells[g.at].row == 0, "down from the last row is the first"); await press(JOY_BUTTON_B); check(not g.visible and b.active and not b.holding(), "B closes only the grid")
	for id: String in ids: await _pick(id); if b.holding() != id or not b._ghost or g.visible: check(false, "%s can be taken" % id)
	b.pick = 0; b.group = 0; b._remake()
	await at(Vector3(0, 0, 22)); await _pick("paper_cup"); check(b.holding() == "paper_cup" and b._ghost != null, "A takes a paper cup from the grid")
	await press(JOY_BUTTON_A); check(b.things.size() == 1, "A puts it down"); await ticks(60); check(absf(b.things[0]._loose[0][0].global_position.y - 0.475) < 0.03, "it stands on the floor")
	await press(JOY_BUTTON_A); await ticks(60); check(b.things.size() == 2 and b.things[1]._loose[0][0].global_position.y > 0.6, "the next one slides over it, like real cups: %.2f up" % b.things[1]._loose[0][0].global_position.y)
	await axis(JOY_AXIS_LEFT_X, 1.0); await ticks(60); await axis(JOY_AXIS_LEFT_X, 0.0); check(b.cursor.x > 2.0 and p.gait.pos == stood, "stick moves the ring, not Sabot: %.1f" % b.cursor.x)
	await press(JOY_BUTTON_RIGHT_SHOULDER); await press(JOY_BUTTON_RIGHT_SHOULDER); check(b.holding() == "plate", "RB goes to the targets"); var h := b.heading; await axis(JOY_AXIS_TRIGGER_LEFT, 1.0); await axis(JOY_AXIS_TRIGGER_LEFT, 0.0); check(absf(absf(b.heading - h) - PI / 12) < 0.01, "LT turns by 15 degrees")
	await _pick("switch"); await at(Vector3(6, 0, 20)); await press(JOY_BUTTON_A); var red: Built = b.things[-1]; check(red.id == "switch", "red plate placed")
	await press(JOY_BUTTON_RIGHT_SHOULDER); await press(JOY_BUTTON_RIGHT_SHOULDER); await _pick("door")
	await at(Vector3(-8, 0, 20)); await press(JOY_BUTTON_A); var door: Built = b.things[-1]; check(door.id == "door", "door placed: " + door.id)
	await press(JOY_BUTTON_B); check(b.active and not b.holding(), "B empties the hand"); await at(Vector3(6, 0, 20)); check(b._over == red, "the ring finds the plate"); await press(JOY_BUTTON_LEFT_STICK); await at(Vector3(-8, 0, 20)); await press(JOY_BUTTON_LEFT_STICK); check(red.links == [door.number], "plate linked to the door: " + b.note)
	# move the plate: the link stays
	await at(Vector3(6, 0, 20)); await press(JOY_BUTTON_A); check(b._moving.get("id") == "switch" and not b.things.has(red), "A takes it"); await at(Vector3(6, 0, 25)); await press(JOY_BUTTON_A); red = b.things[-1]; check(red.global_position.distance_to(Vector3(6, 0, 25)) < 0.3 and red.links == [door.number], "moved, still linked")
	await at(Vector3(6, 0, 25)); await press(JOY_BUTTON_A); await at(Vector3(9, 0, 25)); await press(JOY_BUTTON_B); check(b.things[-1].global_position.distance_to(Vector3(6, 0, 25)) < 0.3, "B while moving puts it back"); red = b.things[-1]
	await at(p.gait.pos); await press(JOY_BUTTON_RIGHT_SHOULDER); var n := b.things.size(); await press(JOY_BUTTON_A); check(b.things.size() == n and b.note == "Too close to Sabot", "nothing can be put on Sabot"); await press(JOY_BUTTON_B)
	await at(game.zones[1].to_global(Vector3(-24, 0, -15)) + Vector3(0, 0, 0)); await press(JOY_BUTTON_Y); check(b.holding() == "crate", "Y copies a crate of the yard: " + b.holding()); await press(JOY_BUTTON_B)
	# shoot the plate: the door opens
	b.stop(); check(p.cam.current and not b.active, "leaving gives the camera back"); var to := red._machines[0].plate.to_global(Vector3(0, 1.15, 0)) as Vector3; p.gun.launch(to + red.global_basis.z * 3, -red.global_basis.z * p.gun.speed()); await ticks(240); var f: Flap = door.find_children("*", "Flap", true, false)[0]
	check(f.done == 1.0, "hitting the plate opens the door: %.2f" % f.done)
	# layouts through the menu
	var was := b.things.map(func(t: Built) -> Array: return [t.id, t.global_position.snapped(Vector3.ONE * 0.01), t.links.size()])
	await press(JOY_BUTTON_START); await go("Build"); await press(JOY_BUTTON_A); await go("Save"); await press(JOY_BUTTON_A); check(Builder.count(b.path(1)) == was.size(), "saved %d things" % was.size())
	await press(JOY_BUTTON_A); check(on().contains("Press again"), "a used slot asks first"); await go("Remove"); await press(JOY_BUTTON_A); check(b.things.size() == was.size(), "so does removing"); await press(JOY_BUTTON_A); check(b.things.is_empty(), "second press removes")
	await go("Load"); await press(JOY_BUTTON_A); await ticks(5); var now := b.things.map(func(t: Built) -> Array: return [t.id, t.global_position.snapped(Vector3.ONE * 0.01), t.links.size()]); check(now == was, "loaded the same things"); await press(JOY_BUTTON_START); await ticks(20)
	red = b.things.filter(func(t: Built) -> bool: return t.id == "switch")[0]; red.struck(); await ticks(240); check((b.things.filter(func(t: Built) -> bool: return t.id == "door")[0].find_children("*", "Flap", true, false)[0] as Flap).done == 1.0, "links work after loading")
	var bad := FileAccess.open(b.path(2), FileAccess.WRITE); bad.store_string('{"things":[{"id":"nope","x":1,"y":0,"z":0,"turn":0},{"id":"block","x":"a","y":0,"z":0,"turn":0},7,{"id":"block","x":3,"y":0,"z":30,"turn":0}]}'); bad.close(); check(b.read_from(b.path(2)) and b.things.size() == 1, "a damaged layout loads what it can"); bad = FileAccess.open(b.path(3), FileAccess.WRITE); bad.store_string("{broken"); bad.close(); check(not b.read_from(b.path(3)) and b.things.size() == 1, "an unreadable one changes nothing")
	for i in [1, 2, 3]: DirAccess.remove_absolute(ProjectSettings.globalize_path(b.path(i)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Builder.folder))

## Every thing in the catalog: the preview touches nothing, the real one stands still, and what can be set off works twice.
func _every() -> void:
	game.hands_off(); game.travel(0); b.start(); b.set_process(false); var n := 0; var worst := 0.0; var who := ""; var spots := []
	for g: String in Catalog.groups():
		for t: Array in Catalog.things(g):
			var o := Vector3(-150 + n % 9 * 14, 0, 130 + n / 9 * 14); n += 1
			var gh := Built.new(); gh.player = p; gh.setup(t[0], Transform3D(Basis.IDENTITY, o), true); b.add_child(gh); gh.build(); await ticks(2)
			var q := PhysicsShapeQueryParameters3D.new(); var s := BoxShape3D.new(); s.size = Vector3(12, 12, 12); q.shape = s; q.transform.origin = o + Vector3(0, 6.2, 0)
			var hits := root.world_3d.direct_space_state.intersect_shape(q, 4); if hits: check(false, "%s: the preview is solid" % t[0])
			gh.free(); var r := b._add(t[0], Transform3D(Basis(Vector3.UP, 0.5), o)); spots.append(r); if r.box.size.length() < 0.2: check(false, "%s has no size" % t[0])
	await ticks(900)
	for r: Built in spots:
		if r.id in ["blower", "fan", "seesaw"]: continue
		for l: Array in r._loose:
			var d: float = Vector2(l[0].global_position.x - l[0].home.origin.x, l[0].global_position.z - l[0].home.origin.z).length(); if l[0].broken: d = 9.0
			if d > worst: worst = d; who = r.id
	check(worst < 0.06, "all %d things stand still, most %.1f mm (%s)" % [n, worst * 100, who])
	var can := spots.filter(func(r: Built) -> bool: return r.act.is_valid()); for r: Built in can: r.act.call()
	await ticks(400); check(can.size() >= 7, "%d things can be set off: %s" % [can.size(), can.map(func(r: Built) -> String: return r.id)])
	for r: Built in can: for f: Flap in r.find_children("*", "Flap", true, false): check(f.done == 1.0, r.id + " moves all the way")
	b.reset(); await ticks(30); for r: Built in can: for f: Flap in r.find_children("*", "Flap", true, false): check(f.done == 0.0, r.id + " goes back on a reset")
	b.clear(); await ticks(5); check(b.things.is_empty(), "all gone again")
	for i in Builder.MOST_THINGS + 5: if not b.problem("block", Transform3D(Basis.IDENTITY, Vector3(-100, 0, 100)), AABB(Vector3.ZERO, Vector3.ONE)): b._add("block", Transform3D(Basis.IDENTITY, Vector3(-150 + i % 20 * 2, 0, 130 + i / 20 * 2)))
	check(b.things.size() == Builder.MOST_THINGS, "stops at %d things" % b.things.size())

func _rules() -> void:
	game.hands_off(); var gun := p.gun; var spot := Vector3(-110, 0, 110)
	game.set_pull(5); var c := b._add("foam_ball", Transform3D(Basis.IDENTITY, spot + Vector3(0, 3, 0)))._loose[0][0] as PropBody; await ticks(240); check(absf(c.global_position.y - 3.35) < 0.05, "no gravity: a ball hangs in the air")
	gun.launch(c.global_position + Vector3(0, 0, 5), Vector3(0, 0, -gun.speed())); await ticks(120); check(c.global_position.z < spot.z - 0.3, "and still moves when shot")
	game.set_own_pull(1.0); check(absf(gun.gravity - 98.1) < 0.01 and game.pull == 6, "own gravity"); game.set_pull(0); b.clear(); game.set_wind(8.0, 2)
	var cup := b._add("paper_cup", Transform3D(Basis.IDENTITY, spot))._loose[0][0] as PropBody; var steel := b._add("steel_ball", Transform3D(Basis.IDENTITY, spot + Vector3(0, 0, 4)))._loose[0][0] as PropBody; await ticks(360); check(cup.global_position.x > spot.x + 1.5 and steel.global_position.x < spot.x + 0.6, "east wind takes a cup %.1f units, a steel ball %.1f" % [cup.global_position.x - spot.x, steel.global_position.x - spot.x])
	# shot and marker agree in the wind, and slow motion does not change where it lands
	b.clear(); await ticks(5)
	for t: float in [1.0, 0.25]:
		gun.clear(); game.set_time(t); var m := Transform3D(Basis(Vector3.RIGHT, 0.12), spot + Vector3(0, 8, 60)); var want := gun.predict(m); gun.last_hit = Vector3.INF; gun.last_touch = Vector3.INF; gun.launch(m.origin, -m.basis.z * gun.speed()); for i in 2400: await physics_frame; if gun.last_touch != Vector3.INF: break
		check(want.hit and gun.last_touch.distance_to(want.pos) < 0.5 and want.pos.x > spot.x + 1.0, "time %d%%: wind carries the gel %.1f units, marker off by %.2f, %s against %s" % [t * 100, want.pos.x - spot.x, gun.last_touch.distance_to(want.pos), gun.last_touch, want.pos])
	game.set_time(1.0); var kg := gun.mass(); game.set_gel("diameter_mm", 15.0); check(absf(gun.mass() / kg - 8.0) < 0.01 and absf(gun._ball.radius - 0.075) < 0.001, "a gel twice as wide is eight times as heavy")
	var texts := []; for r: Dictionary in game.menu._pages.physics.rows: if r.node is MenuSlider: texts.append(r.node.words.call(0.0) if r.node.words.is_valid() else "no unit")
	check(texts[1] == "8 m/s" and texts[2] == "15.0 mm" and not "no unit" in texts, "sliders show real units: %s" % [texts])
	game.set_time(0.1); game.menu.open("physics"); check(Engine.time_scale == 1.0, "the menu never runs in slow motion"); game.menu.close(); check(Engine.time_scale == 0.1, "the world does"); game.normal_physics()
	check(gun.t.gel.diameter_mm == 7.5 and gun.gravity < 20 and Engine.time_scale == 1.0 and WorldRules.wind == Vector3.ZERO and absf(gun.mass() - kg) < 1e-6, "back to normal")

## The barrel crosshair stays on screen and rises above the horizon.
func _cross() -> void:
	game.hands_off(); game.travel(0); await ticks(20); p.toggle_mode(); await ticks(60); var view := Vector2(1600, 900)
	var last := -INF; var up := true
	for want: float in [-10.0, 0.0, 5.0, 15.0, 25.0, 40.0]:
		for i in 900: p.tilt = clampf((want - p.aim) * 0.3, -1, 1); await physics_frame
		p.tilt = 0.0; for i in 90: p.update_views(1.0 / 60)
		var to := p.barrel_point(); var s := p.cam.unproject_position(to) / Vector2(root.get_visible_rect().size); var rise := rad_to_deg(asin((to - p.rig.node("muzzle").global_position).normalized().y)); if rise < last + 3: up = false
		last = rise; check(not p.cam.is_position_behind(to) and s.x > 0.4 and s.x < 0.6 and s.y > 0.08 and s.y < 0.6, "aim %.0f: barrel at %.0f degrees, crosshair at %.0f%% of the height" % [want, rise, s.y * 100])
	check(up and last > 35, "it follows the barrel above the horizon")
