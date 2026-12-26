extends SceneTree
## Terrain field, mini city, machine park. godot --headless --fixed-fps 120 --path . -s tests/test_places.gd -- 0..5
var failed := false
var game: Sandbox
var p: SabotPlayer
func _initialize() -> void: _go.call_deferred()
func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: failed = true
func ticks(n: int) -> void:
	for i in n: await physics_frame

func _go() -> void:
	Scores.keep = false; Sound.keep = false; Settings.keep = false; Builder.keep = false; HudLayout.keep = false
	var only := OS.get_cmdline_user_args()
	game = load("res://scenes/sandbox.tscn").instantiate(); root.add_child(game); game.hands_off(); p = game.player; await ticks(10)
	var all := [_flags.bind("real"), _flags.bind("arcade"), _ice, _city, _park, _bridge]
	for i in all.size(): if not only or int(only[0]) == i: await all[i].call()
	HitSounds.silence(); p.quiet(); await ticks(40); game.queue_free(); await ticks(5); quit(1 if failed else 0)

## Drives toward a world position. Checks the walking rules on the way. Returns true when he got there.
func drive(to: Vector3, near := 0.8, secs := 90.0) -> bool:
	var prev := p.gait.pos; var stuck := 0
	for t in int(secs * 120):
		var d := to - p.gait.pos; d.y = 0
		if d.length() < near: p.stick = Vector2.ZERO; p.turn = 0.0; return true
		var l := Basis(Vector3.UP, -p.gait.yaw) * d.normalized(); p.stick = Vector2(l.x, -l.z); p.turn = clampf(wrapf(atan2(-d.x, -d.z) - p.gait.yaw, -PI, PI) * -2.0, -1, 1)
		if absf(p.turn) > 0.9: p.stick *= 0.3
		var was: Dictionary = p.gait.air.duplicate(); var old: Dictionary = p.gait.feet.duplicate(); await physics_frame
		for f: String in SabotGait.LEGS:
			if not p.rig.angles[f].ok: reach += 1
			if not p.gait.air[f] and not was[f]: slide = maxf(slide, Vector2(old[f].x - p.gait.feet[f].x, old[f].z - p.gait.feet[f].z).length())
		if t % 480 == 479:
			stuck = stuck + 1 if p.gait.pos.distance_to(prev) < 0.3 else 0
			prev = p.gait.pos
			if stuck > 3: break
	p.stick = Vector2.ZERO; p.turn = 0.0; print("      stopped at ", game.zone.to_local(p.gait.pos)); return false
var reach := 0
var slide := 0.0
func rules() -> void: check(reach == 0 and slide < 0.0001, "%d ticks with a leg out of reach, planted feet slid %.4f" % [reach, slide])
func shoot(at: Vector3, from := Vector3(0, 0, 4)) -> void: p.gun.launch(at + from, -from.normalized() * p.gun.speed()); await ticks(20)
func hit(m: Machine) -> void: var at := m.plate.to_global(Vector3(0, 1.15, 0)); await shoot(at, m.global_basis.z * 3.0)

func _flags(feel: String) -> void:
	var z: TerrainZone = game.zones[4]; game.travel(4); p.feel = feel; p.gait.set_feel(feel)
	var steep := 0.0
	for i in 480: for k in 360: var x := -24 + i * 0.1; var y := -50 + k * 0.1; steep = maxf(steep, Vector2(z.high(x + 0.05, y) - z.high(x - 0.05, y), z.high(x, y + 0.05) - z.high(x, y - 0.05)).length() * 10)
	print("      steepest ground %.0f degrees" % rad_to_deg(atan(steep)))
	z.start_run(); var slowest := 1.0; var got := 0
	for f: Vector2 in TerrainZone.FLAGS:
		if await drive(z.to_global(Vector3(f.x, 0, f.y)), 1.8): got += 1
		slowest = minf(slowest, p.slow)
	await ticks(5); check(got == 5 and not z.running and z.last > 0, "%s: reached %d of 5 flags, time %s" % [feel, got, CourseZone.clock(z.last)]); check(slowest < 0.6, "mud slows him to %.0f%%" % (slowest * 100)); rules()
	game.travel(0); await ticks(120); check(p.slow > 0.99, "and lets go of him afterwards")

