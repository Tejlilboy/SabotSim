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
## Optional. (body pose, motion) -> {"d": free distance, "n": wall normal}. Zero motion only asks if the pose fits.
var hull := Callable()
## Optional. (x, z) -> height of the lowest thing overhead, INF when clear. He crouches to fit.
var ceiling := Callable()
var crouch := 0.0             ## how far the body is lowered right now

const MAX_GRADE := 0.55       # steepest body tilt, rise over run
const STEP_UP := 0.35         # a foothold further above or below the body's own plane is refused
const STEP_DOWN := 0.40
const BELLY := 0.30           # ground may rise this far above the feet before the body lifts to clear it
const RAISE := 0.28           # how far he stands up taller to get a foot onto a high edge
const TWIST := deg_to_rad(27.5)
const TALL := 2.42            # top of the magazine above the feet
const CROUCH := 0.36          # lowest he can go and still walk
const LOOK := [0.15, 0.3, 0.45, 0.6]

var pos := Vector3.ZERO       ## body position on the ground plane
var yaw := 0.0
var vel := Vector2.ZERO       ## body frame: x right, y forward
var spin := 0.0               ## rad/s, + is left
var phase := 0.0
var stance := 0.0            ## fire mode: heading the planted feet are set for
var pitch := 0.0             ## fire mode: body lean in radians, + is nose up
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
var _grade := Vector2.ZERO   # body tilt: rise per unit along world x and z
var _base := {}              # foot height without the hop, so the body follows the ground and not the step
var _tgt := {}               # where each lifted foot is going
var _lock := {}              # landing spot frozen near an edge
var _hop := {}
var _dir := Vector3.FORWARD  # last direction of travel, world
var _still_for := 0.0
var _probe_in := 0           # ticks until the next look ahead
var _probe_ask := Vector3.ZERO
var _free := 0.0             # clear distance ahead
var _side := 1.0             # which way he last glided along an edge
var _raise_for := 0.0        # seconds left standing taller
var _boost := 0.0
var _queue := []             # fire mode: legs still to re-step
var _queue_total := 0
var _step := 0.0             # progress of the leg now stepping
var _stance_from := 0.0
var _stance_to := 0.0
var _twist_cache := {}
static var _search := _ring()   # offsets tried around a bad landing spot: along, sideways
var _idle := true

func _init(rig: Dictionary) -> void:
	_rig = rig
	set_feel("real")
	reset(Vector3.ZERO, 0.0)

func reset(p: Vector3, y: float) -> void:
	pos = p; yaw = y; vel = Vector2.ZERO; spin = 0.0; phase = 0.0; _plan = Vector2.ZERO; _plan_spin = 0.0; _idle = true; _lean = Vector3.ZERO
	_grade = Vector2.ZERO; _y = ground.call(p.x, p.z); _boost = 0.0; _raise_for = 0.0; _probe_in = 0
	crouch = 0.0; stance = y; pitch = 0.0; _queue = []; _base = {}
	for i in 4:   # let the tilt and the footholds agree with each other
		for l: String in LEGS:
			feet[l] = _home(l, pos, yaw); air[l] = false; _base[l] = feet[l].y
		var g := _ground_plane()
		_grade = g[0]; _y = g[1]
	for l: String in LEGS:   # never start with a foot hanging over an edge
		var s := _spot(l, [pos, yaw], [pos, yaw])
		if s != Vector3.INF: feet[l] = s; _base[l] = s.y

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
	stance = yaw
	_ride()
	var want := stick * top_speed()
	var want_spin := -clampf(turn, -1, 1) * max_turn
	var lim := _terrain_limit(want, want_spin)
	want = lim[0]; want_spin = lim[1]
	var k := _fit(want, want_spin)
	want *= k; want_spin *= k
	var moving := want.length() > 0.001 or absf(want_spin) > 0.001
	_plan = _plan.move_toward(want, top_speed() / (ramp * 0.55) * dt)
	_plan_spin = move_toward(_plan_spin, want_spin, max_turn / (ramp * 0.55) * dt)
	vel = vel.move_toward(_plan, top_speed() / ramp * dt)
	spin = move_toward(spin, _plan_spin, max_turn / ramp * dt)
	var still := not moving and vel.length() < 0.001 and absf(spin) < 0.001

	_still_for = _still_for + dt if still else 0.0
	if _idle and moving:
		_idle = false; phase = 0.0
	if not _idle:
		_step_body(dt)
		phase = fposmod(phase + dt / cycle, 1.0)
		_update_lean(dt)
		_follow_ground(dt)
		_step_feet(still, dt)
		if still and _settled(): _idle = true
	else:
		_update_lean(dt)
		_follow_ground(dt)

