class_name SabotArm
extends Node3D
## The gripper arm: moves by claw position, stops at its joint limits and at solid things, and carries what fits between the jaws.

const REACH_SPEED := 1.7       # units per second at full stick
const TURN_SPEED := 75.0       # degrees per second
const JOINT_SPEED := 170.0
const CLAW_SPEED := 95.0
const CLAW_OPEN := 68.0
const MOST_KG := 0.15          # a guess, until he measures the real grip
const WIDEST := 0.285          # units: what the CAD jaws can take
const READY := [1.95, 1.05, 30.0]      # fwd, up, tilt after unfolding
var rig: SabotRig
var hull: PhysicsBody3D
var angles := {"swivel": 0.0, "shoulder": -50.0, "elbow": 50.0, "wrist": 0.0}
var claw := 0.0
var spot := Vector3(READY[0], READY[1], READY[2])      ## wanted fwd, up, tilt
var home := true          ## tucked away
var ready_to_work := false
var blocked := false      ## something solid is in the way
var held: Holder
var handle: Lever
var speed := 0.0          ## degrees per second over all joints, for the sound
signal said(text: String)
signal grabbed
var _limits := {}
var _palm := _solid(); var _fore := _solid(); var _jaws := [_solid(), _solid()]
var _loose: RigidBody3D    # may pass the jaws, because it is about to be gripped
var _parting := []         # [body, seconds] just released, still between the jaws
var _told := 0.0
var _probe := CapsuleShape3D.new()

func setup(r: SabotRig, h: PhysicsBody3D) -> void:
	rig = r; hull = h; _limits = r.rig.arm.limits_deg
	_shape(_palm, Vector3(0.48, 0.40, 0.5), Vector3(0, 0.08, -0.22)); _shape(_fore, Vector3(0.36, 0.24, 0.8), Vector3(-0.05, 0, -0.35))
	for i in 2: _shape(_jaws[i], Vector3(0.06, 0.07, 0.5), Vector3(0, 0, -0.16))
	fit(false)

func _solid() -> AnimatableBody3D:
	var b := AnimatableBody3D.new(); b.sync_to_physics = false; b.top_level = true; b.collision_mask = 0; add_child(b); return b
func _shape(b: Node3D, size: Vector3, at: Vector3) -> void:
	var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = size; c.shape = s; c.position = at; b.add_child(c)
func _parts() -> Array: return [_palm, _fore] + _jaws

func fit(on: bool) -> void:
	drop(); stow()
	for b: PhysicsBody3D in _parts(): b.collision_layer = Props.SABOT if on else 0

func stow() -> void:
	angles = {"swivel": 0.0, "shoulder": -50.0, "elbow": 50.0, "wrist": 0.0}; claw = 0.0; home = true; ready_to_work = false; blocked = false; speed = 0.0

func drop() -> void:
	if held: held.let_go(); _parting.append([held.body, 0.6]); held = null
	handle = null

## Joint by joint toward a pose. True once there.
func _go(to: Dictionary, dt: float) -> bool:
	var there := true; speed = 0.0
	for j: String in to:
		if j == "ok": continue
		var was: float = angles[j]; angles[j] = move_toward(was, to[j], JOINT_SPEED * (1.0 if ready_to_work else 0.6) * dt); speed += absf(angles[j] - was) / dt
		if absf(angles[j] - to[j]) > 0.01: there = false
	return there

func unfold(dt: float) -> void:
	home = false; claw = move_toward(claw, CLAW_OPEN * 0.9, CLAW_SPEED * dt) if not held else claw
	spot = Vector3(READY[0], READY[1], READY[2]); var a := ArmIK.solve(spot.x, spot.y, spot.z, _limits); a.swivel = 0.0
	if _go(a, dt): ready_to_work = true

func tuck(dt: float) -> void:
	ready_to_work = false; handle = null
	# up and to the middle first, so it folds over his back and not through his legs
	var up := ArmIK.solve(1.7, 2.3, 0.0, _limits); up.swivel = 0.0
	if angles.swivel != 0.0 or (angles.shoulder > up.shoulder + 1.0): _go(up, dt)
	elif _go({"swivel": 0.0, "shoulder": -50.0, "elbow": 50.0, "wrist": 0.0}, dt): home = true; speed = 0.0
	if not held: claw = move_toward(claw, 0.0, CLAW_SPEED * dt)

