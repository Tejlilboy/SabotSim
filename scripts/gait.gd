class_name SabotGait
extends RefCounted
## Live walking for any left-stick direction. No scene code, so it can be ported to the real Sabot.
## World frame: 1 unit = 10 cm, +Y up. Body frame: -Z forward, +X right.
##
## Every foot that is in the air aims for where its home spot will be HALF A STANCE after it lands,
## based on where the stick is sending the body right now. That one rule covers forward, crab,
## every diagonal, turning, and all of them together.

const LEGS := ["FL", "FR", "RL", "RR"]
const START := {"RL": 0.0, "FR": 0.12, "RR": 0.5, "FL": 0.62}   # rear corner first, then the opposite front corner
const DUTY := 0.72            # part of the cycle a foot spends on the ground

var cycle := 0.9              ## seconds for all four legs to step once
var reach := 0.46             ## furthest a foot travels either side of home, at full stick
var max_turn := 0.70          ## rad/s at full right stick
var ramp := 0.55              ## seconds from standing to full speed
var lift := 0.27              ## foot height at full stride
var sway := 0.06              ## body leans away from the lifting foot
var height := 0.017           ## body height above the feet (CAD pose)
var ground := func(_x: float, _z: float) -> float: return 0.0

var pos := Vector3.ZERO       ## body position on the ground plane
var yaw := 0.0
var vel := Vector2.ZERO       ## body frame: x right, y forward
var spin := 0.0               ## rad/s, + is left
var phase := 0.0
var feet := {}                ## world positions
var air := {}                 ## leg -> true while lifted
var held := 0                 ## ticks where the body waited for a leg to catch up
var _from := {}
var _u := {}
var _plan := Vector2.ZERO    # command eased over a fraction of a second, so landing spots glide instead of jumping
var _plan_spin := 0.0
var _rig: Dictionary
var _lean := Vector3.ZERO
var _y := 0.0
var _idle := true

func _init(rig: Dictionary) -> void:
	_rig = rig
	set_feel("real")
	reset(Vector3.ZERO, 0.0)

func reset(p: Vector3, y: float) -> void:
	pos = p; yaw = y; vel = Vector2.ZERO; spin = 0.0; phase = 0.0; _plan = Vector2.ZERO; _plan_spin = 0.0; _idle = true; _lean = Vector3.ZERO
	for l: String in LEGS:
		feet[l] = _home(l, pos, yaw); air[l] = false
	_y = _mean_ground()

## "real" peaks near 430 deg/s, the no-load rating of an MG996R at 6 V. "arcade" ignores that.
func set_feel(feel: String) -> void:
	var f: Array = {"real": [1.2, 0.46, 0.55, 0.65, 0.12], "arcade": [0.75, 0.46, 0.95, 0.5, 0.25]}[feel]
	cycle = f[0]; reach = f[1]; max_turn = f[2]; ramp = f[3]; lift = f[4]

func top_speed() -> float: return 2.0 * reach / (DUTY * cycle)

## Dead zone, rescaled so motion starts from zero, and clamped so diagonals are not faster.
static func shape(raw: Vector2, dead := 0.12) -> Vector2:
	var m := raw.length()
	if m <= dead: return Vector2.ZERO
	return raw / m * minf((m - dead) / (1.0 - dead), 1.0)

## stick: x right, y forward, length 0..1.  turn: -1..1, + is right.
func update(dt: float, stick: Vector2, turn: float) -> void:
	stick = stick.limit_length(1.0)
	var want := stick * top_speed()
	var want_spin := -clampf(turn, -1, 1) * max_turn
	var k := _fit(want, want_spin)
	want *= k; want_spin *= k
	var moving := want.length() > 0.001 or absf(want_spin) > 0.001
	_plan = _plan.move_toward(want, top_speed() / (ramp * 0.55) * dt)
	_plan_spin = move_toward(_plan_spin, want_spin, max_turn / (ramp * 0.55) * dt)
	vel = vel.move_toward(_plan, top_speed() / ramp * dt)
	spin = move_toward(spin, _plan_spin, max_turn / ramp * dt)
	var still := not moving and vel.length() < 0.001 and absf(spin) < 0.001

	if _idle and moving:
		_idle = false; phase = 0.0
	if not _idle:
		_step_body(dt)
		phase = fposmod(phase + dt / cycle, 1.0)
		_update_lean(dt)
		_y = lerpf(_y, _mean_ground(), 1.0 - exp(-dt * 10.0))
		_step_feet(still)
		if still and _settled(): _idle = true
	else:
		_update_lean(dt)
		_y = lerpf(_y, _mean_ground(), 1.0 - exp(-dt * 10.0))

func body_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(pos.x, _y + height, pos.z) + _lean)

func is_walking() -> bool: return not _idle

# ---------------------------------------------------------------- internals
func _home(l: String, p: Vector3, y: float) -> Vector3:
	var f: Array = _rig.legs[l].foot_rest
	var w := p + Basis(Vector3.UP, y) * Vector3(f[0], 0, f[2])
	w.y = ground.call(w.x, w.z) + float(f[1])
	return w

func _mean_ground() -> float:
	var s := 0.0
	for l: String in LEGS: s += ground.call(feet[l].x, feet[l].z)
	return s / 4.0

