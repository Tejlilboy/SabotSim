class_name SabotBody
extends Node3D
## Sabot's solid presence: his hull and legs push loose objects, and nothing loose can push him.
## Also gives the gait its ground heights and wall distances.

var rig: SabotRig
var gait: SabotGait
var _parts := []          # [body, node from, node to]
var _hull: AnimatableBody3D
var _shapes := []         # [shape, offset] for the wall check

func setup(r: SabotRig, g: SabotGait) -> void:
	rig = r; gait = g
	_hull = _body()
	for b: Array in [[Vector3(1.4, 1.2, 2.1), Vector3(0, 1.2, 0.1)], [Vector3(0.6, 0.8, 3.4), Vector3(0, 1.9, -0.25)]]:
		var s := BoxShape3D.new(); s.size = b[0]
		_add(_hull, s, b[1]); _shapes.append([s, b[1]])
	for l: String in SabotGait.LEGS:
		for p: Array in [["_femur", "_tibia", 0.16], ["_tibia", "_foot", 0.10]]:
			var s := CapsuleShape3D.new(); s.radius = p[2]
			s.height = rig.node(l + p[0]).global_position.distance_to(rig.node(l + p[1]).global_position) + (0.0 if p[1] == "_foot" else p[2])
			var b := _body(); _add(b, s, Vector3.ZERO)
			_parts.append([b, l + p[0], l + p[1]])
	gait.ground = ground
	gait.hull = wall
	gait.ceiling = overhead
	follow()

## The long cannon box goes away with the cannon.
func fit(with_arm: bool) -> void:
	(_hull.get_child(1) as CollisionShape3D).set_deferred("disabled", with_arm)
	if with_arm and _shapes.size() == 2: _cannon = _shapes.pop_back()
	elif not with_arm and _shapes.size() == 1: _shapes.append(_cannon)
var _cannon := []

func _body() -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false; b.top_level = true
	b.collision_layer = Props.SABOT; b.collision_mask = 0
	add_child(b); return b

func _add(b: Node3D, s: Shape3D, at: Vector3) -> void:
	var c := CollisionShape3D.new(); c.shape = s; c.position = at; b.add_child(c)

## Call after the legs are posed, once per physics tick.
func follow() -> void:
	_hull.global_transform = rig.body.global_transform
	for p: Array in _parts:
		var a := rig.node(p[1]).global_position; var b := rig.node(p[2]).global_position
		var y := (a - b).normalized()
		var x := y.cross(Vector3.FORWARD).normalized()
		(p[0] as Node3D).global_transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)

## Height of the solid world at a point, seen from hull height so he can walk under things.
func ground(x: float, z: float) -> float:
	var top := gait._y + 1.3
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, top - 8.0, z), Props.WORLD)
	q.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else top - 8.0

## Lowest solid thing above a point, up to a little over his own height.
func overhead(x: float, z: float) -> float:
	var y := gait._y + 0.7
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y, z), Vector3(x, y + 2.6, z), Props.WORLD))
	return hit.position.y if hit else INF

## How far the hull can move before it meets something solid.
func wall(at: Transform3D, motion: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var best := {"d": motion.length() if motion != Vector3.ZERO else 1.0, "n": Vector3.ZERO}
	for s: Array in _shapes:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = s[0]; q.transform = at.translated_local(s[1]); q.collision_mask = Props.WORLD
		var now := space.get_rest_info(q)
		if now:   # already touching: only moving away is free
			if motion == Vector3.ZERO or motion.dot(now.normal) < 0.0: return {"d": 0.0, "n": now.normal}
			continue
		if motion == Vector3.ZERO: continue
		q.motion = motion
		var f := space.cast_motion(q)
		if f[1] >= 1.0: continue
		var d := f[0] * motion.length()
		if d < best.d:
			q.transform.origin += motion * f[1] + motion.normalized() * 0.02
			q.motion = Vector3.ZERO
			var r := space.get_rest_info(q)
			best = {"d": d, "n": r.normal if r else -motion.normalized()}
	return best
