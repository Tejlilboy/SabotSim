extends SceneTree
## godot --headless --fixed-fps 120 --path . -s tests/test_zones.gd -- 0..4
var failed := false
var game: Sandbox
func _initialize() -> void: _go.call_deferred()
func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: failed = true
func ticks(n: int) -> void:
	for i in n: await physics_frame

func _go() -> void:
	Scores.keep = false; Sound.keep = false; Settings.keep = false; Builder.keep = false; HudLayout.keep = false
	var only := OS.get_cmdline_user_args()
	game = load("res://scenes/sandbox.tscn").instantiate(); root.add_child(game); game.hands_off(); await ticks(10)
	for i in 5:
		if only and int(only[0]) != i: continue
		await [_still, _course.bind("real"), _course.bind("arcade"), _range, _knock].map(func(c: Callable) -> Callable: return c)[i].call()
	HitSounds.silence(); game.player.quiet(); await ticks(40)
	game.queue_free(); await ticks(5)
	quit(1 if failed else 0)

func _still() -> void:
	await ticks(60 * 120); var n := 0
	for z: Zone in game.zones:
		var worst := 0.0; var who := ""
		for o: Array in z._loose:
			var d: float = o[0].global_position.distance_to(o[0].home.origin); n += 1
			if o[0].broken: d = 9.0
			if d > worst: worst = d; who = o[0].kind
		check(worst < 0.06, "%s stands still for 60 s, most %.2f mm %s" % [z.name, worst * 100, who])
	print("      %d loose objects on the map" % n)

## Walks the whole course by steering toward each gate, the way a driver would.
func _course(feel: String) -> void:
	game.travel(2); var z: CourseZone = game.zones[2]; var p := game.player; p.feel = feel; p.gait.set_feel(feel)
	var reach := 0; var slide := 0.0; var seen := 0; var t := 0; var crouched := 0.0; var tick_us := 0; var hit := 0
	await ticks(5); p.stick = Vector2(0, 1); var stuck := 0; var prev := p.gait.pos; var roof := 0.0
	while t < 260 * 120 and z.last < 0.0:
		var g: Vector3 = z.to_global(CourseZone.GATES[z.next][1]); var to := g - p.gait.pos; to.y = 0
		if z.next in [0, 1, 2, 3, 4, 5, 7, 8, 9, 10, 11]: to.x *= 3.0   # stay on the middle line
		if to.length() < 0.1: to = Vector3(0, 0, -1)
		var local := Basis(Vector3.UP, -p.gait.yaw) * to.normalized()
		p.stick = Vector2(local.x, -local.z)
		var want := PI if z.next >= 7 else 0.0
		p.turn = clampf(-wrapf(want - p.gait.yaw, -PI, PI) * 2.0, -1, 1)
		var was: Dictionary = p.gait.air.duplicate(); var old: Dictionary = p.gait.feet.duplicate()
		await physics_frame; t += 1
		for l: String in SabotGait.LEGS:
			if not p.rig.angles[l].ok: reach += 1
			if not p.gait.air[l] and not was[l]: slide = maxf(slide, Vector2(old[l].x - p.gait.feet[l].x, old[l].z - p.gait.feet[l].z).length())
		crouched = maxf(crouched, p.gait.crouch)
		if p.gait.crouch > 0.0 or true:
			var top: Vector3 = p.rig.body.global_transform * Vector3(0, 2.38, 0.35)
			var q := z.to_local(top)
			if absf(q.x - CourseZone.FAR) < 2.5 and q.z > -47 and q.z < -39: roof = maxf(roof, q.y - 2.15)
		if t % 240 == 0:
			if p.gait.pos.distance_to(prev) < 0.15: stuck += 1
			prev = p.gait.pos
			if stuck > 4: break
	check(z.last > 0.0, "%s: course finished in %s" % [feel, CourseZone.clock(z.last)] if z.last > 0 else "%s: stopped before %s at %s, height %.2f crouch %.2f free %.2f" % [feel, CourseZone.GATES[z.next][0], z.here(), p.gait._y, p.gait.crouch, p.gait._free])
	check(reach == 0, "%d ticks with a leg out of reach" % reach); check(slide < 0.0001, "planted feet slid %.4f" % slide)
	check(crouched > 0.2 and roof <= 0.0, "crouched %.1f cm in the tunnel, stuck through the roof by %.1f cm" % [crouched * 10, roof * 10])
	p.stick = Vector2.ZERO; p.turn = 0.0