func _ice() -> void:
	var z: TerrainZone = game.zones[4]
	for g in 3:
		game.set_pull(g); z.reset_zone(); await ticks(30); var gone := []
		for b: PropBody in z.pucks: await shoot(b.global_position + Vector3(0, 0.02, 0.42), Vector3(0, 0.35, 3)); await ticks(500); gone.append(snappedf(b.home.origin.z - b.global_position.z, 0.1))
		check(gone.max() > 3.0 and gone.max() < 11.0, "%s: pucks slide %s (rings at %.1f)" % [Sandbox.GRAVITY[g][0], gone, -2.2 - TerrainZone.HOUSE.y])
	game.set_pull(0); var m := z._drop("boulder", Vector3(TerrainZone.MUD.x, 2.5, TerrainZone.MUD.y)); m.sleeping = false; m.linear_velocity = Vector3(4, 0, 0); await ticks(480)
	check(m.linear_velocity.length() < 0.3 and z.to_local(m.global_position).y > 0.4, "a boulder stays put in the mud")
	var b: PropBody = z._loose[0][0]; b.sleeping = false; b.apply_central_impulse(Vector3(-1, 0, 0) * b.mass * 5); var low := INF; for i in 1200: await physics_frame; low = minf(low, z.to_local(b.global_position).y)
	check(b.global_position.distance_to(b.home.origin) > 4.0 and low > 0.3, "a boulder rolls down the hill, %.1f m" % (b.global_position.distance_to(b.home.origin) * 0.1))

func _city() -> void:
	var z: CityZone = game.zones[5]; game.travel(5); z.start_run(); await ticks(120)
	for m: Machine in z.targets:
		var at := m.plate.to_global(Vector3(0, 1.15, 0)); await shoot(at, m.global_basis.z * 1.2); if not m.plate.knocked: print("      missed ", z.to_local(at))
	await ticks(5); check(not z.running and z.last > 0, "sweep ends when all %d targets are down" % z.targets.size())
	z.reset_zone(); await ticks(30); var n := {}; var fast := 0.0; var who := ""
	var barrel: PropBody = z._loose.map(func(o: Array) -> PropBody: return o[0]).filter(func(b: PropBody) -> bool: return b.kind == "fuel_barrel")[0]
	var near: Array = [["cone", 1.6], ["foam_ball", 2.4], ["red_car", 3.2]].map(func(k: Array) -> PropBody: return z._drop(k[0], z.to_local(barrel.global_position) * Vector3(1, 0, 1) + Vector3(0, 0.05, k[1])))
	await ticks(20); await shoot(barrel.global_position, Vector3(2, 0.3, 0))
	for i in 240:
		await physics_frame
		for o: Array in z._loose: if not o[0].broken and o[0].linear_velocity.length() > fast: who = "%s in tick %d" % [o[0].kind, i]; fast = maxf(fast, o[0].linear_velocity.length())
	for o: Array in z._loose: if o[0].broken or o[0].global_position.distance_to(o[0].home.origin) > 0.3: n[o[0].kind] = n.get(o[0].kind, 0) + 1
	var flew := near.map(func(b: PropBody) -> float: return snappedf(b.global_position.distance_to(b.home.origin) * 0.1, 0.01)); check(flew[0] > 0.1 and flew.max() < 1.5 and fast < 25.0, "the blast throws cone, ball and car %s m" % [flew])
	check(n.get("fuel_barrel", 0) == 3, "one barrel sets off its two neighbours: %s, fastest %.1f m/s (%s)" % [n, fast * 0.1, who])
	z.reset_zone(); game.travel(5); await ticks(30)
	check(await drive(z.to_global(Vector3(0, 0, -31))) and await drive(z.to_global(Vector3(0, 0, -36))) and await drive(z.to_global(Vector3(0, 0, -41)), 0.8), "walks down the main street, over the rubble and through the gate"); rules()

