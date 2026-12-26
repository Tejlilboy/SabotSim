extends SceneTree
## Battle district and its tanks. godot --headless --fixed-fps 120 --path . -s tests/test_battle.gd -- 0..4
## 0 streets and driving, 1 damage and practice tanks, 2 whole mission won, 3 armor, repair, knocked out, 4 deathmatch, last stand and leaving; plus the v0.13 fixes
var failed := false
var game: Sandbox
var p: SabotPlayer
var z: DistrictZone
var b: Battle
func _initialize() -> void: _go.call_deferred()
func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: failed = true
func ticks(n: int) -> void:
	for i in n: await physics_frame

func _go() -> void:
	Scores.keep = false; Sound.keep = false; Settings.keep = false; Builder.keep = false; HudLayout.keep = false
	game = load("res://scenes/sandbox.tscn").instantiate(); root.add_child(game); game.hands_off(); p = game.player; b = game.battle; z = b.zone; b._rng.seed = 3; seed(5); await ticks(10)
	var only := OS.get_cmdline_user_args(); var all := [_streets, _damage, _win, _armor, _modes]
	for i in all.size(): if not only or int(only[0]) == i: await all[i].call()
	HitSounds.silence(); p.quiet(); await ticks(40); b._clear(); game.queue_free(); await ticks(5); quit(1 if failed else 0)

func tank(kind: String, at: Vector3, heading := 0.0) -> Tank:
	var t := Tank.new(kind); t.player = p; z.add_child(t); t.global_transform = Transform3D(Basis(Vector3.UP, heading), at); t.heading = heading; t._rot = heading; return t
## One gel at the middle of the tank from a direction.
func shoot(t: Tank, way: Vector3) -> void: p.gun.launch(t.global_position + Vector3(0, 0.7, 0) - way * 3.5, way * p.gun.speed()); await ticks(8)

func _streets() -> void:
	game.travel(game.zones.find(z)); await ticks(5); check(p.body.wall(p.gait.body_transform(), Vector3.ZERO).d > 0.0, "the start is free")
	var gap := z.to_local(p.gait.pos).z; check(gap < -50.0 and z.nearest(p.gait.pos) == "a1" and game.zone == z, "fast travel ends in the middle of the streets, not at the gate"); game.reset_zone(z); await ticks(3); check(z.to_local(p.gait.pos).z < -50.0, "so does a reset")
	for i in 4: check(z.open(p.gait.pos + Vector3(0, 1.5, 0), p.gait.pos + Vector3(0, 1.5, -12).rotated(Vector3.UP, i * PI / 2)), "open street on side %d" % i)
	# every street is wide enough for the heaviest tank, on both sides
	var s := BoxShape3D.new(); s.size = Vector3(3.0, 1.6, 4.9); var q := PhysicsShapeQueryParameters3D.new(); q.shape = s; q.collision_mask = Props.WORLD; var bad := 0; var n := 0
	for a: String in z.nodes():
		check(z.next_to(a).size() >= 2, "%s: %d roads" % [a, z.next_to(a).size()])
		for to: String in z.nodes():
			if to == a: continue
			var way := [z.node_at(a)] + z.route(a, to, z.node_at(a))
			for k in way.size() - 1:
				var far: float = way[k].distance_to(way[k + 1]); if far < 0.05: continue
				for i in int(far / 2.0) + 1: q.transform = Transform3D(Basis.looking_at(way[k + 1] - way[k]), (way[k] as Vector3).lerp(way[k + 1], i * 2.0 / maxf(far, 2.0)) + Vector3(0, 1.0, 0)); n += 1; var hit := root.world_3d.direct_space_state.intersect_shape(q, 1); if not hit.is_empty(): bad += 1; if bad < 12: print("      %s to %s blocked at %s" % [a, to, z.to_local(q.transform.origin)])
	check(z.houses > 60, "%d buildings" % z.houses)
	check(bad == 0, "tanks fit through every street: %d of %d places blocked" % [bad, n])
	# a tank drives across the whole district
	game.set_physics_process(false); b.running = true; p.place(Vector3(0, 0, 0), 0.0)
	var t := tank("light", z.node_at("a1")); t.battle = b; b.tanks = [t]; b._wait = 999.0; t.path = z.route("a1", "e4", t.global_position); var secs := 0.0; var far := z.node_at("e4")
	while t.global_position.distance_to(far) > 10.0 and secs < 200: await ticks(12); secs += 0.1; b._wait = 999.0
	check(t.global_position.distance_to(far) < 12.0, "a tank crosses the district in %.0f s" % secs)
	# Sabot goes down the first street and through an alley
	game.set_physics_process(true); b._clear(); p.place(z.global_position, 0.0); p.gait.set_feel("arcade"); p.feel = "arcade"
	for to: Vector3 in [Vector3(3.0, 0, -16), Vector3(4.5, 0, -40), Vector3(4.5, 0, -57), Vector3(22, 0, -57)]:
		var goal := z.to_global(to); var left := 60.0
		while left > 0.0:
			var d := goal - p.gait.pos; d.y = 0; if d.length() < 1.0: break
			var l := Basis(Vector3.UP, -p.gait.yaw) * d.normalized(); p.stick = Vector2(l.x, -l.z); p.turn = clampf(wrapf(atan2(-d.x, -d.z) - p.gait.yaw, -PI, PI) * -2.0, -1, 1); await ticks(2); left -= 1.0 / 60
		check(left > 0.0, "Sabot walks to %s" % to)
	p.stick = Vector2.ZERO; p.turn = 0.0