func _shoot(at: Vector3, from: Vector3) -> void:
	game.player.gun.launch(from, (at - from).normalized() * game.player.gun.speed()); await ticks(20)

func _range() -> void:
	var z: RangeZone = game.zones[0]; var boards := z.get_children().filter(func(n: Node) -> bool: return n is ScoreBoard)
	var b: ScoreBoard = boards[0]; var c := b.global_position
	for want: Array in [[0.05, 10], [0.55, 5], [0.95, 1]]:
		var before := z.points; await _shoot(c + Vector3(b.radius * want[0], 0, 0), c + Vector3(b.radius * want[0], 0, 8)); check(z.points - before == want[1], "ring at %.0f%% scores %d" % [want[0] * 100, z.points - before])
	var n := 0; var all := 0
	for m: Machine in z._machines:
		if m.plate and not m.plate.pop_up:
			all += 1; var h := z.hits; var at := m.plate.to_global(Vector3(0, 1.15, 0)); await _shoot(at, at + Vector3(0, 0, 4)); if z.hits > h: n += 1
	check(n == all, "%d of %d plates and moving targets count a hit" % [n, all])
	game.travel(0); check(z.action().has("call"), "pop-up run can be started"); z.action().call.call(); var got := 0
	for i in int(RangeZone.RUN * 6) + 20:
		if z._up and z._up.plate.angle < 0.1: var at: Vector3 = z._up.plate.to_global(Vector3(0, 1.15, 0)); got += 1; await _shoot(at, at + Vector3(0, 0, 4))
		else: await ticks(20)
		if z.run_left <= 0.0: break
	check(z.run_left <= 0.0 and z.run_hits > 10 and absi(z.run_hits - got) <= 1, "pop-up run counts: %d hits, %d shots" % [z.run_hits, got])
	check(Scores.best("popup_run") == z.run_hits, "best run is kept")

func _knock() -> void:
	game.travel(1); var z: KnockdownZone = game.zones[1]; await ticks(60)
	check(z._down == 0, "nothing down at the start")
	for s: Dictionary in z.stacks:
		var mid := Vector3.ZERO
		for b: PropBody in s.bodies: mid += b.global_position / s.bodies.size()
		game.player.gun.heavy = true
		for i in 4: await _shoot(mid + Vector3(randf_range(-0.6, 0.6), randf_range(-0.3, 0.3), 0), mid + Vector3(0, 1, 9))
		game.player.gun.heavy = false; await ticks(200); var down := 0
		for b: PropBody in s.bodies: if KnockdownZone.moved(b): down += 1
		game.player.place(z.to_global(Vector3(0, 0, 4)), 0.0); var ok := z.rebuild(s); await ticks(240); var left := 0
		for b: PropBody in s.bodies: if KnockdownZone.moved(b): left += 1
		check((down > 0 or s.bodies.size() < 3) and ok and left == 0, "%s: %d of %d knocked down, %d out of place after rebuilding" % [s.name, down, s.bodies.size(), left])
	# broken pieces must appear where the object stood, in every zone
	for t: Zone in game.zones:
		for kind: String in ["crate", "bottle", "tile"]:
			Debris.clear(); await ticks(2); var b := t._drop(kind, Vector3(3, 0, 5)); await ticks(5); var at := b.global_position
			b.smash(at, Vector3(0, 0, -0.1)); await ticks(3); var far := 0.0
			for d: Node3D in Debris.all: far = maxf(far, d.global_position.distance_to(at))
			check(Debris.all.size() > 0 and far < 1.5, "%s in %s breaks on the spot: pieces at most %.1f cm away" % [kind, t.name, far * 10])
	var wall: Array = z.stacks.filter(func(s: Dictionary) -> bool: return s.name == "Tile wall")[0].bodies
	wall[2].smash(wall[2].global_position, Vector3(0, 0, -0.1)); await ticks(300)
	check(wall[8].broken or wall[8].global_position.y < wall[8].home.origin.y - 0.3, "a tile falls when the one under it breaks")
	game.menu.open(); check(paused, "menu pauses"); game.menu.close(); check(not paused, "and lets go"); game.reset_all(); await ticks(30)
