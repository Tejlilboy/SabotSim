class_name Fan
extends Node3D
## Blows loose objects along its own -Z. The push follows the same air drag as everything else, so cups fly and steel stays.

var wind := 55.0          ## speed at the fan, units per second at true gravity
var reach := 11.0
var wide := 1.6
var on := false
var power := 0.0          ## 0..1, spins up and down
var _blades := Node3D.new()

func _init() -> void:
	var rim := MeshInstance3D.new(); var t := TorusMesh.new(); t.inner_radius = 1.5; t.outer_radius = 1.72; t.rings = 32; t.ring_segments = 10; rim.mesh = t; rim.rotation.x = PI / 2; rim.material_override = Machines._look(Color(0.30, 0.31, 0.33)); add_child(rim)
	add_child(_blades)
	for i in 4:
		var b := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = Vector3(0.42, 1.4, 0.05); b.mesh = m; b.material_override = Machines._look(Color(0.72, 0.22, 0.20))
		b.transform = Transform3D(Basis(Vector3.BACK, i * PI / 2)) * Transform3D(Basis(Vector3.UP, 0.5), Vector3(0, 0.76, 0)); _blades.add_child(b)
	var f := Machines.frame(); add_child(f); Machines.rod(f, 0.24, 0.4, Vector3(0, 0, 0.1), Color(0.35, 0.36, 0.38), Vector3(PI / 2, 0, 0))
	for x: float in [-1.0, 1.0]: Machines.box(f, Vector3(1.3, 0.08, 0.08), Vector3(x * 0.85, 0, 0.18), Color(0.35, 0.36, 0.38))

func toggle() -> void: on = not on

func _physics_process(dt: float) -> void:
	power = move_toward(power, 1.0 if on else 0.0, dt / 1.2)
	if power <= 0.0: return
	_blades.rotate_z(power * 16.0 * dt)
	var world := get_world_3d(); var pull: float = PhysicsServer3D.area_get_param(world.space, PhysicsServer3D.AREA_PARAM_GRAVITY)
	var q := PhysicsShapeQueryParameters3D.new(); var s := CylinderShape3D.new(); s.radius = wide; s.height = reach; q.shape = s; q.collision_mask = Props.LOOSE
	q.transform = global_transform * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, -reach / 2))
	for o: Object in Props.found(world, q, 200):
		var b := o as PropBody
		if not b or b.freeze: continue
		var at := to_local(b.global_position); var v := wind * power * WorldRules.pace(pull) * (1.0 - 0.6 * clampf(-at.z / reach, 0.0, 1.0))
		var side := global_basis * Vector3(at.x, at.y, 0)      # a stream of air holds a ball in its middle
		var rel := -global_basis.z.normalized() * v - b.linear_velocity
		b.sleeping = false; b.apply_central_force((rel * rel.length() * Props.air(b.data) - side * pull * 0.35 - b.linear_velocity.slide(global_basis.z.normalized()) * 1.5 * power) * b.mass)
