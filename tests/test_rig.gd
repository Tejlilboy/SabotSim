extends SceneTree
## godot --headless --path . -s tests/test_rig.gd
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var s := SabotRig.new(); root.add_child(s)
	var worst_foot := 0.0; var worst_deg := 0.0; var n := 0
	var ref: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/ik_reference.json"))
	for skin: String in SabotRig.SKINS:
		s.load_skin(skin)
		var b := s.node("Sabot") if s._n.has("Sabot") else s.body
		s._n["Sabot"] = b
		b.position = Vector3(3, 0.4, -2); b.rotation = Vector3(0.05, 0.7, -0.04)
		for r: Array in ref:
			var p := b.to_global(Vector3(r[1][0], r[1][1], r[1][2]))
			s.set_foot(r[0], p)
			worst_foot = maxf(worst_foot, s.node(r[0] + "_foot").global_position.distance_to(p))
			var a: Dictionary = s.angles[r[0]]
			worst_deg = maxf(worst_deg, maxf(absf(a.yaw - r[2][0]), maxf(absf(a.raise - r[2][1]), absf(a.knee - r[2][2])))); n += 1
		b.transform = Transform3D.IDENTITY
		s.set_gun(0); var m0 := s.node("muzzle").global_position; s.set_gun(25); var m1 := s.node("muzzle").global_position
		s.set_arm(0, 0, 0, 0, 0); var g0 := s.node("grip_point").global_position; s.set_arm(90, 0, 0, 0, 0); var g1 := s.node("grip_point").global_position
		print(skin, " muzzle ", m0, " -> ", m1, " grip ", g0, " swivel90 ", g1)
	print("feet tested %d, worst foot miss %.4f mm, worst angle error vs original %.4f deg" % [n, worst_foot * 100.0, worst_deg])
	quit(0 if worst_foot < 0.001 and worst_deg < 0.05 else 1)
