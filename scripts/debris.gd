class_name Debris
extends RigidBody3D
## Broken pieces. The oldest go first, and all of them shrink away after a while.

const MOST := 150
const LIFE := 14.0
static var all: Array = []
static var _made := {}      # size -> [shape, mesh], shared by all pieces of that size
var age := 0.0
var _mesh: MeshInstance3D

static func add(to: Node, size: Vector3, at: Transform3D, kg: float, kind: String, vel: Vector3) -> void:
	var b := Debris.new(); var p := Props.parts(kind)
	b.mass = maxf(kg, 0.001); b.collision_layer = Props.LOOSE; b.collision_mask = Props.WORLD | Props.LOOSE | Props.SABOT; b.physics_material_override = p.surface; b.continuous_cd = true
	if not _made.has(size): var bs := BoxShape3D.new(); bs.size = size; var bm := BoxMesh.new(); bm.size = size; _made[size] = [bs, bm]
	var c := CollisionShape3D.new(); c.shape = _made[size][0]; b.add_child(c)
	b._mesh = MeshInstance3D.new(); b._mesh.mesh = _made[size][1]; b._mesh.material_override = p.look; b.add_child(b._mesh)
	to.add_child(b); b.global_transform = at; b.reset_physics_interpolation(); b.linear_velocity = vel; b.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	all.append(b)
	while all.size() > MOST: (all.pop_front() as Node).queue_free()

## Sweeps the pieces away around some objects that are about to be put back.
static func clear_near(spots: Array, reach: float) -> void:
	for b: Node3D in all.duplicate():
		if spots.any(func(s: Vector3) -> bool: return s.distance_to(b.global_position) < reach): all.erase(b); b.queue_free()

static func clear() -> void:
	for b: Node in all: b.queue_free()
	all.clear()

func _exit_tree() -> void: all.erase(self)

func _process(dt: float) -> void:
	age += dt
	if age > LIFE: _mesh.scale = Vector3.ONE * maxf(1.0 - (age - LIFE), 0.01)
	if age > LIFE + 1.0: queue_free()
