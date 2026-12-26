extends "res://scripts/walk_test.gd"
## Uneven ground and loose objects to push. The first piece of the sandbox.

const STONE := Color(0.42, 0.43, 0.45)
const PLACES := [["Start", Vector3(0, 0, 0), 0.0], ["Ramp", Vector3(-9, 0, -2), 0.0], ["Stairs", Vector3(9, 0, -2), 0.0],
	["Rubble", Vector3(-20, 0, -2), 0.0], ["Hills", Vector3(20, 0, 0), 0.0], ["Stepping stones", Vector3(0, 0, 9), PI], ["Tunnel", Vector3(-11, 0, 9), PI]]
var body := SabotBody.new()
var place := 0
## True small-scale gravity looks sped up on a robot this big on screen, so the default is softer. Falls take 1/sqrt(share) as long.
const GRAVITY := [["Soft", 0.4], ["True scale", 1.0], ["Floaty", 0.2]]
var pull := 0
var _loose := []         # [body, where it started]

func _ready() -> void:
	super()
	set_pull(0)
	_box(Vector3(400, 2, 400), Vector3(0, -1, 0), Color.WHITE, false)
	_build_world()
	_build_loose()
	add_child(body); body.setup(rig, gait)
	help.text = "Left stick / WASD: walk     Right stick / arrows: turn, tilt camera     Click right stick or V: free cam     D-pad up/down or E/Q: zoom\nRB or Tab: next area     Menu or R: put everything back     D-pad right or G: gravity     X or F: real / arcade     Y or C: camo / red-white     Esc: quit"

func _unhandled_input(e: InputEvent) -> void:
	super(e)
	if e.is_echo() or not e.is_pressed(): return
	if (e is InputEventJoypadButton and e.button_index == JOY_BUTTON_DPAD_RIGHT) or (e is InputEventKey and e.physical_keycode == KEY_G): set_pull((pull + 1) % GRAVITY.size())
	if (e is InputEventJoypadButton and e.button_index == JOY_BUTTON_RIGHT_SHOULDER) or (e is InputEventKey and e.physical_keycode == KEY_TAB):
		place = (place + 1) % PLACES.size(); go_to(PLACES[place][1], PLACES[place][2])

func set_pull(i: int) -> void:
	pull = i
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, 98.1 * GRAVITY[i][1])
	for o: Array in _loose: o[0].sleeping = false

func restart() -> void:
	place = 0
	go_to(Vector3.ZERO, 0.0)
	for o: Array in _loose:
		var b: RigidBody3D = o[0]
		b.global_transform = o[1]; b.linear_velocity = Vector3.ZERO; b.angular_velocity = Vector3.ZERO
		b.reset_physics_interpolation()

func go_to(p: Vector3, heading: float) -> void:
	gait._y = p.y
	gait.reset(p, heading); cam_yaw = heading
	draw_robot(); body.follow()
	rig.reset_physics_interpolation()

func _physics_process(dt: float) -> void:
	super(dt)
	body.follow()

func show_info() -> void:
	super()
	info.text = PLACES[place][0] + "\n" + info.text + "\nBody tilt %d°, height %.1f cm\nGravity: %s" % [roundi(rad_to_deg(gait.body_transform().basis.y.angle_to(Vector3.UP))), gait._y * 10, GRAVITY[pull][0]]

