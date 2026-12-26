class_name Built
extends Zone
## One thing Tejwant placed: an object, a stack, a target, a ramp or a machine. It uses the same building blocks as the zones.

var id := ""
var number := 0
var links := []                 # numbers of the things this one sets off
var act := Callable()           ## what happens when something linked to it is hit
var back := Callable()          ## puts machinery back
var ghost := false
var single := false             ## one loose object, so it is where it rolled to
var box := AABB()               ## size, seen from its own origin
signal hit

func setup(what: String, at: Transform3D, as_ghost := false) -> void:
	id = what; ghost = as_ghost; transform = at

func build() -> void:
	Catalog.make(id, self)
	var first := true
	for m: Node in find_children("*", "MeshInstance3D", true, false):
		var a: AABB = global_transform.affine_inverse() * m.global_transform * m.get_aabb(); box = a if first else box.merge(a); first = false
	if ghost: process_mode = Node.PROCESS_MODE_DISABLED; physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

var _tinted: Material
func tint(m: Material) -> void:
	if m == _tinted: return
	_tinted = m
	for n: Node in find_children("*", "MeshInstance3D", true, false): n.material_overlay = m

func spot() -> Vector3: return _loose[0][0].global_position if single and not _loose[0][0].broken else global_position

func reset_zone() -> void:
	reset_objects()
	if back: back.call()

func turned(kind: String, at: Vector3, deg: float) -> void:
	var b := _drop(kind, at); b.rotation.y = deg_to_rad(deg); b.home = b.global_transform; _loose[-1][1] = b.transform

func struck() -> void: hit.emit()

## Things lying on or next to it notice that it moved.
func wake_near() -> void:
	var q := PhysicsShapeQueryParameters3D.new(); var s := BoxShape3D.new(); s.size = box.size + Vector3.ONE; q.shape = s; q.transform = global_transform * Transform3D(Basis.IDENTITY, box.get_center()); q.collision_mask = Props.LOOSE
	for o: Object in Props.found(get_world_3d(), q, 256): if o is RigidBody3D: o.sleeping = false; o.apply_central_impulse(Vector3.DOWN * o.mass * 0.05)
