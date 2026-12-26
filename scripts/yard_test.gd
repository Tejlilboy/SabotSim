extends Node3D
## The test yard: uneven ground, loose objects and a small range. The first piece of the sandbox.

const STONE := Color(0.42, 0.43, 0.45)
const PLACES := [["Range", Vector3(38, 0, 0), 0.0], ["Machines", Vector3(62, 0, 0), 0.0], ["Loose objects", Vector3(0, 0, 0), 0.0], ["Ramp", Vector3(-9, 0, -2), 0.0], ["Stairs", Vector3(9, 0, -2), 0.0],
	["Rubble", Vector3(-20, 0, -2), 0.0], ["Hills", Vector3(20, 0, 0), 0.0], ["Stepping stones", Vector3(0, 0, 9), PI], ["Tunnel", Vector3(-11, 0, 9), PI]]
## True small-scale gravity looks sped up on a robot this big on screen. Tejwant picked Floaty. Falls take 1/sqrt(share) as long.
const GRAVITY := [["Floaty", 0.2], ["Soft", 0.4], ["True scale", 1.0]]
const HELP := "Left stick / WASD: walk     Right stick / arrows / mouse: turn or aim     LB / Space: fire mode     RT / left click: fire (half pull or right click: spin wheels)
Y / Q: swap views     Click right stick / V: free cam     D-pad up, down / R, E: zoom     B / T: reload     Click left stick / H: heavy round
RB / Tab: next area     D-pad left / Backspace: put everything back     D-pad right / G: gravity     X / F: real or arcade     C: skin     L: aim arc     View / F1: hide this"
var player := SabotPlayer.new()
var hud := SabotHud.new()
var place := 0
var pull := 0
var help_on := true
var _machines := []
var _rest_ticks := 0
var _to_rest := []       # just placed: put to sleep once all their neighbours are there too
var _loose := []         # [body, where it started]
# shortcuts for the tests
var gait: SabotGait:
	get: return player.gait
var rig: SabotRig:
	get: return player.rig
var stick: Vector2:
	set(v): player.stick = v
	get: return player.stick
var turn: float:
	set(v): player.turn = v
	get: return player.turn

func _ready() -> void:
	WorldLook.add_to(self)
	_box(Vector3(3000, 2, 3000), Vector3(0, -1, 0), Color.WHITE, false)
	_build_world()
	_build_range()
	_build_loose()
	_build_machines()
	add_child(player)
	add_child(hud); hud.setup(player)
	set_pull(0)
	go_to(PLACES[0][1], PLACES[0][2])
	if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Lets a test drive instead of the controller.
func hands_off() -> void:
	player.set_process(false); player.set_process_unhandled_input(false); hud.set_process(false); set_process_unhandled_input(false)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_echo() or not e.is_pressed(): return
	var b: int = e.button_index if e is InputEventJoypadButton else -1
	var k: int = e.physical_keycode if e is InputEventKey else 0
	if b == JOY_BUTTON_RIGHT_SHOULDER or k == KEY_TAB:
		place = (place + 1) % PLACES.size(); go_to(PLACES[place][1], PLACES[place][2])
	elif b == JOY_BUTTON_DPAD_LEFT or b == JOY_BUTTON_START or k == KEY_BACKSPACE: restart()
	elif b == JOY_BUTTON_DPAD_RIGHT or k == KEY_G: set_pull((pull + 1) % GRAVITY.size())
	elif b == JOY_BUTTON_BACK or k == KEY_F1: help_on = not help_on
	elif k == KEY_ESCAPE:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else: get_tree().quit()
	elif e is InputEventMouseButton: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(_dt: float) -> void:
	hud.note.text = "%s     %s     Gravity: %s" % [PLACES[place][0], player.feel.capitalize(), GRAVITY[pull][0]]
	hud.note.text += ("     FREE CAM" if player.free_cam else "") + ("\n" + HELP if help_on else "")
	hud.note.label_settings.font_size = 15
	hud.note.position = Vector2(28, 60)

func _physics_process(_dt: float) -> void:
	if _to_rest.is_empty(): return
	# the engine only accepts this once the objects have been through a step together, so ask a few ticks in a row
	for b: PropBody in _to_rest: PhysicsServer3D.body_set_state(b.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, true)
	_rest_ticks += 1
	if _rest_ticks >= 3: _to_rest.clear(); _rest_ticks = 0

func set_pull(i: int) -> void:
	pull = i
	player.gun.gravity = 98.1 * GRAVITY[i][1]
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, player.gun.gravity)

## Puts every object back and stands Sabot at the start of the area he is in.
func restart() -> void:
	player.gun.clear()
	go_to(PLACES[place][1], PLACES[place][2])
	Debris.clear()
	for o: Array in _loose: o[0].put_back(); _to_rest.append(o[0])
	_rest_ticks = 0
	for m: Machine in _machines: m.reset()

func go_to(p: Vector3, heading: float) -> void: player.place(p, heading)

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

