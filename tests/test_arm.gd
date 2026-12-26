extends SceneTree
## godot --headless --fixed-fps 120 --path . -s tests/test_arm.gd -- 0..3
## 0 joint math and limits, 1 sitting, gripping and stacking, 2 sorting and refusals, 3 the crane. Everything goes through the same inputs a driver uses.
var failed := false
var game: Sandbox
var p: SabotPlayer
var z: WorkshopZone
func _initialize() -> void: _go.call_deferred()
func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: failed = true
func ticks(n: int) -> void:
	for i in n: await physics_frame

func _go() -> void:
	Scores.keep = false; Sound.keep = false; Settings.keep = false; Builder.keep = false; HudLayout.keep = false
	var only := OS.get_cmdline_user_args()
	game = load("res://scenes/sandbox.tscn").instantiate(); root.add_child(game); game.hands_off(); p = game.player; z = game.zones[3]; await ticks(5)
	for i in 4:
		if only and int(only[0]) != i: continue
		await [_math, _stack, _sort, _crane][i].call()
	HitSounds.silence(); p.quiet(); await ticks(40); game.queue_free(); await ticks(5); quit(1 if failed else 0)

func _math() -> void:
	p.set_tool(true); var lim: Dictionary = p.rig.rig.arm.limits_deg; var rng := RandomNumberGenerator.new(); rng.seed = 5; var worst := 0.0; var n := 0; var model := 0.0
	for i in 4000:
		var a := {"shoulder": rng.randf_range(-50, 120), "elbow": rng.randf_range(-100, 55), "wrist": rng.randf_range(-75, 75)}
		var f := ArmIK.forward(a); var s := ArmIK.solve(f.grip.x, f.grip.y, f.tilt, lim)
		if not s.ok: failed = true; continue
		n += 1; worst = maxf(worst, ArmIK.forward(s).grip.distance_to(f.grip))
		if i < 300:
			var sw := rng.randf_range(-90, 90); p.rig.set_arm(sw, a.shoulder, a.elbow, a.wrist, 0)
			var want := p.rig.body.global_transform * (Vector3(0, 0, ArmIK.AXIS_Z) + Basis(Vector3.UP, deg_to_rad(sw)) * Vector3(0, f.grip.y, -f.grip.x)); model = maxf(model, want.distance_to(p.arm.grip().origin))
	check(n == 4000 and worst < 0.0005, "arm math: %d of 4000 poses found again, worst %.4f mm" % [n, worst * 100])
	check(model < 0.003, "it matches the CAD model to %.3f mm" % (model * 100))
	check(ArmIK.gap(68) > 0.27 and ArmIK.gap(0) < 0.02 and absf(ArmIK.gap(ArmIK.claw_for(0.2)) - 0.2) < 0.001, "claw opens %.1f cm" % (ArmIK.gap(68) * 10))

func dock(i: int) -> void:
	game.travel(3); if not p.arm_fitted: p.set_tool(true)
	p.place(z.to_global(Vector3(z.DOCKS[i][1], 0, z.DOCK_Z)), 0.0); await ticks(10); p.toggle_mode()
	for k in 900:
		await physics_frame
		if p.arm.ready_to_work: return

## Steers the claw to a world position with stick inputs. Lifts first when asked, like a careful driver.
func go(at: Vector3, tilt: float, secs := 5.0) -> float:
	var off := INF
	for k in int(secs * 120):
		var l := p.rig.body.to_local(at) - Vector3(0, 0, ArmIK.AXIS_Z); var sw := rad_to_deg(atan2(-l.x, -l.z)); var a := p.arm
		var d := Vector3(Vector2(l.x, l.z).length() - a.spot.x, l.y - a.spot.y, sw - a.angles.swivel)
		p.stick = Vector2(clampf(-d.z * 0.12, -1, 1), clampf(d.x * 6, -1, 1)); p.tilt = clampf(d.y * 6, -1, 1); p.turn = clampf((a.spot.z - tilt) * 0.1, -1, 1) if tilt >= 0.0 else 0.0
		await physics_frame
		off = a.grip().origin.distance_to(at)
		if off < 0.012: break
	p.stick = Vector2.ZERO; p.tilt = 0; p.turn = 0; await ticks(3); return off