func camera_room(from: Vector3, back: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, from + back * (dist + 0.4), Props.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return maxf(from.distance_to(hit.position) - 0.4, 0.5) if hit else dist

# ---------------------------------------------------------------- building
func _solid(mesh: Mesh, shape: Shape3D, at: Transform3D, color: Color, seen := true) -> void:
	var b := StaticBody3D.new(); b.collision_layer = Props.WORLD; b.collision_mask = 0; b.transform = at
	var pm := PhysicsMaterial.new(); pm.friction = 0.7; b.physics_material_override = pm
	var c := CollisionShape3D.new(); c.shape = shape; b.add_child(c)
	if seen:
		var m := MeshInstance3D.new(); m.mesh = mesh
		var mat := StandardMaterial3D.new(); mat.albedo_color = color; mat.roughness = 0.95; m.material_override = mat; b.add_child(m)
	add_child(b)

func _box(size: Vector3, at: Vector3, color := STONE, seen := true, turned := Vector3.ZERO) -> void:
	var m := BoxMesh.new(); m.size = size
	var s := BoxShape3D.new(); s.size = size
	_solid(m, s, Transform3D(Basis.from_euler(turned), at), color, seen)

## Wedge that climbs toward -Z, or toward +Z when flipped.
func _ramp(w: float, h: float, length: float, at: Vector3, flip := false) -> void:
	var m := PrismMesh.new(); m.size = Vector3(length, h, w); m.left_to_right = 1.0
	_solid(m, m.create_convex_shape(), Transform3D(Basis(Vector3.UP, -PI / 2 if flip else PI / 2), at + Vector3(0, h / 2, 0)), STONE)

func _build_world() -> void:
	# ramp up, platform, steeper ramp down
	_ramp(5, 2.0, 7.0, Vector3(-9, 0, -8.5))
	_box(Vector3(5, 2, 5), Vector3(-9, 1, -14.5))
	_ramp(5, 2.0, 5.5, Vector3(-9, 0, -19.75), true)
	# stairs: 2 cm steps up, a landing, 2 cm steps down
	for i in 7:
		_box(Vector3(5, 0.2 * (i + 1), 1.0), Vector3(9, 0.1 * (i + 1), -6.0 - i))
		_box(Vector3(5, 0.2 * (i + 1), 1.0), Vector3(9, 0.1 * (i + 1), -23.0 + i))
	_box(Vector3(5, 1.4, 4.0), Vector3(9, 0.7, -14.5))
	# rubble: flat slabs at random heights and angles
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	for i in 150:
		var s := Vector3(rng.randf_range(0.5, 1.5), rng.randf_range(0.1, 0.32), rng.randf_range(0.5, 1.5))
		_box(s, Vector3(-20 + rng.randf_range(-3.5, 3.5), s.y * 0.3, rng.randf_range(-16, -5)), STONE.lightened(rng.randf_range(-0.1, 0.15)), true, Vector3(rng.randf_range(-0.08, 0.08), rng.randf() * TAU, rng.randf_range(-0.08, 0.08)))
	# hills
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cell := 0.5
	for ix in 32:
		for iz in 40:
			for c: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var x: float = (ix + c[0]) * cell - 8.0; var z: float = (iz + c[1]) * cell - 10.0
				st.set_smooth_group(0); st.add_vertex(Vector3(x, _hill(x, z), z))
	st.index(); st.generate_normals()
	var hm := st.commit()
	_solid(hm, hm.create_trimesh_shape(), Transform3D(Basis.IDENTITY, Vector3(22, 0, -14)), STONE)
	# stepping stones: a raised path with holes in it
	_ramp(5, 0.6, 3.0, Vector3(0, 0, 14.5), true)
	for iz in 8:
		for ix in 5:
			_box(Vector3(0.8, 0.6, 1.0), Vector3(-2.0 + ix, 0.3, 16.6 + iz * 1.3))
	_ramp(5, 0.6, 3.0, Vector3(0, 0, 27.7))
	# tunnel he fits through, with walls on both sides
	for x: float in [-13.4, -8.6]: _box(Vector3(0.4, 3.4, 8), Vector3(x, 1.7, 18))
	_box(Vector3(5.2, 0.3, 8), Vector3(-11, 3.55, 18))

static func _hill(x: float, z: float) -> float:
	var edge := smoothstep(0.0, 3.0, minf(8.0 - absf(x), 10.0 - absf(z)))
	return edge * (0.55 + 0.45 * sin(x * 0.75) * cos(z * 0.6) + 0.18 * sin(x * 1.9 + z * 1.3))

func _build_loose() -> void:
	for row in 4:   # cup pyramid straight ahead
		for i in 4 - row: _drop("paper_cup", Vector3((i - (3 - row) * 0.5) * 0.82, row * 0.95, -7))
	for i in 5: _drop("foam_block", Vector3(3.2, i * 0.5, -5))
	for i in 3: _drop("empty_can", Vector3(-3.4 + i * 0.75, 0, -5))
	for i in 6: _drop("foam_ball", Vector3(-2.5 + i, 0, -11))
	for i in 4: _drop("wood_block", Vector3(2.5 + i * 0.7, 0, -9))
	_drop("carton", Vector3(-3, 0, -9)); _drop("carton", Vector3(-3, 1.1, -9))
	for i in 3: _drop("foam_ball", Vector3(-10 + i, 2.0, -14))
	for i in 3: _drop("paper_cup", Vector3(-12 + i, 0, 18))

func _drop(kind: String, at: Vector3) -> RigidBody3D:
	var b := Props.make(kind)
	b.position = at + Vector3(0, Props.height(kind) / 2 + 0.005, 0)
	add_child(b); _loose.append([b, b.transform])
	return b
