class_name TerrainZone
extends Zone
## Terrain field: a hill with boulders, craters, a mud lake, gravel, and an ice rink for curling with the cannon.

const LAND := Rect2(-24, -50, 48, 36)      # x, z of the hilly part
const CELL := 0.5
const HILL := Vector2(8, -35)
const CRATERS := [[Vector2(-14, -23.5), 4.0, 0.85], [Vector2(17, -21.5), 3.0, 0.6]]   # middle, rim radius, rim height
const MUD := Vector2(-13, -39)
const MUD_WIDE := 6.2
const MUD_TOP := 0.5
const FLAGS := [Vector2(-14, -23.5), Vector2(-13, -39), Vector2(2, -46), Vector2(8, -35), Vector2(17, -21.5)]
const ICE := Rect2(7.5, -13.0, 8, 13.5)
const HOUSE := Vector2(11.5, -10.0)        # middle of the curling rings
var pucks := []
var running := false
var time := 0.0
var last := -1.0
var better := false
var seen := []            # flags reached
var curl := 0
var _flags := []
var _dents := [Vector2(6.6, -33.6), Vector2(9.6, -33.8), Vector2(8.2, -36.8)]
var _wait := 0.0

## Ground height inside this zone.
func high(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := 0.55 + 0.25 * (sin(x * 0.5 + 0.6) + sin(z * 0.45))
	h += 2.6 * exp(-p.distance_squared_to(HILL) / (2.0 * 5.5 * 5.5))
	for d: Vector2 in _dents: h -= 0.22 * exp(-p.distance_squared_to(d) / 0.72)
	for c: Array in CRATERS:
		var r := p.distance_to(c[0]); var w: float = c[1]
		var bowl: float = c[2] * (r * r / (w * w) if r < w else exp(-pow((r - w) / 2.2, 2.0)))
		h = lerpf(maxf(bowl, 0.03), h, smoothstep(w, w + 4.0, r))
	var m := p.distance_to(MUD); h = lerpf(0.32, lerpf(0.95, h, smoothstep(7.0, 10.0, m)), smoothstep(3.0, 7.0, m))
	var edge := minf(minf(x - LAND.position.x, LAND.end.x - x), minf(z - LAND.position.y, LAND.end.y - z))
	return lerpf(-0.08, h, smoothstep(0.0, 5.5, edge))

func build() -> void:
	_land()
	var mud := MeshInstance3D.new(); var disc := CylinderMesh.new(); disc.top_radius = MUD_WIDE; disc.bottom_radius = MUD_WIDE; disc.height = 0.02; disc.radial_segments = 48; mud.mesh = disc
	mud.material_override = WorldLook.paint(Color(0.27, 0.21, 0.16), 0.35); mud.position = Vector3(MUD.x, MUD_TOP, MUD.y); add_child(mud)
	var thick := Area3D.new(); thick.collision_layer = 0; thick.collision_mask = Props.LOOSE; thick.linear_damp_space_override = Area3D.SPACE_OVERRIDE_COMBINE; thick.linear_damp = 7.0; thick.angular_damp_space_override = Area3D.SPACE_OVERRIDE_COMBINE; thick.angular_damp = 7.0
	var c := CollisionShape3D.new(); var cs := CylinderShape3D.new(); cs.radius = MUD_WIDE; cs.height = 0.6; c.shape = cs; thick.add_child(c); thick.position = Vector3(MUD.x, MUD_TOP - 0.3, MUD.y); add_child(thick)
	for d: Vector2 in _dents:
		var p := d      # the lowest spot of the dent, so the boulder does not want to move
		for i in 300: p -= Vector2(high(p.x + 0.05, p.y) - high(p.x - 0.05, p.y), high(p.x, p.y + 0.05) - high(p.x, p.y - 0.05)) * 0.5
		_drop("boulder", Vector3(p.x, high(p.x, p.y) + 0.01, p.y))
	# gravel: loose stones on a dark patch
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	_patch(Vector3(9, 0, 8), Vector3(-13, 0, -7.5), Color(0.36, 0.355, 0.35))
	for i in 7: for k in 8: _drop("pebble", Vector3(-16.6 + i * 1.15 + rng.randf_range(-0.35, 0.35), 0.02, -10.9 + k * 0.98 + rng.randf_range(-0.3, 0.3)))
	for i in 40: var s := Vector3(rng.randf_range(0.3, 0.7), 0.12, rng.randf_range(0.3, 0.7)); _box(s, Vector3(-13 + rng.randf_range(-4.2, 4.2), 0.03, -7.5 + rng.randf_range(-3.7, 3.7)), STONE.darkened(rng.randf_range(0.0, 0.2)), true, Vector3(0, rng.randf() * TAU, 0))
	_ice()
	_sign("Gravel", Vector3(-13, 2.4, -12.4), 0.9); _sign("Curling", Vector3(11.5, 2.4, -13.6), 0.9)
	_sign("Mud", Vector3(MUD.x, 3.0, MUD.y - 7.5), 0.9); _sign("Summit", Vector3(HILL.x, high(HILL.x, HILL.y) + 4.6, HILL.y), 0.9)
	for f: Vector2 in FLAGS: _flags.append(_flag(f))
	_show_flags()

func _land() -> void:
	var nx := int(LAND.size.x / CELL) + 1; var nz := int(LAND.size.y / CELL) + 1
	var v := PackedVector3Array(); var n := PackedVector3Array(); var idx := PackedInt32Array()
	for k in nz:
		for i in nx:
			var x := LAND.position.x + i * CELL; var z := LAND.position.y + k * CELL; v.append(Vector3(x, high(x, z), z))
			n.append(Vector3(high(x - 0.1, z) - high(x + 0.1, z), 0.2, high(x, z - 0.1) - high(x, z + 0.1)).normalized())
			if i < nx - 1 and k < nz - 1: var a := k * nx + i; idx.append_array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_solid(m, m.create_trimesh_shape(), Transform3D.IDENTITY, STONE)
	var look := WorldLook.paint(Color(0.47, 0.455, 0.42), 0.93); look.set_shader_parameter("grid", true)      # earth, with the floor grid draped over it so the slopes show
	(get_child(-1).get_child(1) as MeshInstance3D).material_override = look

## Thin colored area on the flat floor, only to look at.
func _patch(size: Vector3, at: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(size.x, 0.02, size.z); m.mesh = b; m.position = at + Vector3(0, 0.004, 0); m.material_override = WorldLook.paint(color); add_child(m); m.set_meta("still", true)

func _ice() -> void:
	var mid := Vector3(ICE.get_center().x, 0.0, ICE.get_center().y)
	_box(Vector3(ICE.size.x, 0.06, ICE.size.y), mid + Vector3(0, 0.03, 0), Color(0.74, 0.82, 0.88))
	var ice := get_child(-1) as StaticBody3D; ice.physics_material_override.friction = 0.012; ice.get_child(1).material_override = WorldLook.paint(Color(0.74, 0.82, 0.88), 0.12)
	for x: float in [-1.0, 1.0]: _box(Vector3(0.2, 0.3, ICE.size.y + 0.4), mid + Vector3(x * (ICE.size.x / 2 + 0.1), 0.15, 0), DARK)
	_box(Vector3(ICE.size.x, 0.3, 0.2), mid + Vector3(0, 0.15, -ICE.size.y / 2 - 0.1), DARK)
	for r: Array in [[2.4, RED], [1.7, PALE], [1.0, RED], [0.4, PALE]]:
		var m := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = r[0]; c.bottom_radius = r[0]; c.height = 0.01; c.radial_segments = 40; m.mesh = c; m.material_override = WorldLook.paint(r[1], 0.3); m.position = Vector3(HOUSE.x, 0.062 + (2.4 - r[0]) * 0.004, HOUSE.y); add_child(m)
	for i in 4: pucks.append(_drop("puck", Vector3(HOUSE.x - 2.4 + i * 1.6, 0.06, -2.2))); pucks[i].linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE; pucks[i].linear_damp = 0.0      # only the ice slows them

func _flag(at: Vector2) -> MeshInstance3D:
	var y := high(at.x, at.y); var pole := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.05; c.bottom_radius = 0.05; c.height = 3.8; pole.mesh = c; pole.material_override = WorldLook.paint(DARK); pole.position = Vector3(at.x, y + 1.9, at.y); add_child(pole)
	var m := MeshInstance3D.new(); var p := PrismMesh.new(); p.size = Vector3(0.7, 1.2, 0.05); m.mesh = p; m.rotation.z = -PI / 2; m.position = Vector3(0.62, 1.5, 0); pole.add_child(m); return m

func _show_flags() -> void:
	for i in _flags.size(): _flags[i].material_override = WorldLook.paint(PALE if i in seen else RED)

func zone_tick(dt: float) -> void:
	var p := here(); var at := Vector2(p.x, p.z)
	# mud takes hold as his feet go under it
	var wet := 1.0 - smoothstep(MUD_WIDE - 2.0, MUD_WIDE, at.distance_to(MUD)); player.slow = move_toward(player.slow, lerpf(1.0, 0.45, wet), dt * 1.5)
	if running:
		time += dt
		for i in FLAGS.size():
			if i in seen or at.distance_to(FLAGS[i]) > 2.2: continue
			seen.append(i); _show_flags(); _pop("%d of %d" % [seen.size(), FLAGS.size()], player.gait.pos + Vector3(0, 3.4, 0), RED)
			if seen.size() == FLAGS.size(): running = false; last = time; news = NEWS; better = Scores.offer("flags_" + player.feel, time, true)
	_wait -= dt
	if _wait > 0.0: return
	_wait = 0.25; curl = 0
	for b: PropBody in pucks:
		var q := to_local(b.global_position); var d := Vector2(q.x, q.z).distance_to(HOUSE)
		curl += 5 if d < 0.4 else 3 if d < 1.0 else 2 if d < 1.7 else 1 if d < 2.4 else 0
	if curl > 0 and pucks.all(func(b: PropBody) -> bool: return b.linear_velocity.length() < 0.05): Scores.offer("curling", curl)

func _on_ice() -> bool: var p := here(); return ICE.grow(5.0).has_point(Vector2(p.x, p.z)) and p.z > -8.0 and p.x > 4.0

func status() -> String:
	var tail := "    best (%s): %s" % [player.feel, CourseZone.clock(Scores.best("flags_" + player.feel))] if Scores.best("flags_" + player.feel) > 0 else ""
	if running: return "Flags %d of %d    %s%s" % [seen.size(), FLAGS.size(), CourseZone.clock(time), tail]
	if _on_ice(): return "Curling: %d points" % curl + ("    best: %d" % int(Scores.best("curling")) if Scores.best("curling") > 0 else "") + "    shoot the pucks into the rings"
	if news > 0.0: return "All flags in %s%s%s" % [CourseZone.clock(last), ", new best!" if better else "", tail]
	if player.slow < 0.8: return "Mud slows him down"
	return "Hill, craters, mud, gravel and ice" + tail

func action() -> Dictionary:
	if player.mode == SabotPlayer.Mode.ARM: return {}
	if running: return {"text": "Stop the flag run", "call": func() -> void: running = false; seen = []; _show_flags()}
	if _on_ice(): return {"text": "Put the pucks back", "call": func() -> void: for b: PropBody in pucks: b.put_back()}
	return {"text": "Flag run: reach all five", "call": start_run}

func start_run() -> void: player.place(global_position, global_rotation.y); seen = []; time = 0.0; last = -1.0; running = true; _show_flags()

func left() -> void:
	news = 0.0; if running: running = false; seen = []; _show_flags()
func reset_zone() -> void: reset_objects(); running = false; seen = []; last = -1.0; news = 0.0; _show_flags()