## move: x swivel (right is positive), y out and in, z up and down, w hand tilt (up is positive). All -1..1.
func drive(move: Vector4, dt: float) -> void:
	blocked = false
	var want := spot; var turn: float = clampf(angles.swivel - move.x * TURN_SPEED * dt, _limits.swivel[0], _limits.swivel[1])
	# judged by the wanted pose, which was free when it was accepted. If something moved into it since, only the way up is open
	var here := ArmIK.solve(spot.x, spot.y, spot.z, _limits); here.swivel = angles.swivel; var start_clear := _clear(here)
	for step: Vector3 in [Vector3(move.y * REACH_SPEED * dt, move.z * REACH_SPEED * dt, 0), Vector3(0, 0, -move.w * TURN_SPEED * dt)]:
		if step == Vector3.ZERO: continue
		# all at once, or else whichever part of the move is still possible: that makes it slide along limits and tables
		for part: Vector3 in [step, Vector3(step.x, 0, 0), Vector3(0, step.y, 0)]:
			if part == Vector3.ZERO: continue
			var a := _nearest(want + part, part.z == 0.0)
			if a.is_empty(): continue
			# close to its limits a small claw move needs a big joint move: then the claw goes slower, so the arm always follows exactly
			var most := _hurry(a) / (JOINT_SPEED * dt)
			if most > 1.0:
				part /= most * 1.3; a = _nearest(want + part, part.z == 0.0)
				if a.is_empty() or _hurry(a) > JOINT_SPEED * dt * 1.5: continue
			a.swivel = angles.swivel
			if not _clear(a) and (start_clear or part.y <= 0.0): blocked = true; continue
			want = Vector3(want.x + part.x, want.y + part.y, a.tilt); break
	spot = want
	var pose := ArmIK.solve(spot.x, spot.y, spot.z, _limits); pose.swivel = angles.swivel
	if turn != angles.swivel:
		pose.swivel = turn
		if start_clear and not _clear(pose): blocked = true; pose.swivel = angles.swivel
	_go(pose, dt)

## The furthest any joint has to turn from where it is now.
func _hurry(a: Dictionary) -> float: return maxf(absf(a.shoulder - angles.shoulder), maxf(absf(a.elbow - angles.elbow), absf(a.wrist - angles.wrist)))

## The joint angles for a spot. When the hand cannot keep its tilt there, it takes the nearest tilt that works.
func _nearest(at: Vector3, may_tilt: bool) -> Dictionary:
	for i in 4 if may_tilt else 1:      # a little per tick, so the hand never jumps
		for s: float in [1.0, -1.0] if i else [1.0]:
			var a := ArmIK.solve(at.x, at.y, at.z + i * 2.0 * s, _limits)
			if a.ok: a.tilt = at.z + i * 2.0 * s; return a
	return {}

## Would the arm be free of the ground, tables, his own hull and legs in this pose?
func _clear(a: Dictionary) -> bool:
	var f := ArmIK.forward(a); var to := rig.body.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(a.swivel)), Vector3(0, 0, ArmIK.AXIS_Z))
	var w := Vector3(0, f.wrist.y, -f.wrist.x); var g := Vector3(0, f.grip.y, -f.grip.x); var e := Vector3(0, f.elbow.y, -f.elbow.x)
	var tip := g + (g - w).normalized() * 0.08; var inside := rig.body.global_transform.affine_inverse() * to
	for i in 6:
		var p := inside * w.lerp(tip, i / 5.0)
		if absf(p.x) < 0.78 and p.y < 1.72 and p.y > 0.4 and p.z > -1.0 and p.z < 1.2: return false
	return _free(to * w, to * tip, 0.06) and _free(to * e, to * w, 0.12)

func _free(a: Vector3, b: Vector3, r: float) -> bool:
	_probe.radius = r; _probe.height = a.distance_to(b) + r * 2.0
	var y := (b - a).normalized(); var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _probe; q.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2); q.collision_mask = Props.WORLD | Props.SABOT
	var skip: Array[RID] = [hull.get_rid()]
	for p: PhysicsBody3D in _parts(): skip.append(p.get_rid())
	q.exclude = skip
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func grip() -> Transform3D: return rig.node("grip_point").global_transform

## squeeze: +1 closes, -1 opens. Call after the arm is posed.
func work_claw(squeeze: float, dt: float) -> void:
	_told = maxf(_told - dt, 0.0)
	var near := _candidate() if not held and not handle else {}
	var fits: bool = not near.is_empty() and near.width <= WIDEST and near.body.mass <= MOST_KG
	_let_pass(near.body if fits else null)
	if squeeze > 0.0 and not held and not handle:
		var lever := _lever_near()
		if near and not fits: _say("Too wide for the claw" if near.width > WIDEST else "Too heavy for the claw")
		if near and not fits and ArmIK.gap(claw) <= minf(near.width, 0.2): return
		var stop: float = near.width if fits else (Lever.THICK if lever else 0.0)
		claw = maxf(claw - squeeze * CLAW_SPEED * dt, 0.0)
		if ArmIK.gap(claw) <= stop + 0.004 and stop > 0.0:
			claw = ArmIK.claw_for(stop)
			if fits: _take(near)
			else: handle = lever
			grabbed.emit()
	elif squeeze < 0.0:
		claw = minf(claw - squeeze * CLAW_SPEED * dt, CLAW_OPEN)
		if held and ArmIK.gap(claw) > _held_width + 0.02: drop()
		if handle and ArmIK.gap(claw) > Lever.THICK + 0.02: handle = null
	if handle and not handle.pull(grip().origin): handle = null; _say("Lost the lever")
	for p: Array in _parting.duplicate():
		p[1] -= dt
		if p[1] <= 0.0:
			_parting.erase(p)
			if is_instance_valid(p[0]) and not (held and held.body == p[0]): _pass(p[0], false)