func claw(v: float, n := 110) -> void: p.squeeze = v; await ticks(n); p.squeeze = 0.0

func fetch(b: PropBody, to: Vector3, tilt := 65.0) -> bool:
	await go(b.global_position + Vector3(0, 0.7, 0), tilt); await go(b.global_position + Vector3(0, 0.02, 0), -1.0); var stuck := p.arm.blocked; await claw(1.0)
	if not p.arm.held: print("      missed: grip ", p.arm.grip().origin, " object ", b.global_position, " spot ", p.arm.spot, " claw ", p.arm.claw, " blocked ", stuck); return false
	await go(b.global_position + Vector3(0, 0.9, 0), tilt); var above := Vector3(to.x, maxf(to.y + 0.25, b.global_position.y), to.z)
	await go(above, tilt); await go(to, -1.0); await ticks(20); await claw(-1.0, 60); await go(p.arm.grip().origin + Vector3(0, 0.6, 0), tilt, 2.0); return true

func _stack() -> void:
	game.travel(3); check(z.action().text == "Fit the gripper arm", "the workshop offers the arm"); z.action().call.call(); check(p.arm_fitted and not p.rig.node("cannon").visible and p.rig.node("arm_mount").visible, "only one tool is on the mount")
	await dock(1); var y := p.rig.body.global_position.y; check(p.sit == 1.0 and absf(y - (0.017 - 0.4)) < 0.01, "he sits 4 cm lower: %.1f cm" % ((0.017 - y) * 10))
	var reach := 0; for l: String in SabotGait.LEGS: if not p.rig.angles[l].ok: reach += 1
	check(reach == 0, "all legs reach while sitting")
	var at := p.gait.pos; p.stick = Vector2(0, 1); await ticks(60); p.stick = Vector2.ZERO; check(p.gait.pos == at and not p.gait.is_walking(), "he cannot walk while sitting"); check(p.gun.fired == 0, "no cannon in arm mode")
	# push hard at the floor, his own legs and every limit: the claw must never go through
	var low := INF
	for d: Array in [[0, -1, -1, 0], [1, 1, -1, 0], [-1, 0, -1, 1], [1, -1, -1, -1], [-1, 1, -1, 0], [0, 0, 1, 0]]:
		p.stick = Vector2(d[0], d[1]); p.tilt = d[2]; p.turn = d[3]
		for k in 260: await physics_frame; low = minf(low, p.arm.grip().origin.y)
	p.stick = Vector2.ZERO; p.tilt = 0; p.turn = 0; check(low > 0.0, "the claw stays above the floor: lowest %.1f mm" % (low * 100))
	z.reset_bench("Stacking"); await go(z.to_global(Vector3(0, 1.2, z.DOCK_Z - 1.8)), 50.0); await claw(-1.0)
	var spot := z.to_global(Vector3(0, 0.12, z.DOCK_Z - 2.35)); var got := 0; var top := 0.0
	for i in [4, 1, 3, 0]:
		var b: PropBody = z.bodies.Stacking[i]
		if await fetch(b, spot + Vector3(0, top + Props.height(b.kind) / 2 + 0.015, 0)): got += 1; top += Props.height(b.kind)
	await ticks(200); check(got == 4 and z.tower == 4, "built a tower with the claw: picked up %d, %d high" % [got, z.tower])
	p.toggle_mode(); var n := 0
	while (p.sit > 0.0 or not p.arm.home) and n < 1200: await physics_frame; n += 1
	at = p.gait.pos; p.stick = Vector2(0, -1); await ticks(240); p.stick = Vector2.ZERO; check(p.gait.pos.distance_to(at) > 0.8, "folds the arm, stands up and walks off after %.1f s" % (n / 120.0))