func body_transform() -> Transform3D:
	return _pose(pos, yaw)

func is_walking() -> bool: return not _idle

# ---------------------------------------------------------------- fire mode
## Hull twists over planted feet. Near the limit the feet re-step underneath, one at a time, while it keeps turning slowly.
## turn: -1..1, + is right.  lean: wanted body lean in radians.  square: bring the feet back under the hull, before walking off.
func aim(dt: float, turn: float, lean: float, square := false) -> void:
	vel = Vector2.ZERO; _plan = Vector2.ZERO; _plan_spin = 0.0
	_ride()
	var room := minf(twist_room(pitch), twist_room(lean))
	var twist := wrapf(yaw - stance, -PI, PI)
	if _queue.is_empty() and (absf(twist) > room * 0.8 or (square and absf(twist) > 0.03)):
		_queue = ["RL", "FR", "RR", "FL"]; _queue_total = 4; _step = 0.0
		_stance_from = stance
		_stance_to = yaw + (0.0 if square else signf(twist) * room * 0.45)

	# how fast the barrel may turn, so it never runs into the limit
	var want := -clampf(turn, -1, 1) * max_turn
	var accel := max_turn * 4.0
	var way := signf(want)
	if want != 0.0:
		var cap := max_turn
		if _queue.is_empty():
			var ahead := room * 0.8 - (yaw - stance) * way
			cap = room * 0.2 / (4.0 * _step_time()) + sqrt(2.0 * accel * 0.7 * maxf(ahead, 0.0))
		else:
			var left := (_queue.size() - _step) * _step_time() + 0.05
			var a := _stance_from; var b := _stance_to   # stay in reach of the old footholds, and arrive with room left on the new ones
			var hi := minf(a + room, b + (room if b < a else room * 0.8)); var lo := maxf(a - room, b - (room if b > a else room * 0.8))
			if b > a: lo = b - room * 0.75
			else: hi = b + room * 0.75
			cap = maxf((hi - yaw) if way > 0 else (yaw - lo), 0.0) / left
		want = way * minf(absf(want), cap)
	spin = move_toward(spin, want, accel * dt)
	if spin != 0.0:
		if _planted_ok(_pose(pos, yaw + spin * dt)): yaw += spin * dt
		else: held += 1; spin = 0.0

	var was := pitch
	var fine := _planted_ok(_pose(pos, yaw))
	pitch = move_toward(pitch, lean, dt * 0.6)
	if pitch != was and fine and not _planted_ok(_pose(pos, yaw)): pitch = was

	_follow_ground(dt)
	if _queue.is_empty(): _sway_to(Vector3.ZERO, dt)
	_restep(dt)   # last, so the moving foot is placed for the final body pose

func twist_deg() -> float: return rad_to_deg(wrapf(yaw - stance, -PI, PI))
func is_square() -> bool: return _queue.is_empty() and pitch == 0.0 and spin == 0.0 and absf(wrapf(yaw - stance, -PI, PI)) <= 0.03

## Where the body goes while leaning, so the bent legs keep as much reach as they can. Found by trying every position.
static func _lean_shift(p: float) -> Vector3:
	var d := rad_to_deg(p)
	return Vector3(0, 0.12 * smoothstep(0.0, 14.0, absf(d)), -0.24 * smoothstep(13.0, 19.0, d))

func _step_time() -> float: return (1.0 - DUTY) * cycle

## How far the hull can twist at this lean before a leg runs out of reach. 27.5 degrees when level.
func twist_room(lean: float) -> float:
	var key := roundi(rad_to_deg(lean))
	if _twist_cache.has(key): return _twist_cache[key]
	var best := deg_to_rad(4.0)
	for i in range(4, 28):
		var good := true
		for s: float in [-1.0, 1.0]:
			var b := Basis(Vector3.UP, deg_to_rad(i + 0.5) * s)
			var at := Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(key)), Vector3(0, height, 0) + b * _lean_shift(deg_to_rad(key))).affine_inverse()
			for l: String in LEGS:
				var f: Array = _rig.legs[l].foot_rest
				if not _ok(l, at * Vector3(f[0], f[1], f[2])): good = false
		if not good: break
		best = minf(deg_to_rad(i + 0.5), TWIST)
	_twist_cache[key] = best
	return best

