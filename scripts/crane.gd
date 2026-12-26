class_name Crane
extends Node3D
## Gantry crane with a magnet. Two levers move it, a button switches the magnet.

const WIDE := 3.4
const LOW := 0.55
const HIGH := 3.3
var side: Lever        ## trolley left and right
var lift: Lever        ## hook up and down (left is up)
var on := false
var held: Holder
var _x := 0.0
var _y := HIGH
var _trolley := Node3D.new()
var _hook := AnimatableBody3D.new()
var _rope := MeshInstance3D.new()
var _light: MeshInstance3D

func _init() -> void:
	var f := Machines.frame(); add_child(f); var grey := Color(0.35, 0.36, 0.38)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]: Machines.box(f, Vector3(0.22, 5.0, 0.22), Vector3(x * (WIDE + 1.0), 2.5, z), grey)
		Machines.box(f, Vector3(0.22, 0.22, 2.2), Vector3(x * (WIDE + 1.0), 5.0, 0), grey)
	for z: float in [-0.35, 0.35]: Machines.box(f, Vector3(WIDE * 2 + 2.2, 0.2, 0.2), Vector3(0, 5.1, z), Color(0.70, 0.20, 0.18))
	add_child(_trolley); var t := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.9, 0.35, 1.1); t.mesh = b; t.material_override = WorldLook.paint(grey, 0.6); t.position.y = 5.35; _trolley.add_child(t)
	_rope.mesh = Lever._cylinder(0.03, 1.0); _rope.material_override = WorldLook.paint(Color(0.15, 0.15, 0.16)); add_child(_rope)
	_hook.sync_to_physics = false; _hook.collision_layer = Props.SABOT; _hook.collision_mask = 0; add_child(_hook)
	Machines.rod(_hook, 0.42, 0.18, Vector3(0, 0.09, 0), grey); _light = MeshInstance3D.new(); _light.mesh = Lever._ball(0.1); _light.position.y = 0.22; _hook.add_child(_light)
	_show()

func reset() -> void:
	if held: held.let_go(); held = null
	on = false; _x = 0.0; _y = HIGH; _show()

func toggle() -> void:
	on = not on
	if not on and held: held.let_go(); held = null
	_show()

func _show() -> void:
	_trolley.position.x = _x; _hook.position = Vector3(_x, _y, 0); _light.material_override = WorldLook.paint(Color(0.95, 0.65, 0.15) if on else Color(0.2, 0.2, 0.2), 0.4)
	_rope.position = Vector3(_x, (_y + 5.2) / 2, 0); _rope.scale = Vector3(1, 5.2 - _y, 1)

func _physics_process(dt: float) -> void:
	var x := clampf(_x + (side.value if side and absf(side.value) > 0.12 else 0.0) * 1.7 * dt, -WIDE, WIDE)
	var y := clampf(_y - (lift.value if lift and absf(lift.value) > 0.12 else 0.0) * 1.5 * dt, LOW, HIGH)
	# do not push the hook, or what hangs on it, into something below
	if y < _y and _under(y): y = _y
	if x != _x or y != _y: _x = x; _y = y; _show()
	if held:
		if not held.tick(_hook.global_transform): held.let_go(); held = null
	elif on:
		var q := PhysicsShapeQueryParameters3D.new(); var s := BoxShape3D.new(); s.size = Vector3(0.6, 0.3, 0.6); q.shape = s; q.collision_mask = Props.LOOSE; q.transform = _hook.global_transform.translated_local(Vector3(0, -0.14, 0))
		for h: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 4):
			if h.collider is PropBody and h.collider.data.material in ["steel", "tin"]:
				var b: PropBody = h.collider; var up := _hook.global_basis.inverse() * b.global_basis.orthonormalized()
				held = Holder.new(b, Transform3D(up, Vector3(0, -Props.height(b.kind) / 2 - 0.01, 0)), 0.8); HitSounds.play(self, "steel", b.global_position, 25.0); break

func _under(y: float) -> bool:
	var tall := Props.height((held.body as PropBody).kind) if held else 0.0; var skip: Array[RID] = [_hook.get_rid()]
	if held: skip.append(held.body.get_rid())
	var q := PhysicsShapeQueryParameters3D.new(); var s := BoxShape3D.new(); s.size = Vector3(0.6, 0.06, 0.6); q.shape = s; q.exclude = skip; q.collision_mask = Props.WORLD | Props.LOOSE
	q.transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(_x, y - tall - 0.01, 0)); return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
