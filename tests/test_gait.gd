extends SceneTree
## godot --headless --path . -s tests/test_gait.gd
## Add "-- real" or "-- arcade" for one half, and a part 0..3 after it (three stick strengths, then random driving).
## The parts do not depend on each other: run all eight at the same time.
## Drives the gait through every stick direction and checks the walking rules on the actual model.
const DT := 1.0 / 120.0
const SIDE := {"FL": 0, "RL": 0, "FR": 1, "RR": 1}
var rig: SabotRig
var worst := {"slide_mm": 0.0, "miss_mm": 0.0, "dir_deg": 0.0, "speed_pct": 0.0, "foot_speed_cm_s": 0.0, "servo_deg_s": 0.0, "jump_mm": 0.0}
var peak := []
var bad := {}
var held := 0; var ticks := 0
func _initialize() -> void: _go.call_deferred()
func fail(m: String) -> void: bad[m] = bad.get(m, 0) + 1

func run(g: SabotGait, secs: float, f: Callable) -> void:
	var prev := {}; var pa := {}; var hop := {}
	var h0 := g.held
	for i in int(secs / DT):
		var c: Array = f.call(i * DT)
		var was: Dictionary = g.air.duplicate(); var old: Dictionary = g.feet.duplicate()
		g.update(DT, c[0], c[1]); ticks += 1
		rig.body.global_transform = g.body_transform() * _rest
		for l: String in SabotGait.LEGS:
			if not rig.set_foot(l, g.feet[l]): fail("joint limit " + ("in the air" if g.air[l] else "on the ground"))
			var tip := rig.node(l + "_foot").global_position
			worst.miss_mm = maxf(worst.miss_mm, tip.distance_to(g.feet[l]) * 100)
			if not g.air[l] and not was[l] and prev.has(l): worst.slide_mm = maxf(worst.slide_mm, tip.distance_to(prev[l]) * 100)
			worst.foot_speed_cm_s = maxf(worst.foot_speed_cm_s, (old[l] as Vector3).distance_to(g.feet[l]) * 10 / DT)
			if was[l] and not g.air[l]: worst.jump_mm = maxf(worst.jump_mm, (old[l] as Vector3).distance_to(g.feet[l]) * 100)
			var a: Dictionary = rig.angles[l]
			if pa.has(l):
				for j: String in ["yaw", "raise", "knee"]: worst.servo_deg_s = maxf(worst.servo_deg_s, absf(a[j] - pa[l][j]) / DT)
			pa[l] = a; prev[l] = tip
		for l: String in SabotGait.LEGS:
			if g.air[l]: hop[l] = maxf(hop.get(l, 0.0), g.feet[l].y)
			elif was[l]: peak.append(hop.get(l, 0.0) * 10); hop[l] = 0.0
		var up := SabotGait.LEGS.filter(func(l: String) -> bool: return g.air[l])
		for a: String in up:
			for b: String in up:
				if a < b and SIDE[a] == SIDE[b]: fail("two feet on one side in the air")
		if up.size() > 2: fail("more than two feet in the air")
	held += g.held - h0
var _rest: Transform3D

func _make(feel: String) -> SabotGait:
	var g := SabotGait.new(rig.rig); g.set_feel(feel); return g

func _go() -> void:
	rig = SabotRig.new(); root.add_child(rig); rig.load_skin("redwhite"); _rest = Transform3D.IDENTITY
	var only := OS.get_cmdline_user_args()
	var part := int(only[1]) if only.size() > 1 else -1
	for feel: String in (only.slice(0, 1) if only else PackedStringArray(["real", "arcade"])):
		for k: String in worst: worst[k] = 0.0
		peak = []; held = 0; ticks = 0; print("\n== ", feel.to_upper())
		var top := 0.0; var n := 0; var slow := {}
		var mags := [0.25, 0.5, 1.0]
		for mag: float in (mags if part < 0 else mags.slice(part, part + 1)):
			for deg in range(0, 360, 15):
				for turn: float in [0.0, -1.0, 1.0]:
					var g := _make(feel); top = g.top_speed()
					var s := Vector2(sin(deg_to_rad(deg)), cos(deg_to_rad(deg))) * mag
					run(g, 2.7, func(_t: float) -> Array: return [s, turn])
					var p0 := g.pos
					run(g, 1.8, func(_t: float) -> Array: return [s, turn])
					if turn == 0.0:
						var d := Vector2(g.pos.x - p0.x, -(g.pos.z - p0.z))
						worst.dir_deg = maxf(worst.dir_deg, absf(rad_to_deg(d.angle_to(s))))
						worst.speed_pct = maxf(worst.speed_pct, absf(d.length() / 1.8 / (top * mag) - 1) * 100)
					else: slow[mag] = minf(slow.get(mag, 1.0), g.vel.length() / (top * mag))
					run(g, 2.2, func(_t: float) -> Array: return [Vector2.ZERO, 0.0])
					if g.is_walking(): fail("still stepping after the stick was released")
					n += 1
		print("  servo peak, steady stick: %.0f deg/s" % worst.servo_deg_s); worst.servo_deg_s = 0.0
		var g2 := _make(feel)
		for t: float in [-1.0, 0.5, 1.0]: run(g2, 4.0, func(_t: float) -> Array: return [Vector2.ZERO, t])
		var rng := RandomNumberGenerator.new(); rng.seed = 5; var st := {"s": Vector2.ZERO, "t": 0.0, "n": 0.0}
		if part < 0 or part == 3: run(g2, 240.0, func(t: float) -> Array:
			if t >= st.n:
				st.n = t + rng.randf_range(0.15, 1.6)
				st.s = -st.s if rng.randf() < 0.35 else Vector2.from_angle(rng.randf() * TAU) * [0.0, 0.3, 1.0, 1.0][rng.randi() % 4]
				st.t = [0.0, 0.0, 1.0, -1.0, 0.4][rng.randi() % 5]
			return [st.s, st.t])
		print("%d stick settings%s" % [n, " + 4 minutes of random stick with reversals" if part < 0 or part == 3 else ""])
		top = _make(feel).top_speed()
		print("top speed %.1f cm/s, full stride %.1f cm" % [top * 10, _make(feel).reach * 20])
		print("slowest share of commanded speed while also turning flat out: ", slow)
		for k: String in worst: print("  %-16s %.3f" % [k, worst[k]])
		peak.sort()
		if peak: print("foot clearance: typical %.1f cm, %d of %d steps under 0.5 cm" % [peak[peak.size() / 2], peak.filter(func(v: float) -> bool: return v < 0.5).size(), peak.size()])
		print("body waited for a leg: %.2f%% of ticks" % (100.0 * held / ticks))
		print("FAILURES: ", bad if bad else "none")
	quit(1 if bad else 0)
