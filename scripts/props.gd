class_name Props
extends RefCounted
## Every loose object in one table. Add a line here and it exists.
## size in units (1 = 10 cm), mass in kg. Shapes: box [x, y, z], cup [top r, bottom r, height], can [r, height], ball [r].

const TABLE := {
	"paper_cup":   {"shape": "cup", "size": [0.27, 0.38, 0.95], "mass": 0.003, "friction": 0.45, "bounce": 0.15, "color": Color(0.86, 0.85, 0.80)},
	"foam_block":  {"shape": "box", "size": [0.5, 0.5, 0.5], "mass": 0.005, "friction": 0.7, "bounce": 0.2, "color": Color(0.72, 0.24, 0.20)},
	"wood_block":  {"shape": "box", "size": [0.4, 0.4, 0.8], "mass": 0.080, "friction": 0.5, "bounce": 0.1, "color": Color(0.70, 0.54, 0.35)},
	"empty_can":   {"shape": "can", "size": [0.33, 1.2], "mass": 0.014, "friction": 0.35, "bounce": 0.15, "color": Color(0.62, 0.65, 0.68)},
	"foam_ball":   {"shape": "ball", "size": [0.35], "mass": 0.006, "friction": 0.6, "bounce": 0.55, "color": Color(0.85, 0.62, 0.18)},
	"carton":      {"shape": "box", "size": [1.4, 1.1, 1.4], "mass": 0.120, "friction": 0.5, "bounce": 0.05, "color": Color(0.60, 0.47, 0.32)},
}
const WORLD := 1    # collision layers: things he walks on
const LOOSE := 2    # things he pushes
const SABOT := 4

static func make(kind: String) -> RigidBody3D:
	var d: Dictionary = TABLE[kind]
	var s: Array = d.size
	var mesh: Mesh; var shape: Shape3D
	match d.shape:
		"box":
			mesh = BoxMesh.new(); mesh.size = Vector3(s[0], s[1], s[2])
			shape = BoxShape3D.new(); shape.size = mesh.size
		"cup":
			mesh = CylinderMesh.new(); mesh.top_radius = s[0]; mesh.bottom_radius = s[1]; mesh.height = s[2]; mesh.radial_segments = 20; mesh.rings = 0
			shape = mesh.create_convex_shape()
		"can":
			mesh = CylinderMesh.new(); mesh.top_radius = s[0]; mesh.bottom_radius = s[0]; mesh.height = s[1]; mesh.radial_segments = 20; mesh.rings = 0
			shape = CylinderShape3D.new(); shape.radius = s[0]; shape.height = s[1]
		"ball":
			mesh = SphereMesh.new(); mesh.radius = s[0]; mesh.height = s[0] * 2.0
			shape = SphereShape3D.new(); shape.radius = s[0]
	var b := RigidBody3D.new()
	b.mass = d.mass; b.collision_layer = LOOSE; b.collision_mask = WORLD | LOOSE | SABOT
	b.continuous_cd = true
	var pm := PhysicsMaterial.new(); pm.friction = d.friction; pm.bounce = d.bounce; b.physics_material_override = pm
	if d.shape == "ball": b.angular_damp = 0.6
	var mi := MeshInstance3D.new(); mi.mesh = mesh
	var m := StandardMaterial3D.new(); m.albedo_color = d.color; m.roughness = 0.8; mi.material_override = m
	var c := CollisionShape3D.new(); c.shape = shape
	b.add_child(mi); b.add_child(c); b.set_meta("kind", kind)
	return b

static func height(kind: String) -> float:
	var d: Dictionary = TABLE[kind]
	match d.shape:
		"box": return d.size[1]
		"ball": return d.size[0] * 2.0
	return d.size[-1]