func _restep(dt: float) -> void:
	if _queue.is_empty(): return
	var l: String = _queue[0]
	if not air[l]:
		var t := _spot(l, [pos, _stance_to], [pos, yaw])
		if t == Vector3.INF: t = feet[l]
		air[l] = true; _from[l] = feet[l]; _tgt[l] = t
		_hop[l] = maxf(maxf(lift, 0.15), _clearance(feet[l], t))
	_step = minf(_step + dt / _step_time(), 1.0)
	var a: Vector3 = _from[l]; var b: Vector3 = _tgt[l]
	var p := a.lerp(b, _ease(_step))
	_base[l] = p.y
	p.y += float(_hop[l]) * pow(sin(PI * _step), 2)
	var h: Array = _rig.legs[l].foot_rest
	_sway_to(-Vector3(h[0], 0, h[2]).normalized() * pow(sin(PI * _step), 2), dt)
	feet[l] = _within_reach(l, p, body_transform().affine_inverse())
	var done := _queue_total - _queue.size()
	if _step >= 1.0:
		feet[l] = b; _base[l] = b.y; air[l] = false
		_queue.pop_front(); _step = 0.0; done += 1
	stance = lerpf(_stance_from, _stance_to, (done + _ease(_step)) / _queue_total)

# ---------------------------------------------------------------- internals
func _home(l: String, p: Vector3, y: float) -> Vector3:
	var f: Array = _rig.legs[l].foot_rest
	var w := p + _frame(y) * Vector3(f[0], 0, f[2])
	w.y = ground.call(w.x, w.z) + float(f[1])
	return w

## Heading plus the tilt of the ground under the feet.
func _frame(y: float) -> Basis:
	var b := Basis(Vector3.UP, y)
	if _grade == Vector2.ZERO: return b
	return Basis(Quaternion(Vector3.UP, Vector3(-_grade.x, 1.0, -_grade.y).normalized())) * b

## Body pose if it stood at p with heading y, on the plane it is following now.
func _pose(p: Vector3, y: float) -> Transform3D:
	if pitch == 0.0: return Transform3D(_frame(y), Vector3(p.x, _plane(p) + height, p.z) + _lean)
	var f := _frame(y)
	return Transform3D(f * Basis(Vector3.RIGHT, pitch), Vector3(p.x, _plane(p) + height, p.z) + _lean + f * _lean_shift(pitch))

func _plane(p: Vector3) -> float: return _y + _grade.x * (p.x - pos.x) + _grade.y * (p.z - pos.z)

## The plane through the four feet: [tilt, height under the body].
func _ground_plane() -> Array:
	var c := Vector3.ZERO; var q := {}
	for l: String in LEGS:
		q[l] = Vector3(feet[l].x, float(_base[l]) - float(_rig.legs[l].foot_rest[1]), feet[l].z)
		c += q[l] * 0.25
	var a: Vector3 = q.FL - q.RR; var b: Vector3 = q.FR - q.RL
	var det := a.x * b.z - a.z * b.x
	var g := Vector2.ZERO
	if absf(det) > 0.5: g = Vector2(a.y * b.z - a.z * b.y, a.x * b.y - a.y * b.x) / det
	g = g.limit_length(MAX_GRADE)
	return [g, c.y + g.x * (pos.x - c.x) + g.y * (pos.z - c.z)]

## A planted foot goes up and down with whatever it stands on, such as a seesaw.
func _ride() -> void:
	for l: String in LEGS:
		if air[l]: continue
		var y: float = ground.call(feet[l].x, feet[l].z) + float(_rig.legs[l].foot_rest[1])
		if absf(y - feet[l].y) < 0.15: feet[l].y = y; _base[l] = y

## Lowers the body when something low is above it or ahead of it.
func _duck(dt: float) -> void:
	if not ceiling.is_valid(): return
	var low := INF; var flat := _y + crouch
	var ahead := _dir if vel.length() > 0.02 or _plan.length() > 0.02 else Vector3.ZERO
	for z: float in [-2.0, -1.0, 0.0, 1.0]:
		var q := pos + _frame(yaw) * Vector3(0, 0, z)
		low = minf(low, ceiling.call(q.x, q.z) - flat)
		if ahead != Vector3.ZERO:
			for d: float in [0.6, 1.2]: low = minf(low, ceiling.call(q.x + ahead.x * d, q.z + ahead.z * d) - flat)
	var want := clampf(TALL + 0.06 - low, 0.0, CROUCH) if low < TALL + 0.06 else 0.0
	crouch = move_toward(crouch, want, dt * 0.45)