func _damage() -> void:
	game.travel(game.zones.find(z)); var at := z.to_global(Vector3(3, 0, -16)); var hp := []
	for way: Vector3 in [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1)]: var t := tank("medium", at); await ticks(3); await shoot(t, way); hp.append(t.data.hp - t.hp); t.remove(); await ticks(3)
	check(hp[0] > 3 and hp[0] < hp[1] and hp[1] < hp[2], "a hit costs %.0f in front, %.0f at the side, %.0f from behind" % hp)
	var t := tank("medium", at); await ticks(3); p.gun.heavy = true; await shoot(t, Vector3(1, 0, 0)); p.gun.heavy = false; var hard: float = t.data.hp - t.hp; check(hard > hp[1] * 1.8, "a heavy round costs %.0f" % hard)
	t.hurt(500.0); await ticks(480); print("      turret ended at ", t._lid.global_position - at); check(t.dead and is_instance_valid(t._lid) and t._lid.global_position.y > -0.1 and t._lid.global_position.distance_to(at) > 0.5, "destroyed: the turret flies off and lands"); t.remove()
	# a barrel next to it
	t = tank("light", at); var k := Props.make("fuel_barrel"); z.add_child(k); k.global_position = at + Vector3(2.0, 0.55, 0); await ticks(70); k.smash(k.global_position, Vector3.UP * 0.1); await ticks(5); check(t.hp < t.data.hp - 20, "a red barrel costs it %.0f" % (t.data.hp - t.hp)); t.remove(); k.queue_free()
	# practice tank from the spawn menu
	var made := game.builder._add("tank_medium", Transform3D(Basis.IDENTITY, at)); await ticks(5); var m: Tank = made.find_children("*", "Tank", true, false)[0]; var hits := [0]; made.hit.connect(func() -> void: hits[0] += 1); m.hurt(999.0); await ticks(30); check(m.dead and hits[0] == 1, "a practice tank can set off a link"); made.reset_zone(); await ticks(3); check(not m.dead and m.hp == m.data.hp and m.turret.get_parent() == m.chassis, "and is whole after a reset")
	game.builder.clear(); await ticks(3)
	# --- fixes ---
	var bare := game.find_children("*", "AnimatableBody3D", true, false).filter(func(o: Node) -> bool: return (o is Plate or o is Flap or o is WalkSeesaw) and o.find_children("*", "MeshInstance3D", true, false).is_empty()); check(bare.is_empty(), "everything that moves keeps its own picture: %d without" % bare.size())
	var c := Props.make("carton"); z.add_child(c); c.global_position = at + Vector3(0, 0.6, 0); await ticks(60); p.gun.launch(c.global_position + Vector3(0, 0.75, 0), Vector3.DOWN * 2.0); await ticks(120); var g: Dictionary = p.gun.gels[0]; var lay: float = g.pos.y; c.queue_free(); await ticks(200); check(g.still and lay > 1.0 and g.pos.y < 0.2, "a gel falls when what it lay on is gone: %.2f to %.2f" % [lay, g.pos.y])
	var city: CityZone = game.zones[5]; var row: Array = city._loose.map(func(o: Array) -> PropBody: return o[0]).filter(func(o: PropBody) -> bool: return o.data.has("blast")); row[0].smash(row[0].global_position, Vector3.UP); city.reset_zone(); await ticks(120); check(not row.any(func(o: PropBody) -> bool: return o.broken), "a reset right after an explosion leaves all barrels whole")
	game.builder._add("platform", Transform3D(Basis.IDENTITY, game.zones[0].global_position)); await ticks(3); game.travel(0); await ticks(5); check(p.body.wall(p.gait.body_transform(), Vector3.ZERO).d > 0.0 and p.gait.pos.distance_to(game.zones[0].global_position) > 2.5, "he never arrives inside something that was built"); game.builder.clear()
	var course: CourseZone = game.zones[2]; course.running = true; course.next = 4; game.travel(1); check(not course.running, "a run stops when he goes to another zone")

## Fires from Sabot's place at any tank he could see, like a steady player.
func _fight(limit: float) -> void:
	var t := 0.0
	while b.running and t < limit:
		await ticks(48); t += 0.4
		for e: Tank in b.alive():
			var from := p.gait.pos + Vector3(0, 2.3, 0); var to := e.global_position + Vector3(0, 0.8, 0)
			if e.sees and from.distance_to(to) < 60: var d := (to - from).normalized(); p.gun.fired += 1; p.gun.launch(from + d * 3.0, (d + Vector3(0, from.distance_to(to) * 0.00006, 0)).normalized() * p.gun.speed()); break

