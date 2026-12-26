extends SceneTree
## godot --headless --fixed-fps 120 --path . -s tests/test_yard.gd
## Drives the real yard: colliders, slopes and loose objects. Add "-- 0".."-- 11" for one check.
const RUNS := [   # name, start, heading, seconds, least distance, highest ground reached at least
	["pyramid", Vector3(0, 0, 0), 0.0, 8.0, 7.0, 0.0], ["ramp", Vector3(-9, 0, -2), 0.0, 14.0, 20.0, 1.9],
	["stairs", Vector3(9, 0, -2), 0.0, 17.0, 20.0, 1.3], ["rubble", Vector3(-20, 0, -2), 0.0, 13.0, 14.0, 0.05],
	["hills", Vector3(20, 0, 0), 0.0, 17.0, 22.0, 0.3], ["stones", Vector3(0, 0, 9), PI, 16.0, 19.0, 0.55],
	["tunnel", Vector3(-11, 0, 9), PI, 11.0, 14.0, 0.0], ["left alone", Vector3(0, 0, 0), 0.0, 20.0, 0.0, 0.0]]
## Walk into an edge, then try all eight directions from there. He may only refuse the ones that lead over it.
const EDGES := [   # name, start, headings
	["ramp", Vector3(-3.5, 0, -8), [PI / 2, PI / 2 - 0.5, PI / 2 + 0.5]], ["stairs", Vector3(14.5, 0, -9), [PI / 2, PI / 2 + 0.5]],
	["platform", Vector3(-9, 2, -14.5), [PI / 2, 0.8, -0.8]], ["stones", Vector3(5.5, 0, 20), [PI / 2, PI / 2 + 0.5]], ["tunnel wall", Vector3(-5, 0, 18), [PI / 2, PI / 2 + 0.6]]]
var yard: Node3D
var failed := false

func _initialize() -> void: _go.call_deferred()

func _go() -> void:
	var only := OS.get_cmdline_user_args()
	for i in RUNS.size() + 4:
		if only and int(only[0]) != i: continue
		yard = load("res://scenes/yard_test.tscn").instantiate(); root.add_child(yard)
		yard.set_process(false); yard.set_process_unhandled_input(false)
		if i < RUNS.size(): await _drive(RUNS[i])
		elif i < RUNS.size() + 2: await _edges(["real", "arcade"][i - RUNS.size()])
		else: await _wander(["real", "arcade"][i - RUNS.size() - 2])
		yard.queue_free(); await process_frame
	quit(1 if failed else 0)

func _push(s: Vector2, secs: float) -> float:
	yard.stick = s
	var p: Vector3 = yard.gait.pos
	for i in int(secs * 120): await physics_frame
	return Vector2(yard.gait.pos.x - p.x, yard.gait.pos.z - p.z).length()

## The exact stance, so every direction is tried from where he really stopped.
func _save(g: SabotGait) -> Dictionary:
	var d := {}
	for p: Dictionary in g.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.type != TYPE_CALLABLE:
			var v: Variant = g.get(p.name)
			d[p.name] = v.duplicate() if v is Dictionary and p.name != "_rig" else v
	return d

func _load(g: SabotGait, d: Dictionary) -> void:
	for k: String in d: g.set(k, d[k].duplicate() if d[k] is Dictionary and k != "_rig" else d[k])

func _edges(feel: String) -> void:
	for i in 10: await physics_frame
	var g: SabotGait = yard.gait; g.set_feel(feel); var v := g.top_speed()
	for c: Array in EDGES:
		for h: float in c[2]:
			yard.go_to(c[1], h)
			var went := await _push(Vector2(0, 1), 5.0 / v)
			await _push(Vector2.ZERO, 1.5)
			var state := _save(g); var y := g._y; var row := ""; var free := 0; var back := 0.0
			for i in 8:
				_load(g, state)
				var d := await _push(Vector2.from_angle(PI / 2 - i * TAU / 8), 1.0 / v + 0.6)
				row += "%4d:%.1f" % [i * 45, d]
				if d >= 0.4: free += 1
				if i == 4: back = d
			var ok := back >= 0.4 and free >= 5
			if not ok: failed = true
			print("%-12s %4.0f deg  went %.1f to height %.2f |%s  %s" % [c[0], rad_to_deg(h), went, y, row, "ok" if ok else {"stuck": free}])

