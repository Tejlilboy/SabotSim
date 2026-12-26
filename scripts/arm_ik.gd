class_name ArmIK
extends RefCounted
## Joint angles for a claw position. Scene-free, like the leg IK, so it can move to the real robot.
## Everything happens in one upright plane through the swivel: fwd = away from the swivel axis, up = height above Sabot's origin.
## tilt = degrees the hand points below level. Angles are the ones Fusion shows. Lengths from the CAD, 1 unit = 10 cm.

const UPPER := 1.0003      # shoulder to elbow
const FORE := 0.70         # elbow to wrist
const HAND := 1.0172       # wrist to grip point
const AXIS_Z := -0.175     # the swivel axis, in front of Sabot's origin
const SHOULDER := Vector2(0.068, 1.879)     # fwd, up
const REST := {"shoulder": -50.0, "elbow": 50.0, "wrist": 0.0}

static func solve(fwd: float, up: float, tilt: float, limits: Dictionary) -> Dictionary:
	var t := deg_to_rad(tilt)
	var f := fwd - SHOULDER.x - HAND * cos(t); var u := up - SHOULDER.y + HAND * sin(t)
	var c := (f * f + u * u - UPPER * UPPER - FORE * FORE) / (2.0 * UPPER * FORE)
	var ok := absf(c) <= 1.0
	var bend := acos(clampf(c, -1.0, 1.0))
	# directions are measured from straight back, over the top, to straight ahead
	var upper := rad_to_deg(atan2(u, -f) - atan2(FORE * sin(bend), UPPER + FORE * cos(bend)))
	upper = wrapf(upper, -90.0, 270.0)
	var a := {"shoulder": upper - 70.0, "elbow": rad_to_deg(bend) - 110.0}
	a.wrist = tilt - a.shoulder - a.elbow
	for j: String in ["shoulder", "elbow", "wrist"]: ok = ok and a[j] >= limits[j][0] - 0.001 and a[j] <= limits[j][1] + 0.001
	a.ok = ok; return a

## The other way round: elbow, wrist and grip point as (fwd, up), and the hand's tilt.
static func forward(a: Dictionary) -> Dictionary:
	var p := deg_to_rad(a.shoulder + 70.0); var q := deg_to_rad(180.0 + a.shoulder + a.elbow); var h := q + deg_to_rad(a.wrist)
	var e := SHOULDER + Vector2(-cos(p), sin(p)) * UPPER; var w := e + Vector2(-cos(q), sin(q)) * FORE
	return {"elbow": e, "wrist": w, "grip": w + Vector2(-cos(h), sin(h)) * HAND, "tilt": a.shoulder + a.elbow + a.wrist}

## Free space between the jaw tips for a claw angle, and the angle for a wanted space. Measured on the CAD jaws: about 2.8 cm at most.
static func gap(claw: float) -> float: var c := deg_to_rad(claw); return maxf(2.0 * (0.057 * cos(c) + 0.192 * sin(c) - 0.054), 0.0)
static func claw_for(space: float) -> float:
	var lo := 0.0; var hi := 68.0
	for i in 20:
		var m := (lo + hi) / 2
		if gap(m) < space: lo = m
		else: hi = m
	return hi