func _win() -> void:
	Settings.change("battle_level", "easy"); b.start("sweep"); check(b.running and p.gait.pos.distance_to(z.start()) < 0.1, "mission starts"); var most := 0
	p.place(z.node_at("a1"), 0.0); await ticks(200); most = b.tanks.size(); check(most == 2, "first group: %d tanks" % most)
	await _fight(420.0); check(not b.running and b.kills == 8, "%d tanks destroyed in %s, armor %.0f" % [b.kills, CourseZone.clock(b.time), b.armor]); check(b.result.size() == 5 and b.tanks.is_empty(), "result: %s" % [b.result])
	await ticks(120 * 27); check(z.get_children().filter(func(n: Node) -> bool: return n is Tank or n is RigidBody3D and not n is PropBody and not n is Debris).is_empty(), "wrecks are gone after a while")

func _armor() -> void:
	for l: String in Battle.LEVELS:      # standing still in the open must end badly, sooner on hard
		Settings.change("battle_level", l); b.start("sweep"); p.place(z.node_at("b2"), 0.0); var t := 0.0
		while b.running and t < 240.0: await ticks(60); t += 0.5
		print("      %s: standing still ends after %.0f s" % [l, t]); check(not b.running and t > 8.0, "%s: knocked out, but not at once" % l)
	Settings.change("battle_level", "normal"); b.start("sweep"); b._wait = 999.0; b.safe = 0.0; b.armor = 40.0; p.place(z.to_global(z.pads[0].at), 0.0)
	for i in 12: b._wait = 999.0; await ticks(120)
	check(b.armor > 95.0 and z.pads[0].left < 5.0, "a pad repairs %.0f, then it is used up: %.0f" % [b.armor - 40, z.pads[0].left]); b.stop()

func _modes() -> void:
	b.start("deathmatch"); p.place(z.node_at("b2"), 0.0); b.time = Battle.MATCH - 40.0; b.safe = 0.0; await ticks(1000); check(b.tanks.size() >= 2 and b.tanks.size() <= 4, "%d tanks at once" % b.tanks.size())
	b.safe = 0.0; b.armor = 1.0; b.hurt(10.0, Vector3.ZERO); check(b.running and b.lost == 1 and b.armor == 100.0, "knocked out: back at the start with full armor"); 
	for e: Tank in b.alive(): e.hurt(999)
	check(b.kills >= 2 and b.points >= 2, "%d points" % b.points)
	await ticks(120 * 34); check(not b.running and b.result[0].begins_with("Time is up"), "ends by itself: %s" % [b.result])
	b.start("stand"); await ticks(260)
	for w in 3:
		for e: Tank in b.alive(): e.hurt(999)
		await ticks(400)
	check(b.wave == 4 and b.tanks.size() == 5, "wave %d has %d tanks" % [b.wave, b.tanks.size()]); game.travel(0); await ticks(5); check(not b.running and b.tanks.is_empty(), "going to another zone ends it")
	check(not Blast.hurts.is_valid(), "and barrels no longer count")
	# results leave the screen again
	var hud := game.hud; b.start("sweep"); check(b.running, "mission runs"); b.stop(); game._process(0.0); check(b.said_for > 0.0 and not hud.result_shows(), "first the title"); await ticks(330); game._process(0.0); check(hud.result_shows(), "then the result"); await ticks(1230); game._process(0.0); check(not hud.result_shows() and b.said_for <= 0.0, "and both are gone by themselves")
	b.start("sweep"); b.stop(); await ticks(330); game.travel(3); game._process(0.0); check(not hud.result_shows() and b.said_for <= 0.0 and b.result.is_empty(), "leaving with a result on screen takes it away")
	b.start("sweep"); await ticks(30); game.travel(0); game._process(0.0); check(not b.running and not hud.result_shows() and b.said_for <= 0.0, "leaving during a mission leaves nothing behind")
	b.start("sweep"); await ticks(30); p.place(Vector3(0, 0, 34), 0.0); await ticks(600); game._process(0.0); check(game.zone == game.zones[3] and not b.running and not hud.result_shows() and b.said_for <= 0.0, "nor does walking out")
	for q: Array in [[0, "Pop-up", func(r: Zone) -> void: r._result = "Pop-up run: 3 hits"], [2, "Finished", func(r: Zone) -> void: r.last = 20.0], [4, "All flags", func(r: Zone) -> void: r.last = 20.0], [5, "City cleared", func(r: Zone) -> void: r.last = 20.0]]:
		var r: Zone = game.zones[q[0]]; game.travel(q[0]); q[2].call(r); r.news = Zone.NEWS; await ticks(5); var one := r.status(); await ticks(1230); check(one.begins_with(q[1]) and not r.status().begins_with(q[1]), "%s: the result goes away by itself" % r.name)
		q[2].call(r); r.news = Zone.NEWS; game.travel(3); check(not r.status().begins_with(q[1]), "%s: and when he leaves" % r.name)