func _park() -> void:
	var z: ParkZone = game.zones[6]; game.travel(6); await ticks(60); var by := {}
	for i in z.stations.size(): by[z.stations[i].name] = z.stations[i]
	var switch := {"Trapdoor": 0, "Fan": 1, "Ball in the air": 2, "Marble run": 3, "Wrecking ball": 4, "Drawbridge": 5}
	for t: String in switch: check(not by[t].used, t + " waits")
	await hit(z._machines[0]); await ticks(360); var fell: int = by.Trapdoor.bodies.filter(func(b: PropBody) -> bool: return b.broken or b.global_position.y < b.home.origin.y - 1.5).size(); check(fell == 6, "trapdoor drops %d of 6" % fell)
	await hit(z._machines[1]); await ticks(360); var blown: int = by.Fan.bodies.filter(KnockdownZone.moved).size(); check(blown >= 6, "fan blows away %d of 7" % blown)
	for g in 3:
		game.set_pull(g); z.again(by["Ball in the air"]); await ticks(30); await hit(z._machines[2]); await ticks(900); var lo := INF; var hi := 0.0; var off := 0.0; var b: PropBody = by["Ball in the air"].bodies[0]
		for i in 600: await physics_frame; var q := z.to_local(b.global_position) - Vector3(6, 0, -9); lo = minf(lo, q.y); hi = maxf(hi, q.y); off = maxf(off, Vector2(q.x, q.z).length())
		check(lo > 1.8 and hi < 9.0 and off < 1.2, "%s: ball floats between %.1f and %.1f, at most %.1f aside" % [Sandbox.GRAVITY[g][0], lo, hi, off])
	for g in 3:
		game.set_pull(g); z.reset_zone(); await ticks(60); check(not by["Wrecking ball"].used, "wrecking ball held back"); await hit(z._machines[3]); var t := 0
		while t < 40 * 120 and not by["Wrecking ball"].used: await physics_frame; t += 1
		var toppled: int = by["Marble run"].bodies.filter(KnockdownZone.moved).size(); await ticks(500)
		var down: int = by["Wrecking ball"].bodies.filter(KnockdownZone.moved).size(); check(by["Wrecking ball"].used and down > 6, "%s: chain ran in %.1f s, %d pieces moved, wall lost %d of 28 bricks, marble at %s" % [Sandbox.GRAVITY[g][0], t / 120.0, toppled, down, z.to_local(z.marble.global_position)])
	game.set_pull(0); z.reset_zone(); await ticks(240); var worst := 0.0
	var who := ""
	for o: Array in z._loose:
		var d: float = o[0].global_position.distance_to(o[0].home.origin)
		if d > worst: worst = d; who = "%s at %s" % [o[0].kind, z.to_local(o[0].home.origin)]
	check(worst < 0.06 and z.stations.all(func(s: Dictionary) -> bool: return not s.used), "everything back in place after a reset, off by %.1f mm (%s)" % [worst * 100, who])

func _bridge() -> void:
	var z: ParkZone = game.zones[6]; p.feel = "arcade"; p.gait.set_feel("arcade"); p.place(z.to_global(Vector3(14, 0, -1)), 0.0); await ticks(5)
	check(not await drive(z.to_global(Vector3(14, 0, -20)), 0.8, 40.0) and z.here().z > -17.0, "cannot cross while the bridge is up")
	await hit(z._machines[5]); await ticks(240); check(z.bridge.done < 0.5, "bridge waits while he stands under it")
	await drive(z.to_global(Vector3(14, 0, -9)), 0.5, 30.0); await ticks(360); check(z.bridge.done == 1.0 and not z.bridge.falling, "bridge comes down once he steps back")
	check(await drive(z.to_global(Vector3(14, 0, -20)), 0.6) and not z.again(z.stations[5]), "stands on the bridge, and it refuses to go up under him")
	check(await drive(z.to_global(Vector3(14, 0, -32)), 0.8), "walks across and down the other side"); rules()
	check(z.again(z.stations[5]) and z.bridge.done == 0.0, "goes up again")
	game.travel(3); check(z != game.zones[3] and game.zones[3].action().text == "Fit the gripper arm", "workshop offers the arm"); game.zones[3].action().call.call(); check(game.zones[3].action().text == "Fit the howitzer", "then the howitzer"); game.zones[3].action().call.call(); check(not p.arm_fitted and p.rig.node("cannon").visible, "and the howitzer is back on")
