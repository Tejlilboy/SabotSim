extends SceneTree
## godot --headless --fixed-fps 120 --path . -s tests/test_yard.gd
## Drives the real yard: colliders, slopes and loose objects. Add "-- 0".."-- 7" for one check.
const RUNS := [   # name, start, heading, seconds, least distance, highest ground reached at least
	["pyramid", Vector3(0, 0, 0), 0.0, 8.0, 7.0, 0.0], ["ramp", Vector3(-9, 0, -2), 0.0, 14.0, 20.0, 1.9],
	["stairs", Vector3(9, 0, -2), 0.0, 17.0, 20.0, 1.3], ["rubble", Vector3(-20, 0, -2), 0.0, 13.0, 14.0, 0.05],
	["hills", Vector3(20, 0, 0), 0.0, 17.0, 22.0, 0.3], ["stones", Vector3(0, 0, 9), PI, 16.0, 19.0, 0.55],
	["tunnel", Vector3(-11, 0, 9), PI, 11.0, 14.0, 0.0], ["left alone", Vector3(0, 0, 0), 0.0, 20.0, 0.0, 0.0]]
var yard: Node3D
var failed := false

func _initialize() -> void: _go.call_deferred()

func _go() -> void:
	var only := OS.get_cmdline_user_args()
	for i in RUNS.size():
		if only and int(only[0]) != i: continue
		yard = load("res://scenes/yard_test.tscn").instantiate(); root.add_child(yard)
		yard.set_process(false); yard.set_process_unhandled_input(false)
		await _drive(RUNS[i])
		yard.queue_free(); await process_frame
	quit(1 if failed else 0)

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
