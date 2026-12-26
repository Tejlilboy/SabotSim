extends SceneTree
## godot --headless --path . -s tests/test_aim.gd
## Fire stance: the barrel never stops or jerks while the stick is held, one foot moves at a time, planted feet stay put.
const DT := 1.0 / 120.0
var rig: SabotRig
var failed := false
func _initialize() -> void: _go.call_deferred()

func _go() -> void:
	rig = SabotRig.new(); root.add_child(rig); rig.load_skin("redwhite")
	var flat := func(_x: float, _z: float) -> float: return 0.0
	var slope := func(x: float, z: float) -> float: return x * 0.12 - z * 0.2
	for feel: String in ["real", "arcade"]:
		var g := SabotGait.new(rig.rig); g.set_feel(feel)
		var room := ""
		for d: int in [-12, 0, 8, 14, 19]: room += "  lean %d: %.1f" % [d, rad_to_deg(g.twist_room(deg_to_rad(d)))]
		print(feel, " twist room in degrees:", room)
		for land: Array in [["flat", flat], ["slope", slope]]:
			for lean: float in [0.0, 19.0, -12.0]:
				_turn(feel, land[0], land[1], lean, func(_t: float) -> float: return 1.0)
				_turn(feel, land[0], land[1], lean, func(t: float) -> float: return 1.0 if fmod(t, 3.1) < 1.9 else -1.0)
				_turn(feel, land[0], land[1], lean, func(_t: float) -> float: return 0.0)
	quit(1 if failed else 0)

func _turn(feel: String, land: String, h: Callable, lean: float, f: Callable) -> void:
	var g := SabotGait.new(rig.rig); g.set_feel(feel); g.ground = h; g.reset(Vector3.ZERO, 0.0)
	var bad := {}; var y0 := g.yaw; var slowest := 99.0; var jerk := 0.0; var slide := 0.0; var max_twist := 0.0; var lifts := 0; var last := 0.0; var since := 0.0; var servo := 0.0; var pa := {}
	for i in int(30.0 / DT):
		var c: float = f.call(i * DT); var was: Dictionary = g.air.duplicate(); var old: Dictionary = g.feet.duplicate(); var y := g.yaw
		g.aim(DT, c, deg_to_rad(lean))
		var rate := (g.yaw - y) / DT
		jerk = maxf(jerk, absf(rate - last) / DT); last = rate
		since = since + DT if c == f.call(maxf(i - 1, 0) * DT) else 0.0
		if since > 0.6 and c != 0.0: slowest = minf(slowest, -rate * c)
		max_twist = maxf(max_twist, absf(g.twist_deg()))
		rig.body.global_transform = g.body_transform()
		var up := 0
		for l: String in SabotGait.LEGS:
			if not rig.set_foot(l, g.feet[l]): bad["out of reach"] = bad.get("out of reach", 0) + 1
			if g.air[l]: up += 1
			if g.air[l] and not was[l]: lifts += 1
			if not g.air[l] and not was[l]: slide = maxf(slide, old[l].distance_to(g.feet[l]))
			var a: Dictionary = rig.angles[l]
			if pa.has(l): for j: String in ["yaw", "raise", "knee"]: servo = maxf(servo, absf(a[j] - pa[l][j]) / DT)
			pa[l] = a
		if up > 1: bad["two feet up"] = 1
	var end := rad_to_deg(g.pitch)
	for i in int(4.0 / DT): g.aim(DT, 0.0, 0.0, true)
	if not g.is_square(): bad["did not square up"] = 1
	if slide > 0.0001: bad["slid"] = slide
	if slowest < deg_to_rad(1.5): bad["barrel stopped"] = 1
	if jerk > g.max_turn * 4.5: bad["jerk"] = jerk
	if absf(end - lean) > 0.5: bad["lean not reached"] = end
	if f.call(0.0) == 0.0 and lifts > 0: bad["stepped with no input"] = lifts
	if bad: failed = true
	print("%-6s %-5s lean %3.0f  turned %5.0f deg  slowest %4.1f deg/s  max twist %.1f  steps %d  held %d  servo %.0f deg/s  %s" % [feel, land, lean, rad_to_deg(absf(g.yaw - y0)), rad_to_deg(slowest) if slowest < 99 else 0.0, max_twist, lifts, g.held, servo, bad if bad else "ok"])