## Random driving all over the yard. Whenever he stops against something, backing off must work.
func _wander(feel: String) -> void:
	for i in 10: await physics_frame
	var g: SabotGait = yard.gait; g.set_feel(feel); var rng := RandomNumberGenerator.new(); rng.seed = 3
	var stops := 0; var stuck := 0; var reach := 0; var slide := 0.0; var worst := 0
	for start: Array in [[-9, 0, -4], [-9, 2, -14.5], [9, 0, -4], [9, 1.4, -14.5], [0, 0, 13], [0, 0.6, 20], [-20, 0, -9], [-11, 0, 12]]:
		yard.go_to(Vector3(start[0], start[1], start[2]), rng.randf() * TAU)
		for leg in 6:
			var s := Vector2.from_angle(rng.randf() * TAU); yard.stick = s; yard.turn = [0.0, 0.0, 0.5, -0.5][rng.randi() % 4]
			var p := g.pos
			for i in 240:
				var was: Dictionary = g.air.duplicate(); var old: Dictionary = g.feet.duplicate(); var t := Time.get_ticks_usec()
				await physics_frame
				worst = maxi(worst, Time.get_ticks_usec() - t)
				for l: String in SabotGait.LEGS:
					if not yard.rig.angles[l].ok: reach += 1
					if not g.air[l] and not was[l]: slide = maxf(slide, old[l].distance_to(g.feet[l]))
			if g.pos.distance_to(p) < 0.4:
				stops += 1; yard.turn = 0.0
				var best := 0.0
				for a: float in [PI, PI * 0.75, -PI * 0.75]: best = maxf(best, await _push(s.rotated(a), 1.5))
				if best < 0.4: stuck += 1; print("  stuck at ", g.pos, " height ", g._y)
	yard.turn = 0.0
	var bad := {}
	if stuck: bad["stuck"] = stuck
	if reach: bad["leg out of reach"] = reach
	if slide > 0.0001: bad["planted foot slid"] = 1
	if bad: failed = true
	print("wander %-6s stopped at something %d times, slowest tick %.1f ms  %s" % [feel, stops, worst / 1000.0, bad if bad else "ok"])

func _drive(r: Array) -> void:
	for i in 30: await physics_frame
	var g: SabotGait = yard.gait; g.set_feel("arcade"); yard.go_to(r[1], r[2])
	yard.stick = Vector2(0, 1) if r[4] > 0.0 else Vector2.ZERO
	var start := g.pos; var top := 0.0; var bad := {}; var fastest := 0.0; var slide := 0.0; var t0 := Time.get_ticks_usec(); var tilt := 0.0
	for i in int(r[3] * 120):
		var was: Dictionary = g.air.duplicate(); var old: Dictionary = g.feet.duplicate()
		await physics_frame
		top = maxf(top, g._y); tilt = maxf(tilt, rad_to_deg(g.body_transform().basis.y.angle_to(Vector3.UP)))
		for l: String in SabotGait.LEGS:
			if not yard.rig.angles[l].ok: bad["leg out of reach"] = 1
			if not g.air[l] and not was[l]: slide = maxf(slide, old[l].distance_to(g.feet[l]))
		for o: Array in yard._loose: fastest = maxf(fastest, o[0].linear_velocity.length())
	var went := Vector2(g.pos.x - start.x, g.pos.z - start.z).length(); var moved := 0; var drift := 0.0
	for o: Array in yard._loose:
		var b: RigidBody3D = o[0]; var d: float = b.global_position.distance_to(o[1].origin)
		drift = maxf(drift, d)
		if d > 0.3: moved += 1
		if b.global_position.y < 0.0: bad["object fell through the floor"] = 1
	if went < r[4]: bad["did not get far enough"] = 1
	if top < r[5]: bad["did not climb"] = 1
	if slide > 0.0001: bad["planted foot slid"] = 1
	if fastest > 45.0: bad["object flung"] = 1
	if r[0] == "pyramid" and moved < 3: bad["pushed nothing"] = 1
	if r[0] == "left alone" and drift > 0.05: bad["stack moved by itself"] = 1
	if bad: failed = true
	print("%-10s went %4.1f  highest %.2f  tilt %2.0f deg  held %d  moved %d objects  fastest %.0f cm/s  drift %.3f  %.2f ms/tick  %s" % [r[0], went, top, tilt, g.held, moved, fastest * 10, drift, (Time.get_ticks_usec() - t0) / 1000.0 / (r[3] * 120), bad if bad else "ok"])
