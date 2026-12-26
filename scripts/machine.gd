class_name Machine
extends Node3D
## One machine: remembers where its moving parts started, so it can be reset.

var parts := []      # [body, start transform inside the machine]
var plate: Plate

func keep(b: RigidBody3D) -> void:
	add_child(b); parts.append([b, b.transform])

func pin(a: Node3D, b: Node3D, at: Vector3) -> void:
	var j := PinJoint3D.new(); add_child(j); j.position = at; j.node_a = j.get_path_to(a); j.node_b = j.get_path_to(b)

func reset() -> void:
	if plate: plate.stand()
	for p: Array in parts:
		p[0].linear_velocity = Vector3.ZERO; p[0].angular_velocity = Vector3.ZERO; p[0].transform = p[1]; p[0].reset_physics_interpolation()
