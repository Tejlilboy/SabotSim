class_name ScoreBoard
extends StaticBody3D
## Bullseye with ten rings. Reports points for every hit.

signal scored(points: int, at: Vector3)
var radius := 2.3

func _init(size := 2.3) -> void:
	radius = size; collision_layer = Props.WORLD; collision_mask = 0
	Machines.box(self, Vector3(size * 2.2, size * 2.2, 0.3), Vector3.ZERO, Color(0.86, 0.86, 0.84))
	var colors := [Color(0.35, 0.36, 0.38), Color(0.86, 0.86, 0.84), Color(0.70, 0.20, 0.18), Color(0.86, 0.86, 0.84), Color(0.70, 0.20, 0.18)]
	for i in 5:
		var m := MeshInstance3D.new(); var d := CylinderMesh.new(); d.top_radius = size * (1.0 - i * 0.2); d.bottom_radius = d.top_radius; d.height = 0.004; d.radial_segments = 64; m.mesh = d
		m.material_override = Machines._look(colors[i]); m.position.z = 0.152 + i * 0.0015; m.rotation.x = PI / 2; add_child(m)

func hit_by_gel(at: Vector3, impulse: Vector3) -> void:
	if impulse.length() < 0.02: return
	var p := to_local(at)
	if p.z < 0.1: return
	var r := Vector2(p.x, p.y).length() / radius
	scored.emit(clampi(10 - floori(r * 10.0), 0, 10), at)
