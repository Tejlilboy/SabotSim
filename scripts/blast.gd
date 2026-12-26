class_name Blast
extends RefCounted
## A small explosion: pushes loose objects away, breaks fragile ones close by and sets off other barrels.

static func go(from: PropBody, at: Vector3, reach: float) -> void:
	var world := from.get_world_3d(); var pull: float = PhysicsServer3D.area_get_param(world.space, PhysicsServer3D.AREA_PARAM_GRAVITY)
	var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = reach; q.shape = s; q.transform.origin = at; q.collision_mask = Props.LOOSE
	for o: Object in Props.found(world, q, 256):
		var b := o as RigidBody3D
		if not b or b == from: continue
		var way := b.global_position - at; var near := clampf(1.0 - way.length() / reach, 0.0, 1.0)
		if b is PropBody and b.data.has("breaks") and near > 0.35:
			# a moment later, so a row of barrels goes off one after the other
			var life: int = b.lives
			from.get_tree().create_timer(0.12 + way.length() * 0.05, false).timeout.connect(func() -> void: if is_instance_valid(b) and b.lives == life: b.smash(at, way.normalized() * 0.3)); continue
		# slower in softer gravity, like every other knock, and heavy things move less
		var speed := 26.0 * near * WorldRules.pace(pull) * minf(1.0, sqrt(0.03 / b.mass))
		var dir := (way.normalized() + Vector3(0, 0.55, 0)).normalized(); speed = clampf(speed - b.linear_velocity.dot(dir), 0.0, speed)      # several barrels at once do not add up
		b.sleeping = false; b.apply_impulse(dir * speed * b.mass, Vector3(randf_range(-0.1, 0.1), -0.1, randf_range(-0.1, 0.1)))
	for t: Tank in from.get_tree().get_nodes_in_group("tanks"):
		var d := t.global_position.distance_to(at); if d < reach * 1.2 and t.can_process(): t.hurt(75.0 * (1.0 - d / (reach * 1.5)), at)
	if hurts: hurts.call(at, reach)
	flash(from, at, pull)

static var hurts := Callable()      ## (place, reach): set by a running battle, so barrels hurt Sabot too
static var _puffs := []      # [mesh, amount, seconds, speed, curve]: made once, so an explosion does not stall the game
static func flash(from: Node, at: Vector3, pull: float, size := 1.0) -> void:
	if _puffs.is_empty():
		for k: Array in [[Color(1.0, 0.72, 0.28), 16, 0.35, 0.16, 9.0], [Color(0.24, 0.24, 0.25), 14, 1.1, 0.30, 4.0]]:   # fire, then smoke
			var m := SphereMesh.new(); m.radius = k[3]; m.height = k[3] * 2; m.radial_segments = 10; m.rings = 5
			var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.albedo_color = k[0]; m.material = mat
			var c := Curve.new(); c.add_point(Vector2(0, 0.6)); c.add_point(Vector2(0.3, 1.0)); c.add_point(Vector2(1, 0)); _puffs.append([m, k[1], k[2], k[4], c])
	var n := Node3D.new(); from.get_tree().root.add_child(n); n.global_position = at; n.scale = Vector3.ONE * size
	for k: Array in _puffs:
		var p := CPUParticles3D.new(); p.one_shot = true; p.explosiveness = 0.95; p.amount = k[1]; p.lifetime = k[2]; p.spread = 180; p.initial_velocity_min = k[3] * 0.4; p.initial_velocity_max = k[3]; p.gravity = Vector3.UP * pull * 0.08; p.damping_min = 4.0; p.damping_max = 6.0
		p.local_coords = true; p.mesh = k[0]; p.scale_amount_curve = k[4]; n.add_child(p); p.emitting = true
	n.get_tree().create_timer(1.6, false).timeout.connect(n.queue_free)