## Tilts and raises the body to match the ground, without pulling a planted foot out of reach.
func _follow_ground(dt: float) -> void:
	var g := _ground_plane()
	var y: float = g[1]
	var up := 0.0
	for z: float in [-0.9, -0.45, 0.0, 0.45, 0.9]:
		var q := pos + _frame(yaw) * Vector3(0, 0, z)
		up = maxf(up, ground.call(q.x, q.z) - (y + g[0].x * (q.x - pos.x) + g[0].y * (q.z - pos.z)) - BELLY)
	_raise_for = maxf(_raise_for - dt, 0.0)
	_boost = move_toward(_boost, RAISE if _raise_for > 0.0 else 0.0, dt * 0.6)
	_duck(dt)
	y += clampf(maxf(up, _boost), 0.0, 0.35) - crouch
	var was_grade := _grade; var was_y := _y
	var fine := _planted_ok(_pose(pos, yaw))
	_grade = _grade.lerp(g[0], 1.0 - exp(-dt * 6.0))
	if _grade.length() < 0.00001: _grade = Vector2.ZERO
	_y = lerpf(_y, y, 1.0 - exp(-dt * 10.0))
	if (was_grade != _grade or was_y != _y) and fine and not _planted_ok(_pose(pos, yaw)):
		_grade = was_grade; _y = was_y

func _planted_ok(at: Transform3D) -> bool:
	var inv := at.affine_inverse()
	for l: String in LEGS:
		if not air[l] and not _ok(l, inv * (feet[l] as Vector3)): return false
		if air[l] and not _queue.is_empty() and not _ok(l, inv * (_tgt[l] as Vector3)): return false   # nor the spot a re-stepping foot is heading for
	return true

## Slows the command for walls, ledges and steps too high to climb, and stops it when there is no way on.
func _terrain_limit(v: Vector2, w: float) -> Array:
	var turn := Basis(Vector3.UP, yaw)
	var go := turn * Vector3(v.x, 0, -v.y)
	if go.length() > 0.001 and hull.is_valid():
		for i in 2:   # twice, for corners
			if go.length() < 0.001: break
			var r: Dictionary = hull.call(body_transform(), go.normalized() * 0.6)
			if r.d >= 0.6: break
			var n := Vector3(r.n.x, 0, r.n.z).normalized()
			var into := -go.dot(n); var allow := maxf(r.d - 0.1, 0.0) * 2.5
			if n == Vector3.ZERO: go = go.limit_length(allow); break
			if into > allow: go += n * (into - allow)   # slides along the wall
	if go.length() > 0.001:
		_probe_in -= 1
		if _probe_in <= 0 or _probe_ask.angle_to(go) > 0.1: _probe(go)
		go = (_dir * go.length() * _dir.dot(go.normalized())).limit_length(_free * 2.5 if _free < LOOK[-1] else INF)
	else: _probe_in = 0
	if go.length() < 0.04 and v.length() >= 0.04: go = Vector3.ZERO
	if w != 0.0:
		var y := yaw + signf(w) * 0.12
		if not _footing(pos, y): w = 0.0
		elif hull.is_valid() and hull.call(_pose(pos, y), Vector3.ZERO).d <= 0.0 and hull.call(body_transform(), Vector3.ZERO).d > 0.0: w = 0.0
	var b := turn.inverse() * go
	return [Vector2(b.x, -b.z), w]

## Looks ahead for footholds. When the way is blocked he first stands taller, then glides along the edge.
func _probe(go: Vector3) -> void:
	_probe_in = 4; _probe_ask = go
	_dir = go.normalized()
	_free = _free_along(_dir)
	if _free >= 0.3: return
	var y := _y
	_y += RAISE - _boost
	var taller := _free_along(_dir)
	_y = y
	if taller > _free:
		_raise_for = 1.0
		return
	if _free > 0.0: return
	for deg: float in [25.0, 50.0]:
		for s: float in [_side, -_side]:
			var d := go.normalized().rotated(Vector3.UP, deg_to_rad(deg * s))
			var f := _free_along(d)
			if f >= 0.3:
				_dir = d; _free = f; _side = s
				return

func _free_along(d: Vector3) -> float:
	var free := 0.0
	for s: float in LOOK:
		if not _footing(pos + d * s, yaw): break
		free = s
	return free

## True when every leg either finds a foothold with the body there, or still reaches where it stands now.
func _footing(p: Vector3, y: float) -> bool:
	var inv := _pose(p, y).affine_inverse()
	for l: String in LEGS:
		if _spot(l, [p, y], [p, y]) == Vector3.INF and (air[l] or not _ok(l, inv * (feet[l] as Vector3))): return false
	return true