func _sort() -> void:
	await dock(0); await claw(-1.0); var got := 0; var near := INF
	for b: PropBody in z.bodies.Sorting:
		var bin := z.to_global(Vector3(-10 + z.BINS[b.kind] + (got / 2 - 1) * 0.25, 0.42, z.DOCK_Z - 2.35))
		if await fetch(b, bin): got += 1
		p.update_views(1.0); near = minf(near, p.cam.global_position.distance_to(p.arm.grip().origin))
	for x in [-1.2, 0.0, 1.2]:
		await go(z.to_global(Vector3(-10 + x, 0.35, z.DOCK_Z - 1.9)), 60.0, 2.0)
		for i in 60: p.update_views(1.0 / 60)
		near = minf(near, p.cam.global_position.distance_to(p.arm.grip().origin))
	await go(p.arm.grip().origin + Vector3(0, 1.0, 0), 60.0, 2.0)
	check(near > 3.5, "the camera stays back from the claw at the bins: nearest %.0f cm" % (near * 10))
	await ticks(120); check(z.sorted == 6, "sorted %d of 6 cubes with the claw, picked up %d" % [z.sorted, got])
	var words := []; p.arm.said.connect(func(t: String) -> void: words.append(t))
	for k: Array in [["paper_cup", "Too wide for the claw"]]:
		var b := Props.make(k[0]); game.add_child(b); b.global_position = z.to_global(Vector3(-10, 0.6, z.DOCK_Z - 1.6)); await ticks(30); await go(b.global_position + Vector3(0, 0.3, 0.0), 60.0, 3.0); await claw(1.0); check(not p.arm.held and k[1] in words, "%s: %s" % [k[0], words]); b.queue_free()
	z.reset_zone(); await ticks(60); check(z.bodies.Sorting.all(func(b: PropBody) -> bool: return b.global_position.distance_to(b.home.origin) < 0.05), "reset puts the bench back")

func _crane() -> void:
	await dock(2); await claw(-1.0); var cr := z.crane
	# work the levers with the claw
	await go(cr.side.knob() + Vector3(0, 0.5, 0), 45.0); await go(cr.side.knob(), 45.0); await claw(1.0); check(p.arm.handle == cr.side, "the claw takes the lever")
	var x := cr._x; await go(cr.side.global_position + Vector3(-0.35, 0.45, 0), 45.0, 1.5); await ticks(60); check(cr.side.value < -0.5 and cr._x < x - 0.8, "lever left moves the crane left: %.1f cm" % ((cr._x - x) * 10))
	await claw(-1.0); await ticks(60); check(cr.side.value == 0.0 and not p.arm.handle, "it springs back when let go")
	await go(cr.side.knob() + Vector3(0, 0.7, 0), 60.0); var b := z.to_global(Vector3(10.7, 0.52, z.DOCK_Z - 1.95)); await go(b + Vector3(0, 0.6, 0), 60.0); await go(b, 60.0, 2.5); check(cr.on, "the claw presses the magnet button"); if not cr.on: print("      grip ", p.arm.grip().origin, " button ", b, " blocked ", p.arm.blocked, " spot ", p.arm.spot); await go(b + Vector3(0, 0.6, 0), 60.0)
	# load all three crates by setting the levers directly
	for c: PropBody in z.bodies.Crane:
		if not cr.on: cr.toggle()
		await _hook(cr, cr.to_local(c.global_position).x, 3.0); await _hook(cr, cr._x, 0.85); check(cr.held and cr.held.body == c, "magnet lifts a crate")
		await _hook(cr, cr._x, 3.0); await _hook(cr, 1.35 + z.bodies.Crane.find(c) * 1.0, 3.0); await _hook(cr, cr._x, 1.0); cr.toggle(); await ticks(60); await _hook(cr, cr._x, 3.0)
	await ticks(120); check(z.loaded == 3, "crane loaded %d of 3" % z.loaded)

func _hook(cr: Crane, x: float, y: float) -> void:
	for k in 700:
		cr.side.value = clampf((x - cr._x) * 5, -1, 1); cr.side._pulled = true; cr.lift.value = clampf((cr._y - y) * 5, -1, 1); cr.lift._pulled = true; await physics_frame
		if absf(x - cr._x) < 0.03 and absf(y - cr._y) < 0.04 or (absf(x - cr._x) < 0.03 and cr.lift.value > 0 and cr._under(cr._y - 0.02)): break
	cr.side.value = 0; cr.lift.value = 0; await ticks(20)
