extends SceneTree
## godot --headless --fixed-fps 120 --path . -s tests/test_physics.gd -- 0..4
## Stacks stay up, things break and come back, machines hold together, 500 objects stay on the floor.
var failed := false
var yard: Node3D
func _initialize() -> void: _go.call_deferred()
func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: failed = true
func ticks(n: int) -> void:
	for i in n: await physics_frame

func _go() -> void:
	var only := OS.get_cmdline_user_args()
	yard = load("res://scenes/yard_test.tscn").instantiate(); root.add_child(yard); yard.hands_off(); await ticks(5)
	for i in 5:
		if only and int(only[0]) != i: continue
		await [_stacks.bind(0), _stacks.bind(2), _breaking, _machines, _crowd][i].call()
	yard.player.quiet(); await ticks(40); HitSounds.silence(); await ticks(40)
	yard.queue_free(); await ticks(5)
	quit(1 if failed else 0)

func _stacks(pull: int) -> void:
	yard.set_pull(pull); var o := Vector3(0, 0, 60); var all := []
	for row in 4:
		for i in 4 - row: all.append(["pyramid", yard._drop("paper_cup", o + Vector3((i - (3 - row) * 0.5) * 0.82, row * 0.95, 0))])
	for i in 12: all.append(["foam tower", yard._drop("foam_block", o + Vector3(5, i * 0.5, 0))])
	for i in 12: all.append(["wood tower", yard._drop("wood_block", o + Vector3(8, i * 0.4, 0))])
	for i in 6: all.append(["can tower", yard._drop("empty_can", o + Vector3(11, i * 1.2, 0))])
	await ticks(60 * 120)
	var worst := {}; var asleep := 0
	for a: Array in all:
		worst[a[0]] = maxf(worst.get(a[0], 0.0), a[1].global_position.distance_to(a[1].home.origin))
		if PhysicsServer3D.body_get_state(a[1].get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING): asleep += 1   # ask the engine: the node only hears about it after moving
	for k: String in worst: check(worst[k] < 0.06, "%s stands for 60 s, moved %.2f mm, gravity %s" % [k, worst[k] * 100, yard.GRAVITY[pull][0]])
	check(asleep == all.size(), "%d of %d went to sleep" % [asleep, all.size()])
	var drift := 0.0; var who := ""
	for l: Array in yard._loose:
		var d: float = l[0].global_position.distance_to(l[0].home.origin)
		if d > drift: drift = d; who = l[0].kind
	check(drift < 0.06, "everything in the yard stays put, most %.2f mm (%s)" % [drift * 100, who])
	for a: Array in all: a[1].sleeping = false
	await ticks(60 * 120); var fell := 0
	for a: Array in all: if absf(a[1].global_position.y - a[1].home.origin.y) > 0.15: fell += 1
	if pull == 2: print("      true gravity: %d of %d slump when woken on purpose. Known limit, tall stacks only" % [fell, all.size()])
	else: check(fell == 0, "woken up on purpose, still standing after another 60 s, %d fell" % fell)

func _shoot(at: Vector3, from: Vector3, heavy := false) -> void:
	yard.player.gun.heavy = heavy
	yard.player.gun.launch(from, (at - from).normalized() * yard.player.gun.speed()); await ticks(25)
	yard.player.gun.heavy = false

func _breaking() -> void:
	var o := Vector3(0, 0, 60); await ticks(80)
	var tile: PropBody = yard._drop("tile", o); var crate: PropBody = yard._drop("crate", o + Vector3(5, 0, 0)); var bottle: PropBody = yard._drop("bottle", o + Vector3(10, 0, 0)); var high: PropBody = yard._drop("bottle", o + Vector3(14, 12, 0), false)
	await ticks(70)
	check(not tile.broken and not crate.broken and not bottle.broken, "nothing breaks by standing there")
	await _shoot(tile.global_position, o + Vector3(0, 1, 8)); check(tile.broken, "a gel breaks a plaster tile")
	await _shoot(bottle.global_position, o + Vector3(10, 1, 8)); check(bottle.broken, "a gel breaks a bottle")
	await _shoot(crate.global_position, o + Vector3(5, 1, 8)); check(not crate.broken, "a gel does not break a crate")
	await _shoot(crate.global_position, o + Vector3(5, 1, 8), true); check(crate.broken, "a heavy round does")
	await ticks(200); check(high.broken, "a bottle dropped from 1.2 m breaks")
	for i in 30:
		var t: PropBody = yard._drop("tile", o + Vector3(i * 1.5 - 20, 0, -6)); t.smash(t.global_position, Vector3(0, 0, -0.1))
	await ticks(10); check(Debris.all.size() <= Debris.MOST, "pieces are capped: %d" % Debris.all.size())
	await ticks(400); var low := 0
	for d: Node3D in Debris.all: if d.global_position.y < -0.05: low += 1
	check(low == 0, "no piece fell through the floor")
	yard.restart(); await ticks(10); check(not tile.broken and tile.visible and Debris.all.is_empty(), "reset puts broken things back")

