class_name Holder
extends RefCounted
## Carries one loose object at a fixed place on something that moves: the claw, or the crane's magnet.
## It steers the object there instead of gluing it, so it still bumps into things, and it slips when it gets stuck.

var body: RigidBody3D
var offset: Transform3D
var slip := 0.45

func _init(b: RigidBody3D, at: Transform3D, far := 0.45) -> void:
	body = b; offset = at; slip = far; b.gravity_scale = 0.0; b.sleeping = false

## False when the object got away.
func tick(hand: Transform3D) -> bool:
	if not is_instance_valid(body) or (body is PropBody and body.broken): return false
	var goal := hand * offset; var d := goal.origin - body.global_position
	if d.length() > slip: return false
	body.sleeping = false
	body.linear_velocity = (d * 40.0).limit_length(14.0)
	var q := (goal.basis.orthonormalized() * body.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	if q.w < 0.0: q = -q
	var angle := q.get_angle()
	body.angular_velocity = q.get_axis() * minf(angle * 30.0, 12.0) if angle > 0.001 else Vector3.ZERO
	return true

func let_go() -> void:
	if not is_instance_valid(body): return
	body.gravity_scale = 1.0; body.linear_velocity = body.linear_velocity.limit_length(3.0); body.angular_velocity = Vector3.ZERO