var _held_width := 0.0
func _take(near: Dictionary) -> void:
	var b: RigidBody3D = near.body; var hand := grip(); var at := hand.affine_inverse() * b.global_transform
	# closing jaws turn it flat against them and slide it to the middle
	var axis: Vector3 = at.basis.orthonormalized() * near.axis; if axis.x < 0.0: axis = -axis
	if near.flat: at.basis = Basis(Quaternion(axis.normalized(), Vector3.RIGHT)) * at.basis.orthonormalized()
	at.origin.x = 0.0; at.origin.z = maxf(at.origin.z, -0.12); at.origin.z = minf(at.origin.z, 0.16)
	held = Holder.new(b, at); _held_width = near.width; _pass(b, true)

## Before stepping physics: moves what he holds along. Call every tick.
func carry() -> void:
	if held and not held.tick(grip()): held.let_go(); _parting.append([held.body, 0.3]); held = null; _say("It slipped")

## The loose object between the jaws: {"body", "width", "axis" across the jaws in its own space, "flat"}.
func _candidate() -> Dictionary:
	var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = 0.17; q.shape = s; q.collision_mask = Props.LOOSE
	var hand := grip(); q.transform = Transform3D(Basis.IDENTITY, hand * Vector3(0, 0, 0.03))
	var best := {}; var close := INF
	for h: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 8):
		if not h.collider is PropBody: continue
		var b: PropBody = h.collider; var d := b.global_position.distance_to(hand.origin)
		if d >= close: continue
		close = d; best = _across(b, hand)
	return best

static func _across(b: PropBody, hand: Transform3D) -> Dictionary:
	var x := (b.global_basis.orthonormalized().inverse() * hand.basis.x).normalized(); var s: Array = b.data.size
	if b.data.shape == "box":
		var i := x.abs().max_axis_index(); var a := Vector3.ZERO; a[i] = 1.0
		return {"body": b, "width": s[i], "axis": a, "flat": true}
	var wide: float = 2.0 * (maxf(s[0], s[1]) if b.data.shape == "cup" else s[0])
	if b.data.shape != "ball" and absf(x.y) > 0.6: return {"body": b, "width": s[-1], "axis": Vector3.UP, "flat": true}
	return {"body": b, "width": wide, "axis": Vector3.RIGHT, "flat": false}

func _lever_near() -> Lever:
	for l: Lever in get_tree().get_nodes_in_group("levers"):
		if l.knob().distance_to(grip().origin) < 0.24: return l
	return null

func _let_pass(b: RigidBody3D) -> void:
	if b == _loose: return
	if is_instance_valid(_loose) and not (held and held.body == _loose) and not _parting.any(func(p: Array) -> bool: return p[0] == _loose): _pass(_loose, false)
	_loose = b
	if b: _pass(b, true)

func _pass(b: RigidBody3D, on: bool) -> void:
	for p: PhysicsBody3D in _jaws + ([_palm, _fore, hull] if held or not on else []):
		if on: p.add_collision_exception_with(b); b.add_collision_exception_with(p)
		else: p.remove_collision_exception_with(b); b.remove_collision_exception_with(p)

func _say(t: String) -> void:
	if _told <= 0.0: said.emit(t); _told = 1.6

## Puts the joints on the model and the solid parts in the same place.
func pose() -> void:
	rig.set_arm(angles.swivel, angles.shoulder, angles.elbow, angles.wrist, claw)
	_palm.global_transform = rig.node("arm_wrist").global_transform; _fore.global_transform = rig.node("arm_elbow").global_transform
	for i in 2: _jaws[i].global_transform = rig.node(["jaw_R", "jaw_L"][i]).global_transform

## The pretend camera on the hand. The real robot has none there.
func camera_view() -> Transform3D:
	var w := rig.node("arm_wrist").get_global_transform_interpolated().orthonormalized()
	var from := w * Vector3(0, 0.66, -0.52); return Transform3D(Basis.looking_at(w * Vector3(0, 0.0, -1.04) - from, w.basis.y), from)