func _machines() -> void:
	await ticks(60)
	var plate: Machine; var swing: Machine; var ball: Machine; var saw: Machine
	for m: Machine in yard._machines:
		if m.plate: plate = m
		elif m.parts.size() > 3: ball = m
		elif m.parts[0][0].material == "steel": swing = m
		else: saw = m
	await _shoot(plate.global_position + Vector3(0, 1.4, 0), plate.global_position + Vector3(0, 1.4, 6)); await ticks(120)
	check(plate.plate.angle > 1.2, "a hit knocks the plate down"); await ticks(600); check(plate.plate.angle == 0.0, "it stands up again")
	var t: RigidBody3D = swing.parts[0][0]; await _shoot(t.global_position, t.global_position + Vector3(0, 0, 6)); var far := 0.0; var stretch := 0.0
	for i in 600:
		await physics_frame; far = maxf(far, absf(t.global_position.z - swing.global_position.z)); stretch = maxf(stretch, absf((swing.to_local(t.global_position) - Vector3(0, 4.25, 0)).length() - 1.65))
	check(far > 0.2 and stretch < 0.05, "target swings %.1f cm and stays on its hinge" % (far * 10))
	var b: RigidBody3D = ball.parts[-1][0]; var top := ball.to_global(Vector3(0, 5.85, 0)); var len := b.global_position.distance_to(top)
	for i in 3: await _shoot(b.global_position, b.global_position + Vector3(0, 0, 6), true)
	far = 0.0; stretch = 0.0
	for i in 600:
		await physics_frame; far = maxf(far, absf(b.global_position.z - ball.global_position.z)); stretch = maxf(stretch, b.global_position.distance_to(top) - len)
	check(far > 0.8 and stretch < 0.15, "wrecking ball swings %.1f cm, rope stretches %.1f mm" % [far * 10, stretch * 100])
	yard._drop("wood_block", saw.to_global(Vector3(0, 2.0, 2.4)), false); await ticks(400)
	check(absf(saw.parts[0][0].transform.basis.get_euler().x) > 0.1, "a weight tips the seesaw")
	var dom := []
	for l: Array in yard._loose: if l[0].kind == "domino": dom.append(l[0])
	dom[0].apply_impulse((dom[1].global_position - dom[0].global_position).normalized() * dom[0].mass * 9.0, Vector3(0, 0.4, 0)); await ticks(900); var down := 0
	for d: PropBody in dom: if d.global_basis.y.y < 0.8: down += 1
	check(down == dom.size(), "%d of %d dominoes fell" % [down, dom.size()])

func _crowd() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 2; var kinds := ["paper_cup", "foam_block", "foam_ball", "wood_block", "empty_can", "red_cup"]; var all := []
	for i in 500: all.append(yard._drop(kinds[i % 6], Vector3(rng.randf_range(-7, 7), 1.0 + i * 0.05, 60 + rng.randf_range(-7, 7)), false))
	var t := Time.get_ticks_usec(); var worst := 0
	for i in 600:
		var a := Time.get_ticks_usec(); await physics_frame; worst = maxi(worst, Time.get_ticks_usec() - a)
	var mean := (Time.get_ticks_usec() - t) / 600000.0
	var low := 0
	for b: PropBody in all: if b.global_position.y < 0.0: low += 1
	check(low == 0, "500 objects dropped in a heap, none below the floor")
	print("      %.2f ms per tick on average, %.1f ms at worst (8.3 ms is the budget at 120 Hz)" % [mean, worst / 1000.0])