static func _ring() -> Array:
	var out := []
	for r: Array in [[0.1, 4], [0.2, 8], [0.35, 8], [0.55, 8]]:
		for i in r[1]: out.append(Vector2.from_angle(PI + TAU * i / r[1]) * r[0])
	return out

## The foothold nearest to the ideal one, searched in widening rings around it. INF when there is none.
## mid: body pose halfway through the stance. land: body pose at touchdown.
func _spot(l: String, mid: Array, land: Array) -> Vector3:
	var h := _home(l, mid[0], mid[1])
	if _can_stand(l, h, mid, land): return h
	var side := _dir.cross(Vector3.UP)
	for s: Vector2 in _search:
		var q := h + _dir * s.x + side * s.y
		q.y = ground.call(q.x, q.z) + float(_rig.legs[l].foot_rest[1])
		if _can_stand(l, q, mid, land): return q
	return Vector3.INF

func _can_stand(l: String, q: Vector3, mid: Array, land: Array) -> bool:
	var dy := q.y - float(_rig.legs[l].foot_rest[1]) - _plane(q) - crouch   # crouching does not make the ground a step
	if crouch == 0.0 and absf(dy) < 0.001 and _grade == Vector2.ZERO: return true   # flat floor: _fit() already checked the stride
	if dy > STEP_UP or dy < -STEP_DOWN: return false
	return _ok(l, _pose(mid[0], mid[1]).affine_inverse() * q) and _ok(l, _pose(land[0], land[1]).affine_inverse() * q)

## Shrinks the command until every leg can cover its whole stride inside the servo limits.
func _fit(v: Vector2, w: float) -> float:
	if v == Vector2.ZERO and w == 0.0: return 1.0
	var t := DUTY * cycle * 0.5
	var rise := {}   # uneven ground: a leg that is already bent or stretched gets a shorter stride
	for l: String in LEGS:
		var g := _home(l, pos, yaw)
		var dy := g.y - float(_rig.legs[l].foot_rest[1]) - _plane(g)
		rise[l] = 0.0 if absf(dy) < 0.02 else clampf(dy, -0.4, 0.25 + crouch)
	for i in 30:
		var k := 1.0 - i * 0.03
		var good := true
		for l: String in LEGS:
			var f: Array = _rig.legs[l].foot_rest
			var h := Vector3(f[0], f[1] + rise[l], f[2])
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
	if not _planted_ok(_pose(p2, y2)):
		held += 1
		return
	_y = _plane(p2)   # ride up or down the slope with the step
	pos = p2; yaw = y2

## Body pose some time ahead, following the same speed ramp the body will follow.
func _predict(ahead: float, want: Vector2, want_spin: float) -> Array:
	var p := pos; var y := yaw; var v := vel; var s := spin; var n := 8; var h := ahead / n
	for i in n:
		v = v.move_toward(want, top_speed() / ramp * h); s = move_toward(s, want_spin, max_turn / ramp * h)
		p += Basis(Vector3.UP, y + s * h * 0.5) * Vector3(v.x, 0, -v.y) * h
		y += s * h
	return [p, y]

func _step_feet(still: bool, dt: float) -> void:
	var w := 1.0 - DUTY
	var inv := body_transform().affine_inverse()
	for l: String in LEGS:
		var f := fposmod(phase - float(START[l]), 1.0)
		if f < w:
			if not air[l]:
				# lift only at the start of the slot, and only when there is somewhere to go
				if f > 0.05: continue
				if still and _at_rest(l): continue
				if _aim_spot(l, 0.0) == Vector3.INF: continue   # nowhere to go: keep standing on it
				air[l] = true; _from[l] = feet[l]; _u[l] = f
				_tgt[l] = Vector3.INF; _lock[l] = false; _hop[l] = 0.0
			var k := clampf((f - float(_u[l])) / (w - float(_u[l])), 0.0, 1.0)
			var a: Vector3 = _from[l]
			var target := _aim(l, k, a, dt)
			var e := _ease(k)
			var p := a.lerp(target, e)
			var hop := maxf(lift * clampf(0.75 + 0.25 * _flat(a, target) / (2.0 * reach), 0.75, 1.0), _clearance(a, target))
			_hop[l] = hop if k < 0.02 else move_toward(_hop[l], hop, dt * 3.0 / cycle)
			var base := lerpf(a.y, target.y, e)
			_base[l] = base
			p.y = maxf(base + float(_hop[l]) * pow(sin(PI * k), 2), ground.call(p.x, p.z) + float(_rig.legs[l].foot_rest[1]))
			feet[l] = _within_reach(l, p, inv)
		elif air[l]:
			air[l] = false
			var q: Vector3 = feet[l]
			q.y = ground.call(q.x, q.z) + float(_rig.legs[l].foot_rest[1])
			feet[l] = q; _base[l] = q.y

