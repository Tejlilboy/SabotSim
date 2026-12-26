class_name PushButton
extends Node3D
## Pressed by the claw, or by anything that lies on it.

signal pressed
var down := false
var _cap := MeshInstance3D.new()
var _q := PhysicsShapeQueryParameters3D.new()

func _init() -> void:
	var m := CylinderMesh.new(); m.top_radius = 0.2; m.bottom_radius = 0.22; m.height = 0.12; _cap.mesh = m; _cap.material_override = WorldLook.paint(Color(0.72, 0.20, 0.18), 0.6); _cap.position.y = 0.06; add_child(_cap)
	var s := BoxShape3D.new(); s.size = Vector3(0.56, 0.14, 0.44); _q.shape = s; _q.collision_mask = Props.LOOSE | Props.SABOT

func _physics_process(_dt: float) -> void:
	_q.transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0))
	var on := not get_world_3d().direct_space_state.intersect_shape(_q, 1).is_empty()
	if on and not down: HitSounds.play(self, "wood", global_position, 30.0); pressed.emit()
	down = on; _cap.position.y = 0.015 if on else 0.06
