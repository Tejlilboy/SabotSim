class_name Lever
extends Node3D
## A stick the claw can take hold of. Springs back to the middle when let go. Reads -1..1 along its local X.

const TALL := 0.55
const THICK := 0.16
const LEAN := 0.62      # radians at the end
var value := 0.0
var _pulled := false
var _stick := Node3D.new()

func _init() -> void:
	add_to_group("levers"); add_child(_stick)
	for p: Array in [[_cylinder(0.035, TALL), Vector3(0, TALL / 2, 0), Color(0.35, 0.36, 0.38)], [_ball(THICK / 2), Vector3(0, TALL, 0), Color(0.72, 0.20, 0.18)]]:
		var m := MeshInstance3D.new(); m.mesh = p[0]; m.position = p[1]; m.material_override = WorldLook.paint(p[2], 0.6); _stick.add_child(m)

static func _cylinder(r: float, h: float) -> Mesh: var m := CylinderMesh.new(); m.top_radius = r; m.bottom_radius = r; m.height = h; m.radial_segments = 12; return m
static func _ball(r: float) -> Mesh: var m := SphereMesh.new(); m.radius = r; m.height = r * 2; m.radial_segments = 20; m.rings = 10; return m

func knob() -> Vector3: return _stick.global_transform * Vector3(0, TALL, 0)

## The claw holds it at this place. False when the claw has moved away from where the knob can go.
func pull(at: Vector3) -> bool:
	var p := to_local(at); value = clampf(atan2(p.x, TALL) / LEAN, -1.0, 1.0); _pulled = true
	_stick.rotation.z = -value * LEAN
	return knob().distance_to(at) < 0.42

func _physics_process(dt: float) -> void:
	if not _pulled and value != 0.0: value = move_toward(value, 0.0, dt * 4.0); _stick.rotation.z = -value * LEAN
	_pulled = false