## Shrinks the command until every leg can cover its whole stride inside the servo limits.
func _fit(v: Vector2, w: float) -> float:
	if v == Vector2.ZERO and w == 0.0: return 1.0
	var t := DUTY * cycle * 0.5
	for i in 30:
		var k := 1.0 - i * 0.03
		var good := true
		for l: String in LEGS:
			var f: Array = _rig.legs[l].foot_rest
			var h := Vector3(f[0], f[1], f[2])
			for s: float in [-1.0, 1.0]:
				# where the foot sits in the body frame at the two ends of its stance
				var b := Basis(Vector3.UP, w * k * t * s)
				var p: Vector3 = b * h + Vector3(v.x, 0, -v.y) * k * t * s
				p += p.direction_to(Vector3(0, p.y, 0)) * -sway * 0.5
				if p.distance_to(h) > reach * 1.12 + sway * 0.5: good = false   # walking and turning share one step budget
				if not LegIK.solve(_rig.legs[l], p, _rig.leg_limits_deg).ok: good = false
		if good: return k
	return 0.1

func _step_body(dt: float) -> void:
	var y2 := yaw + spin * dt
	var p2 := pos + Basis(Vector3.UP, yaw + spin * dt * 0.5) * Vector3(vel.x, 0, -vel.y) * dt
	# never drag a planted foot: wait if a leg on the ground would run out of reach
	var inv := Transform3D(Basis(Vector3.UP, y2), Vector3(p2.x, _y + height, p2.z) + _lean).affine_inverse()
	for l: String in LEGS:
		if air[l]: continue
		if not LegIK.solve(_rig.legs[l], inv * (feet[l] as Vector3), _rig.leg_limits_deg).ok:
			held += 1
			return
	pos = p2; yaw = y2

## Body pose some time ahead, following the same speed ramp the body will follow.
func _predict(ahead: float, want: Vector2, want_spin: float) -> Array:
	var p := pos; var y := yaw; var v := vel; var s := spin; var n := 8; var h := ahead / n
	for i in n:
		v = v.move_toward(want, top_speed() / ramp * h); s = move_toward(s, want_spin, max_turn / ramp * h)
		p += Basis(Vector3.UP, y + s * h * 0.5) * Vector3(v.x, 0, -v.y) * h
		y += s * h
	return [p, y]

func _step_feet(still: bool) -> void:
	var w := 1.0 - DUTY
	var inv := body_transform().affine_inverse()
	for l: String in LEGS:
		var f := fposmod(phase - float(START[l]), 1.0)
		if f < w:
			if not air[l]:
				# lift only at the start of the slot, and only when there is somewhere to go
				if f > 0.05: continue
				if still and _flat(feet[l], _home(l, pos, yaw)) < 0.05: continue
				air[l] = true; _from[l] = feet[l]; _u[l] = f
			var k := clampf((f - float(_u[l])) / (w - float(_u[l])), 0.0, 1.0)
			var pr := _predict((1.0 - k) * w * cycle + DUTY * cycle * 0.5, _plan, _plan_spin)
			var target := _home(l, pr[0], pr[1])
			var e := k * k * k * (k * (6.0 * k - 15.0) + 10.0)
			var a: Vector3 = _from[l]
			var p := a.lerp(target, e)
			var hop := lift * clampf(0.75 + 0.25 * _flat(a, target) / (2.0 * reach), 0.75, 1.0)
			var base := lerpf(a.y, target.y, e)
			p.y = base + hop * pow(sin(PI * k), 2)
			feet[l] = _within_reach(l, p, inv)
		elif air[l]:
			air[l] = false
			var q: Vector3 = feet[l]
			q.y = ground.call(q.x, q.z) + float(_rig.legs[l].foot_rest[1])
			feet[l] = q

## A lifted foot goes as high and as far as the joints allow, never past them.
func _within_reach(l: String, p: Vector3, inv: Transform3D) -> Vector3:
	if _ok(l, inv * p): return p
	var from := _home(l, pos, yaw)
	var lo := 0.0; var hi := 1.0
	for i in 10:
		var m := (lo + hi) * 0.5
		if _ok(l, inv * from.lerp(p, m)): lo = m
		else: hi = m
	return from.lerp(p, lo)

func _ok(l: String, p: Vector3) -> bool: return LegIK.solve(_rig.legs[l], p, _rig.leg_limits_deg).ok

func _settled() -> bool:
	for l: String in LEGS:
		if air[l] or _flat(feet[l], _home(l, pos, yaw)) >= 0.05: return false
	return true

func _update_lean(dt: float) -> void:
	var o := Vector3.ZERO
	if not _idle:
		var w := 1.0 - DUTY
		for l: String in LEGS:
			if not air[l]: continue
			var f := fposmod(phase - float(START[l]), 1.0)
			var h: Array = _rig.legs[l].foot_rest
			o -= Vector3(h[0], 0, h[2]).normalized() * pow(sin(PI * clampf(f / w, 0, 1)), 2)
	_lean = _lean.lerp(Basis(Vector3.UP, yaw) * o * sway, 1.0 - exp(-dt * 14.0))

static func _flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
