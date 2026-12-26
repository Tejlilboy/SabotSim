extends SceneTree
## godot --headless --fixed-fps 120 --path . -s tests/test_gun.gd
## Gels never pass through walls, the marker tells the truth, and the gun obeys its rules.
var failed := false
var yard: Node3D
func _initialize() -> void: _go.call_deferred()
func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: failed = true
func ticks(n: int) -> void:
	for i in n: await physics_frame

func _go() -> void:
	yard = load("res://scenes/yard_test.tscn").instantiate(); root.add_child(yard); yard.hands_off()
	await ticks(60)
	var p: SabotPlayer = yard.player; var gun := p.gun
	for g: float in [19.6, 98.1]:
		gun.gravity = g
		# a paper-thin wall, 0.2 mm, hit at every angle and speed
		var wall := StaticBody3D.new(); wall.collision_layer = Props.WORLD; var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(60, 60, 0.002); c.shape = s; wall.add_child(c); yard.add_child(wall); wall.position = Vector3(0, 60, -100)
		await ticks(2)
		var rng := RandomNumberGenerator.new(); rng.seed = 4; var through := 0; var sent := 0
		for round in 12:
			for i in 30:
				var to := Vector3(rng.randf_range(-20, 20), rng.randf_range(45, 75), -100)
				var from := Vector3(rng.randf_range(-20, 20), 60, -100 + rng.randf_range(2, 14))
				gun.launch(from, (to - from).normalized() * rng.randf_range(30, 900)); sent += 1
			for k in 40:
				await physics_frame
				for q: Dictionary in gun.gels: if q.pos.z < -100.05: through += 1
			gun.clear()
		check(through == 0, "%d gels at a 0.2 mm wall, 3 to 90 m/s, %d went through" % [sent, through])
		wall.queue_free()
		# the marker against real shots with no spread
		var spread: float = gun.t.gel.spread_deg; var vary: float = gun.t.gel.speed_variation
		gun.t.gel.spread_deg = 0.0; gun.t.gel.speed_variation = 0.0
		var worst := 0.0; var far := 0.0
		for aim: Array in [[Vector3(38, 0, 0), 0.0, 6.0], [Vector3(38, 0, 0), 0.0, 1.0], [Vector3(38, 0, 0), 0.0, 14.0], [Vector3(38, 0, 0), 0.0, 25.0], [Vector3(38, 0, 0), 0.0, -8.0], [Vector3(60, 0, 40), PI / 2, 3.0], [Vector3(60, 0, 40), 2.0, 25.0]]:
			yard.go_to(aim[0], aim[1]); p.rig.set_gun(aim[2]); p.mode = SabotPlayer.Mode.FIRE; p.aim = aim[2]
			await ticks(60)
			var m := p.rig.node("muzzle").global_transform; var want := gun.predict(m)
			gun.clear(); gun.last_touch = Vector3.INF; gun.launch(m.origin, -m.basis.z.normalized() * gun.speed())
			var first := Vector3.INF
			for k in 900:
				await physics_frame
				if gun.last_touch != Vector3.INF: first = gun.last_touch; break
				if gun.gels.is_empty(): break
			if want.hit and first != Vector3.INF:
				worst = maxf(worst, first.distance_to(want.pos)); far = maxf(far, want.metres)
				if first.distance_to(want.pos) > 0.1: print("  marker ", want.pos, " shot ", first, " aim ", aim)
			elif want.hit: print("  no landing seen for ", aim, " expected ", want.pos)
		check(worst < 0.1, "marker error at most %.1f mm over shots up to %.1f m, gravity %.0f%%" % [worst * 100, far, g / 0.981])
		gun.t.gel.spread_deg = spread; gun.t.gel.speed_variation = vary; gun.clear()
	# weak hits bounce, hard hits burst
	yard.go_to(Vector3(60, 0, 40), 0.0); await ticks(5)
	gun.launch(Vector3(60, 3, 30), Vector3(0, -40, 0)); await ticks(60)
	check(gun.gels.size() == 1, "a 4 m/s drop bounces")
	gun.clear(); gun.launch(Vector3(60, 3, 30), Vector3(0, -300, 0)); await ticks(20)
	check(gun.gels.is_empty(), "a 30 m/s hit bursts")
	# firing rules
	yard.go_to(Vector3(38, 0, 0), 0.0); p.mode = SabotPlayer.Mode.WALK; p.fire = true; p.spin = true; gun.clear(); var n := gun.fired
	await ticks(120); check(gun.fired == n, "no shot in walk mode")
	p.toggle_mode(); await ticks(int(gun.t.gun.spin_up_s * 120) - 10)
	check(gun.fired == n, "no shot before the wheels are ready")
	await ticks(240); check(gun.fired > n + 3, "fires once ready: %d shots" % (gun.fired - n))
	await ticks(1800); check(gun.fired - n > 41, "reloads when empty and carries on: %d shots" % (gun.fired - n))
	p.fire = false; p.spin = false
	# shooting the cup pyramid
	yard.restart(); await ticks(120)
	p.mode = SabotPlayer.Mode.FIRE; var before := 0
	for o: Array in yard._loose: if o[0].global_position.distance_to(o[1].origin) > 0.3: before += 1
	var to := Vector3(31, 2.4, -13)
	for i in 14:
		var from := Vector3(38, 2, 0); gun.launch(from, (to + Vector3(randf_range(-1, 1), randf_range(-0.6, 0.8), 0) - from).normalized() * 450.0); await ticks(30)
	await ticks(200)
	var after := 0; var sunk := 0
	for o: Array in yard._loose:
		if o[0].global_position.distance_to(o[1].origin) > 0.3: after += 1
		if o[0].global_position.y < 0.0: sunk += 1
	check(before == 0, "range stacks stand still on their own"); check(after >= 4, "14 gels knock over %d objects" % after); check(sunk == 0, "nothing fell through the floor")
	# walking off again after a twist
	yard.go_to(Vector3(38, 0, 0), 0.0); p.mode = SabotPlayer.Mode.FIRE; p.turn = 1.0; p.aim = 40.0; await ticks(200); p.turn = 0.0
	p.toggle_mode(); p.stick = Vector2(0, 1); var at := p.gait.pos; var reach := 0; var slide := 0.0
	for i in 600:
		var was: Dictionary = p.gait.air.duplicate(); var old: Dictionary = p.gait.feet.duplicate()
		await physics_frame
		for l: String in SabotGait.LEGS:
			if not p.rig.angles[l].ok: reach += 1
			if not p.gait.air[l] and not was[l]: slide = maxf(slide, old[l].distance_to(p.gait.feet[l]))
	check(p.gait.pos.distance_to(at) > 2.0 and reach == 0 and slide < 0.0001, "walks off after a twisted shot: %.1f units, %d joint limits, slide %.4f" % [p.gait.pos.distance_to(at), reach, slide])
	p._click.stop(); await ticks(30)
	yard.queue_free(); await ticks(5)
	quit(1 if failed else 0)
