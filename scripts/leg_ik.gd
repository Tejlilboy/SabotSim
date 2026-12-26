class_name LegIK
extends RefCounted
## Leg math only: no scene code, so it can be ported to C++ for the real Sabot.
## Everything is in the BODY frame. 1 unit = 10 cm, -Z is forward, +Y is up.
## Angles are degrees away from the CAD pose:
##   yaw   + turns the leg counter-clockwise seen from above
##   raise + lifts the knee
##   knee  + swings the foot outward

static func solve(leg: Dictionary, foot: Vector3, limits: Dictionary) -> Dictionary:
	var hip := Vector3(leg.hip[0], 0.0, leg.hip[2])
	var dir := Vector3(leg.dir[0], 0.0, leg.dir[2])
	var flat := Vector3(foot.x - hip.x, 0.0, foot.z - hip.z)
	var yaw := dir.signed_angle_to(flat, Vector3.UP)
	var f := Vector2(leg.femur_r, leg.femur_y)
	var k := Vector2(leg.knee_r, leg.knee_y)
	var t := Vector2(leg.foot_r, leg.foot_y)
	var a := f.distance_to(k)
	var b := k.distance_to(t)
	var w := Vector2(flat.length(), foot.y) - f
	var d := clampf(w.length(), absf(a - b) + 0.005, a + b - 0.005)
	var reached := is_equal_approx(d, w.length())
	var th := w.angle() + acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var knee_pos := f + Vector2(cos(th), sin(th)) * a
	var tip := f + w.normalized() * d
	var up := wrapf(th - (k - f).angle(), -PI, PI)
	var shin := wrapf((tip - knee_pos).angle() - (t - k).angle(), -PI, PI)
	var out := {"yaw": rad_to_deg(yaw), "raise": rad_to_deg(up), "knee": rad_to_deg(wrapf(shin - up, -PI, PI))}
	var inside: bool = _in(out.yaw, limits.yaw) and _in(out.raise, limits.femur_raise) and _in(out.knee, limits.knee_out)
	out["ok"] = reached and inside
	return out

static func _in(v: float, lim: Array) -> bool:
	return v >= lim[0] - 0.01 and v <= lim[1] + 0.01
