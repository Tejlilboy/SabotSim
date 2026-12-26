extends SceneTree
## godot --headless --path . -s tests/test_terrain.gd            (add "-- real" or "-- arcade" for one half)
## Walks over ramps, stairs, rubble, hills, gaps, walls and ledges and checks the walking rules.
const DT := 1.0 / 120.0
const SIDE := {"FL": 0, "RL": 0, "FR": 1, "RR": 1}
var rig: SabotRig
var failed := false

static func noise_steps(x: float, z: float, h: float, cell: float) -> float:
	return (hash(Vector2i(floori(x / cell), floori(z / cell))) % 1000) / 1000.0 * h

func lands() -> Dictionary:
	return {
		"ramp 20 deg": [func(_x: float, z: float) -> float: return clampf(-z - 3.0, 0, 8) * 0.364, 8.0],
		"side slope 15 deg": [func(x: float, _z: float) -> float: return x * 0.268, 8.0],
		"ramp down": [func(_x: float, z: float) -> float: return -clampf(-z - 3.0, 0, 8) * 0.364, 8.0],
		"stairs up 2 cm": [func(_x: float, z: float) -> float: return clampf(floorf((-z - 2.0) / 0.9), 0, 10) * 0.2, 6.0],
		"stairs down 2 cm": [func(_x: float, z: float) -> float: return -clampf(floorf((-z - 2.0) / 0.9), 0, 10) * 0.2, 6.0],
		"rubble 1.5 cm": [func(x: float, z: float) -> float: return noise_steps(x, z, 0.15, 0.6) if z < -2 else 0.0, 7.0],
		"hills": [func(x: float, z: float) -> float: return 0.35 * (sin(x * 0.7) + sin(z * 0.6)), 8.0],
		"gap 4 cm": [func(_x: float, z: float) -> float: return -5.0 if z < -4.0 and z > -4.4 else 0.0, 8.0],
		"wall": [func(_x: float, z: float) -> float: return 3.0 if z < -5.0 else 0.0, -5.0],
		"ledge": [func(_x: float, z: float) -> float: return -5.0 if z < -5.0 else 0.0, -5.0],
	}

func _initialize() -> void: _go.call_deferred()

func _go() -> void:
	rig = SabotRig.new(); root.add_child(rig); rig.load_skin("redwhite")
	var only := OS.get_cmdline_user_args()
	for feel: String in (only if only else PackedStringArray(["real", "arcade"])):
		print("\n== ", feel.to_upper())
		var all := lands()
		for n: String in all:
			for drive: Array in [["forward", Vector2(0, 1), 0.0], ["diagonal", Vector2(0.5, 0.866), 0.0], ["half + turn", Vector2(0, 0.6), 0.15]]:
				_walk(feel, n, all[n][0], all[n][1], drive)
	quit(1 if failed else 0)

func _walk(feel: String, land: String, h: Callable, goal: float, drive: Array) -> void:
	var g := SabotGait.new(rig.rig); g.set_feel(feel); g.ground = h; g.reset(Vector3.ZERO, 0.0)
	var bad := {}; var slide := 0.0; var fast := 0.0; var land_jump := 0.0; var under := 0.0; var tilt_rate := 0.0; var y_rate := 0.0
	var secs := (absf(goal) + 3.0) / g.top_speed() * 1.6
	var prev_b := g.body_transform(); var farthest := 0.0; var idle_push := 0.0
	var total := int((secs + 4.0) / DT)
	for i in total:
		var push := i * DT < secs
		var was: Dictionary = g.air.duplicate(); var old: Dictionary = g.feet.duplicate()
		g.update(DT, drive[1] if push else Vector2.ZERO, drive[2] if push else 0.0)
		var b := g.body_transform(); rig.body.global_transform = b
		tilt_rate = maxf(tilt_rate, rad_to_deg(b.basis.y.angle_to(prev_b.basis.y)) / DT)
		y_rate = maxf(y_rate, absf(b.origin.y - prev_b.origin.y) / DT); prev_b = b
		farthest = maxf(farthest, Vector2(g.pos.x, g.pos.z).length())
		if push and not g.is_walking(): idle_push += DT
		var up := []
		for l: String in SabotGait.LEGS:
			if not rig.set_foot(l, g.feet[l]): bad["out of reach " + ("in the air" if g.air[l] else "planted")] = bad.get("out of reach " + ("in the air" if g.air[l] else "planted"), 0) + 1
			var p: Vector3 = g.feet[l]
			under = maxf(under, h.call(p.x, p.z) - 0.017 - p.y)
			var d := p.distance_to(old[l])
			if not g.air[l] and not was[l]: slide = maxf(slide, d)
			elif was[l] and not g.air[l]: land_jump = maxf(land_jump, d)
			else: fast = maxf(fast, d / DT)
			if g.air[l]: up.append(l)
		if up.size() > 2 or (up.size() == 2 and SIDE[up[0]] == SIDE[up[1]]): bad["lift rule"] = 1
	if slide > 0.0001: bad["planted foot slid"] = 1
	if g.is_walking(): bad["still stepping after release"] = 1
	if fast > 35.0: bad["foot jerked"] = 1
	if land_jump > 0.06: bad["touchdown jump"] = 1
	if goal > 0 and drive[0] != "half + turn" and farthest < goal: bad["did not get there"] = 1
	if goal < 0:
		for l: String in SabotGait.LEGS:
			if g.feet[l].z < goal: bad["foot past the edge"] = 1
		if drive[0] == "forward" and idle_push < 1.0: bad["kept stepping against it"] = 1
	if bad: failed = true
	print("%-18s %-12s went %4.1f  held %4d  land jump %.1f mm  foot %.0f cm/s  body %.0f deg/s %.0f cm/s  under %.1f mm  %s" % [land, drive[0], farthest, g.held, land_jump * 100, fast * 10, tilt_rate, y_rate * 10, under * 100, bad if bad else "ok"])