func _build_range() -> void:
	# bullseye board, 2 m out
	_box(Vector3(5, 5, 0.3), Vector3(38, 4.0, -20), Color(0.86, 0.86, 0.84))
	for x: float in [36.4, 39.6]: _box(Vector3(0.2, 1.5, 0.2), Vector3(x, 0.75, -20))
	var rings := [[2.3, Color(0.35, 0.36, 0.38)], [1.8, Color(0.86, 0.86, 0.84)], [1.35, Color(0.70, 0.20, 0.18)], [0.9, Color(0.86, 0.86, 0.84)], [0.45, Color(0.70, 0.20, 0.18)]]
	for i in rings.size():
		var m := MeshInstance3D.new(); var d := CylinderMesh.new(); d.top_radius = rings[i][0]; d.bottom_radius = d.top_radius; d.height = 0.004; d.radial_segments = 64; m.mesh = d
		var mat := StandardMaterial3D.new(); mat.albedo_color = rings[i][1]; mat.roughness = 0.95; m.material_override = mat
		m.position = Vector3(38, 4.0, -19.848 + i * 0.001); m.rotation.x = PI / 2; add_child(m)
	# far wall to catch long shots
	_box(Vector3(26, 7, 0.5), Vector3(38, 3.5, -45), STONE.darkened(0.1))
	# tables
	_box(Vector3(5, 1.2, 1.6), Vector3(31, 0.6, -13)); _box(Vector3(3, 1.2, 1.6), Vector3(45, 0.6, -13)); _box(Vector3(5, 0.8, 1.6), Vector3(38, 0.4, -10))

func _build_loose() -> void:
	for row in 4:   # on the range tables
		for i in 4 - row: _drop("paper_cup" if (row + i) % 2 else "red_cup", Vector3(31 + (i - (3 - row) * 0.5) * 0.82, 1.2 + row * 0.95, -13))
	for row in 6:
		for i in 2: _drop("foam_block", Vector3(44.7 + i * 0.56, 1.2 + row * 0.5, -13))
	for i in 4: _drop("empty_can", Vector3(36.4 + i * 1.05, 0.8, -10))
	for row in 4:   # cup pyramid straight ahead
		for i in 4 - row: _drop("paper_cup", Vector3((i - (3 - row) * 0.5) * 0.82, row * 0.95, -7))
	for i in 5: _drop("foam_block", Vector3(3.2, i * 0.5, -5))
	for i in 3: _drop("empty_can", Vector3(-3.4 + i * 0.75, 0, -5))
	for i in 6: _drop("foam_ball", Vector3(-2.5 + i, 0, -11))
	for i in 4: _drop("wood_block", Vector3(2.5 + i * 0.7, 0, -9))
	_drop("carton", Vector3(-3, 0, -9)); _drop("carton", Vector3(-3, 1.1, -9))
	for i in 3: _drop("foam_ball", Vector3(-10 + i, 2.0, -14))
	for i in 3: _drop("paper_cup", Vector3(-12 + i, 0, 18))

## Placed objects rest until touched, so stacks do not shift by themselves. Pass false for one that should fall.
func _drop(kind: String, at: Vector3, resting := true) -> PropBody:
	var b := Props.make(kind)
	b.position = at + Vector3(0, Props.height(kind) / 2 + 0.003, 0)
	add_child(b); b.home = b.global_transform; _loose.append([b, b.transform])
	if resting: _to_rest.append(b); _rest_ticks = 0
	return b

func _build_machines() -> void:
	var x := 62.0
	for i in 4: _machines.append(Machines.steel_plate(self, Vector3(x - 3.6 + i * 2.4, 0, -19)))
	for i in 2: _machines.append(Machines.swinging_target(self, Vector3(x - 8 - i * 3.2, 0, -14)))
	_machines.append(Machines.wrecking_ball(self, Vector3(x + 9, 0, -12)))
	for row in 8:   # tower for the wrecking ball
		_drop("foam_plank", Vector3(x + 9, row * 0.3, -14))
	_machines.append(Machines.seesaw(self, Vector3(x + 6.2, 0, -8), PI / 2))
	_drop("foam_ball", Vector3(x + 4.5, 0.0, -11))
	# breakable: a tile wall, bottles on a table, crates
	for row in 3:
		for i in 4: _drop("tile", Vector3(x - 1.53 + i * 1.02, row * 1.0, -14))
	_box(Vector3(5, 0.8, 1.2), Vector3(x, 0.4, -9.5))
	for i in 5: _drop("bottle", Vector3(x - 1.8 + i * 0.9, 0.8, -9.5))
	_drop("crate", Vector3(x - 5.5, 0, -10)); _drop("crate", Vector3(x - 5.5, 1.2, -10)); _drop("crate", Vector3(x - 7.0, 0, -10))
	for i in 24:   # dominoes in a curve
		var t := i / 23.0 * 1.5
		var d := _drop("domino", Vector3(x - 14 + sin(t) * 8.0, 0, 2 - cos(t) * 8.0))
		d.rotation.y = -t + PI / 2; d.home = d.global_transform; _loose[-1][1] = d.transform