## Where a lifted foot is heading. Its height is eased, so a landing spot that slides over an edge does not jerk the leg.
func _aim(l: String, k: float, a: Vector3, dt: float) -> Vector3:
	var old: Vector3 = _tgt[l]
	if _lock[l]:
		old.y = move_toward(old.y, ground.call(old.x, old.z) + float(_rig.legs[l].foot_rest[1]), dt * 6.0 / cycle)
		_tgt[l] = old
		return old
	var w := 1.0 - DUTY
	var land := _predict((1.0 - k) * w * cycle, _plan, _plan_spin)
	var mid := _predict((1.0 - k) * w * cycle + DUTY * cycle * 0.5, _plan, _plan_spin)
	var t := _spot(l, mid, land)   # same rule as _aim_spot, with the poses kept for the checks below
	if t == Vector3.INF: t = a   # nowhere to go: put it back down
	if old != Vector3.INF:
		var kept := Vector3(old.x, ground.call(old.x, old.z) + float(_rig.legs[l].foot_rest[1]), old.z)
		var switched := _flat(t, old) > 0.06
		var edge := k > 0.6 and absf(t.y - kept.y) > 0.04
		if (switched or edge) and _can_stand(l, kept, mid, land):   # the old foothold still works: keep it
			t = kept; _lock[l] = edge
		elif switched:   # it does not: glide over to the new one before touchdown
			var m := Vector2(old.x, old.z).move_toward(Vector2(t.x, t.z), dt * (10.0 if k > 0.5 else 4.0) / cycle)
			t = Vector3(m.x, t.y, m.y)
		t.y = move_toward(old.y, t.y, dt * 4.0 / cycle)
	_tgt[l] = t
	return t

func _aim_spot(l: String, k: float) -> Vector3:
	var left := (1.0 - k) * (1.0 - DUTY) * cycle
	return _spot(l, _predict(left + DUTY * cycle * 0.5, _plan, _plan_spin), _predict(left, _plan, _plan_spin))

## Hop needed to swing over whatever lies between two footholds.
func _clearance(a: Vector3, b: Vector3) -> float:
	var need := 0.0
	for k: float in [0.2, 0.35, 0.5, 0.65, 0.8]:
		var q := a.lerp(b, _ease(k))
		var over: float = ground.call(q.x, q.z) - q.y
		if over > 0.02: need = maxf(need, (over + 0.05) / pow(sin(PI * k), 2))
	return minf(need, 0.6)

static func _ease(k: float) -> float: return k * k * k * (k * (6.0 * k - 15.0) + 10.0)

func _at_rest(l: String) -> bool:
	var h := _spot(l, [pos, yaw], [pos, yaw])
	return h == Vector3.INF or _flat(feet[l], h) < 0.05

## A lifted foot goes as high and as far as the joints allow, never past them.
func _within_reach(l: String, p: Vector3, inv: Transform3D) -> Vector3:
	if _ok(l, inv * p): return p
	var f: Array = _rig.legs[l].foot_rest
	var from := _pose(pos, yaw) * Vector3(f[0], f[1], f[2])
	var lo := 0.0; var hi := 1.0
	for i in 10:
		var m := (lo + hi) * 0.5
		if _ok(l, inv * from.lerp(p, m)): lo = m
		else: hi = m
	return from.lerp(p, lo)

func _ok(l: String, p: Vector3) -> bool: return LegIK.solve(_rig.legs[l], p, _rig.leg_limits_deg).ok

func _settled() -> bool:
	for l: String in LEGS:
		if air[l] or not (_at_rest(l) or _still_for > 2.5 * cycle): return false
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
	_sway_to(o, dt)

func _sway_to(o: Vector3, dt: float) -> void:
	var was := _lean
	var fine := _planted_ok(_pose(pos, yaw))
	_lean = _lean.lerp(Basis(Vector3.UP, yaw) * o * sway, 1.0 - exp(-dt * 14.0))
	if fine and not _planted_ok(_pose(pos, yaw)): _lean = was

static func _flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
