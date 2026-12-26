class_name DistrictZone
extends Zone
## Battle district: a big grid of streets between tall buildings, made for fighting tanks. The streets are also the map the tanks drive by.

const PITCH := 32.0          # from street to street
const HALF := 5.0            # half a street
const BLOCK := 22.0
const N := 5                 # streets each way
const FIRST := Vector3(-64, 0, -12)
const LANE := 2.2            # tanks keep to the right
## One word per block, first row nearest to the start.
const PLAN := [["quad", "tower", "ruin", "quad"], ["plaza", "yard", "tower", "deck"], ["tower", "deck", "plaza", "quad"], ["quad", "ruin", "yard", "tower"]]
const GLASS := Color(0.20, 0.25, 0.31)
var battle := Battle.new()
var pads := []               # {"at", "left", "node"}
var _rng := RandomNumberGenerator.new()

func build() -> void:
	_rng.seed = 8
	var mid := Vector3(0, 0, FIRST.z - PITCH * 2)
	for i in N:
		var x := FIRST.x + i * PITCH; var z := FIRST.z - i * PITCH; var long := PITCH * 4 + HALF * 2
		_flat(Vector2(HALF * 2, long), Vector3(x, 0.0, mid.z), DARK); _flat(Vector2(long, HALF * 2), Vector3(0, 0.002, z), DARK)
		for k in 4: for d in 4:
			var u := -PITCH * 2 + k * PITCH + 9.0 + d * 4.7; _flat(Vector2(0.18, 2.2), Vector3(x, 0.012, mid.z + u), PALE); _flat(Vector2(2.2, 0.18), Vector3(u, 0.012, z), PALE)
		for k in N:      # crossings
			for s in 6: for e: float in [-6.2, 6.2]: if absf(FIRST.z - k * PITCH + e - mid.z) < PITCH * 2: _flat(Vector2(0.7, 1.6), Vector3(x - 3.75 + s * 1.5, 0.012, FIRST.z - k * PITCH + e), PALE)
	for j in 4: for i in 4:
		var c := Vector3(FIRST.x + (i + 0.5) * PITCH, 0, FIRST.z - (j + 0.5) * PITCH)
		_box(Vector3(BLOCK, 0.12, BLOCK), c + Vector3(0, 0.06, 0), STONE.lightened(0.12)); call("_" + PLAN[j][i], c + Vector3(0, 0.12, 0))
		for s: float in [-1.0, 1.0]: _lamp(c + Vector3(s * 10.4, 0.12, s * 6.0), Vector3(s, 0, 0)); _lamp(c + Vector3(s * 5.0, 0.12, -s * 10.4), Vector3(0, 0, -s))
	_edge(); _street_things()
	_flat(Vector2(10, 9), Vector3(0, 0.0, -3.5), DARK)
	for l: Vector3 in [Vector3(-48, 16, -44), Vector3(48, 16, -44), Vector3(0, 16, -76), Vector3(-48, 16, -108), Vector3(48, 16, -108), Vector3(0, 16, -138)]: WorldLook.add_lamp(self, l)
	add_child(battle); battle.setup(self)

func _flat(size: Vector2, at: Vector3, color: Color) -> void: _deco(Vector3(size.x, 0.02, size.y), at, color)
func _facing(kind: String, at: Vector3, deg: float) -> void: var b := _drop(kind, at); b.rotation.y = deg_to_rad(deg); b.home = b.global_transform; _loose[-1][1] = b.transform

# --- buildings ------------------------------------------------------------------------------------------------------
## A solid block with bands of glass, pillars, a roof edge and things on the roof.
func _house(at: Vector3, w: float, d: float, h: float, shade: float, roof := true) -> void:
	shade = snappedf(shade, 0.08); var wall := STONE.lightened(shade) if shade >= 0.0 else STONE.darkened(-shade); var floors := maxi(roundi((h - 1.0) / 3.0), 1); var tall := (h - 1.0) / floors
	_box(Vector3(w, h, d), at + Vector3(0, h / 2, 0), wall); _deco(Vector3(w + 0.3, 0.5, d + 0.3), at + Vector3(0, 0.25, 0), DARK)
	for f in floors:
		var y := 1.0 + f * tall + tall * 0.42
		_deco(Vector3(w + 0.06, tall * 0.55, d + 0.06), at + Vector3(0, y, 0), GLASS)
		for k in 2:      # a few windows with the light on
			if _rng.randf() < 0.55:
				var s := 1.0 if _rng.randf() < 0.5 else -1.0; var warm := Color(0.93, 0.80, 0.50)
				if _rng.randf() < 0.5: _deco(Vector3(1.1, tall * 0.5, 0.05), at + Vector3(_rng.randf_range(-0.38, 0.38) * w, y, s * (d / 2 + 0.03)), warm)
				else: _deco(Vector3(0.05, tall * 0.5, 1.1), at + Vector3(s * (w / 2 + 0.03), y, _rng.randf_range(-0.38, 0.38) * d), warm)
	for a: Array in [[w, d, false], [d, w, true]]:
		var n := maxi(roundi(a[0] / 2.9), 2)
		for i in n + 1:
			for s: float in [-1.0, 1.0]:
				var u: float = -a[0] / 2 + a[0] * i / n; var out: float = s * (a[1] / 2 + 0.06)
				_deco(Vector3(0.34, h - 0.2, 0.24) if not a[2] else Vector3(0.24, h - 0.2, 0.34), at + (Vector3(u, h / 2, out) if not a[2] else Vector3(out, h / 2, u)), wall.lightened(0.05))
	_deco(Vector3(w + 0.5, 0.45, d + 0.5), at + Vector3(0, h + 0.05, 0), wall.darkened(0.12))
	if not roof: return
	for i in 3: var s := Vector3(_rng.randf_range(1.0, 2.2), _rng.randf_range(0.6, 1.3), _rng.randf_range(1.0, 2.2)); _deco(s, at + Vector3(_rng.randf_range(-0.3, 0.3) * w, h + 0.25 + s.y / 2, _rng.randf_range(-0.3, 0.3) * d), DARK.lightened(0.15))
	if h > 16.0: _deco(Vector3(0.12, 5.0, 0.12), at + Vector3(w * 0.3, h + 2.6, -d * 0.3), DARK); _deco(Vector3(0.3, 0.3, 0.3), at + Vector3(w * 0.3, h + 5.2, -d * 0.3), RED)

func _tower(c: Vector3) -> void:
	var h := _rng.randf_range(20.0, 30.0); _house(c, 16, 16, h * 0.55, 0.10, false); _house(c + Vector3(0, h * 0.55, 0), 11.5, 11.5, h * 0.45, 0.16)
	for s: float in [-1.0, 1.0]: _wall(c + Vector3(s * 9.6, 0, s * 3.0), 4.0, true)

## Four houses with alleys between them: wide enough for Sabot, too narrow for a tank.
func _quad(c: Vector3) -> void:
	for x: float in [-1.0, 1.0]: for z: float in [-1.0, 1.0]: _house(c + Vector3(x * 6.3, 0, z * 6.3), 7.6, 7.6, _rng.randf_range(7.0, 17.0), _rng.randf_range(-0.12, 0.25))
	for q: Array in [["crate", 0.9, 5.0], ["fuel_barrel", -1.4, -5.5], ["carton", 5.0, -1.0]]: _facing(q[0], c + Vector3(q[1], 0.01, q[2]), _rng.randf_range(0, 90))

## Open square with a monument, low walls for cover, and a repair pad.
func _plaza(c: Vector3) -> void:
	_box(Vector3(5, 0.24, 5), c + Vector3(0, 0.12, 0), PALE); _box(Vector3(2.4, 2.2, 2.4), c + Vector3(0, 1.3, 0), STONE); _box(Vector3(1.0, 7.0, 1.0), c + Vector3(0, 5.9, 0), PALE); _deco(Vector3(1.3, 0.3, 1.3), c + Vector3(0, 9.5, 0), RED)
	for x: float in [-1.0, 1.0]: for z: float in [-1.0, 1.0]: _wall(c + Vector3(x * 7.5, 0, z * 9.0), 4.5, false); _wall(c + Vector3(x * 9.2, 0, z * 5.0), 3.5, true)
	_pad(c + Vector3(0, 0, 6.0))

## Broken shell of a house: jagged walls and plaster panels that shatter.
func _ruin(c: Vector3) -> void:
	for s: float in [-1.0, 1.0]:
		for i in 7:
			var h: float = [6.5, 5.2, 3.4, 2.2, 3.0, 1.2, 4.6][(i + (3 if s > 0 else 0)) % 7]; _box(Vector3(2.0, h, 0.5), c + Vector3(-7.0 + i * 2.0, h / 2, s * 8.0), STONE.lightened(0.14))
			if i in [0, 1, 5, 6]: _box(Vector3(0.5, h * 0.9, 2.0), c + Vector3(s * 8.0, h * 0.45, -6.0 + i * 2.0), STONE.lightened(0.08))
	for i in 4: for k in 2: _facing("tile", c + Vector3(-1.6 + i * 1.03, k * 1.002, 4.0), 0)
	for i in 26: var s := Vector3(_rng.randf_range(0.5, 1.6), _rng.randf_range(0.12, 0.34), _rng.randf_range(0.5, 1.6)); _box(s, c + Vector3(_rng.randf_range(-6, 6), s.y * 0.3, _rng.randf_range(-6, 2.5)), STONE.darkened(_rng.randi_range(0, 2) * 0.1), true, Vector3(0, _rng.randf() * TAU, 0))
	_pad(c + Vector3(0, 0, -5.0))

## Containers in rows, with barrels between them.
func _yard(c: Vector3) -> void:
	for q: Array in [[-7, -7, 0, 0], [-7, -7, 1, 0], [-7, -3.6, 0, 2], [0, -7.5, 0, 1], [7, -7, 0, 2], [7, -3.6, 0, 1], [7, -5.3, 1, 0], [-6.5, 6.5, 0, 1], [0.5, 6.8, 0, 2], [0.5, 6.8, 1, 1], [7.2, 6.5, 0, 0]]:
		var paint: Color = [Color(0.55, 0.22, 0.18), Color(0.30, 0.38, 0.42), Color(0.60, 0.56, 0.46)][q[3]]; var at := c + Vector3(q[0], 1.3 + q[2] * 2.6, q[1]); _box(Vector3(6.0, 2.6, 2.6), at, paint)
		for i in 9: for s: float in [-1.0, 1.0]: _deco(Vector3(0.14, 2.3, 0.08), at + Vector3(-2.6 + i * 0.65, 0, s * 1.32), paint.darkened(0.15))
	for q: Vector2 in [Vector2(-2, -1), Vector2(-1.1, -0.6), Vector2(3.0, 1.2), Vector2(-7, 1.5)]: _drop("fuel_barrel", c + Vector3(q.x, 0.01, q.y))
	for q: Vector2 in [Vector2(3.8, -0.6), Vector2(-4.2, 2.2)]: _drop("crate", c + Vector3(q.x, 0.01, q.y))

## Parking deck Sabot can climb: a good place to shoot from.
func _deck(c: Vector3) -> void:
	_box(Vector3(18, 2.4, 11), c + Vector3(0, 1.2, -4.5), STONE.lightened(0.05)); _ramp(5, 2.4, 10, c + Vector3(0, 0, 6.0))
	for i in 5: _deco(Vector3(2.6, 1.3, 0.06), c + Vector3(-7.2 + i * 3.6, 1.2, -10.02), GLASS)
	for x: float in [-1.0, 1.0]: _box(Vector3(6.2, 0.9, 0.3), c + Vector3(x * 5.9, 2.85, 0.85), PALE); _box(Vector3(5.0, 0.9, 0.3), c + Vector3(x * 6.5, 2.85, -9.85), PALE); _box(Vector3(0.3, 0.9, 11), c + Vector3(x * 8.85, 2.85, -4.5), PALE); _facing("grey_car" if x > 0 else "red_car", c + Vector3(x * 7.0, 2.41, -3.0), 90 + x * 6)

func _wall(at: Vector3, long: float, along: bool) -> void: _box(Vector3(0.5, 1.3, long) if along else Vector3(long, 1.3, 0.5), at + Vector3(0, 0.65, 0), PALE.darkened(0.12))
func _lamp(at: Vector3, out: Vector3) -> void:
	_box(Vector3(0.16, 5.2, 0.16), at + Vector3(0, 2.6, 0), DARK); _deco(Vector3(0.14, 0.12, 0.14) + out.abs() * 1.5, at + out * 0.75 + Vector3(0, 5.2, 0), DARK); _deco(Vector3(0.3, 0.1, 0.3) + out.abs() * 0.3, at + out * 1.4 + Vector3(0, 5.12, 0), PALE)

## A closed row of houses around the district, open at the start.
func _edge() -> void:
	var out := PITCH * 2 + HALF + 4.0; var z := FIRST.z
	for i in 11:
		var u := -PITCH * 2 + i * 12.8; var back := Vector3(u, 0, z - PITCH * 4 - HALF - 4.0); _house(back, 12.4, 8, _rng.randf_range(9, 20), _rng.randf_range(-0.15, 0.2), false)
		for s: float in [-1.0, 1.0]: _house(Vector3(s * out, 0, z - i * 12.8), 8, 12.4, _rng.randf_range(8, 19), _rng.randf_range(-0.15, 0.2), false)
	for i in 5: for s: float in [-1.0, 1.0]: _house(Vector3(s * (12.0 + i * 12.4), 0, z + HALF + 3.0), 11.8, 6, _rng.randf_range(7, 12), _rng.randf_range(-0.1, 0.2), false)
	for s: float in [-1.0, 1.0]: _box(Vector3(0.5, 4.6, 0.5), Vector3(s * 5.4, 2.3, z + HALF + 3.0), DARK)
	_box(Vector3(11.3, 0.9, 0.5), Vector3(0, 5.0, z + HALF + 3.0), RED); _sign("BATTLE DISTRICT", Vector3(0, 5.0, z + HALF + 3.27), 1.0)

## Low walls on the middle line to hide behind, parked cars, cones and barrels.
func _street_things() -> void:
	for i in N:
		for k in 4:
			var a := FIRST.x + i * PITCH; var m := FIRST.z - (k + 0.5) * PITCH; if (i + k) % 2 == 0: _wall(Vector3(a, 0, m), 4.5, true)
			var b := FIRST.x + (k + 0.5) * PITCH; var z := FIRST.z - i * PITCH; if (i + k) % 2: _wall(Vector3(b, 0, z), 4.5, false)
			if (i * 3 + k) % 4 == 1: _facing(["red_car", "white_car", "grey_car"][(i + k) % 3], Vector3(a + 4.2 * (1 if k % 2 else -1), 0.02, m + 6.0), 0 if k % 2 else 180)
			if (i + k * 3) % 5 == 2: _facing(["white_car", "grey_car", "red_car"][(i * 2 + k) % 3], Vector3(b + 5.0, 0.02, z + 4.2 * (1 if i % 2 else -1)), 90)
			if (i + k) % 4 == 3: for q in 2: _drop("fuel_barrel", Vector3(a + 4.3, 0.02, m - 4.0 - q * 0.9))
	for x: float in [-1.6, 0.0, 1.6]: _drop("cone", Vector3(x * 2.0, 0.02, -23.5))

# --- repair pads ----------------------------------------------------------------------------------------------------
func _pad(at: Vector3) -> void:
	_deco(Vector3(4.0, 0.03, 4.0), at + Vector3(0, 0.015, 0), DARK); var cross := MeshInstance3D.new(); cross.mesh = Props._boxes([[Vector3(2.4, 0.04, 0.8), Vector3.ZERO], [Vector3(0.8, 0.04, 2.4), Vector3.ZERO]]); cross.position = at + Vector3(0, 0.03, 0); add_child(cross); pads.append({"at": at, "left": 60.0, "node": cross, "on": null}); _sign("Repair", at + Vector3(0, 0.05, 2.4), 0.8).rotation.x = -PI / 2; _show_pad(pads[-1])
func _show_pad(p: Dictionary) -> void:
	var on: bool = p.left > 1.0
	if p.on != on: p.on = on; p.node.material_override = WorldLook.paint(Color(0.22, 0.62, 0.34) if on else Color(0.30, 0.32, 0.31))
func fill_pads() -> void: for p: Dictionary in pads: p.left = 60.0; _show_pad(p)

## Armor given back this tick. An empty pad slowly fills again.
func repair(dt: float, wanted: bool) -> float:
	var got := 0.0
	for p: Dictionary in pads:
		var on := wanted and here().distance_to(p.at) < 2.6
		if on and p.left > 0.0: var q := minf(14.0 * dt, p.left); p.left -= q; got += q
		elif not on: p.left = minf(p.left + dt * 1.0, 60.0)
		_show_pad(p)
	return got

# --- streets, as the tanks see them ---------------------------------------------------------------------------------
func is_node(n: Vector2i) -> bool: return n.x >= 0 and n.y >= 0 and n.x < N and n.y < N
func nodes() -> Array:
	var out := []; for i in N: for j in N: out.append(Vector2i(i, j))
	return out
func node_at(n: Vector2i) -> Vector3: return to_global(FIRST + Vector3(n.x, 0, -n.y) * PITCH)
func nearest(at: Vector3) -> Vector2i: var p := (to_local(at) - FIRST) / PITCH; return Vector2i(clampi(roundi(p.x), 0, N - 1), clampi(roundi(-p.z), 0, N - 1))
func open(a: Vector3, b: Vector3) -> bool: return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, Props.WORLD)).is_empty()

## Places to drive through from one crossing to another, on the right side of each street. Takes a random one of the short ways.
func route(from: Vector2i, to: Vector2i, start: Vector3) -> Array:
	var way := [from]; var at := from
	while at != to:
		var d := to - at; var s := Vector2i(signi(d.x), 0) if d.y == 0 or (d.x != 0 and randf() < 0.5) else Vector2i(0, signi(d.y)); at += s; way.append(at)
	if way.size() == 1: return [] if node_at(from).distance_to(start) < 4.0 else [node_at(from)]
	var out := []
	for i in way.size() - 1:
		var a := node_at(way[i]); var b := node_at(way[i + 1]); var dir := (b - a).normalized(); var right := dir.cross(Vector3.UP) * LANE
		if i > 0 or start.distance_to(a) < 7.0: out.append(a + dir * 4.5 + right)
		out.append(b - dir * 4.5 + right)
	# already past the first places: do not turn back for them
	while out.size() > 1 and (out[0] - start).dot(out[1] - out[0]) < 0.0 and start.distance_to(out[1]) < out[0].distance_to(out[1]) + 2.0: out.pop_front()
	return out

# --- zone -----------------------------------------------------------------------------------------------------------
func status() -> String:
	if battle.running:
		var n := battle.alive().size(); var t := CourseZone.clock(maxf(Battle.MATCH - battle.time, 0.0)) + " left    %d points" % battle.points if battle.mission == "deathmatch" else CourseZone.clock(battle.time)
		return "%s    %s    tanks here: %d" % [Battle.MISSIONS[battle.mission].name, t, n]
	var b := Scores.best("district"); return "Battle district    pick a mission in the menu under Battle" + ("    best: " + CourseZone.clock(b) if b > 0 else "")

func action() -> Dictionary: return {} if battle.running or player.mode != SabotPlayer.Mode.WALK else {"text": ("Again: " if battle.result else "Start: ") + Battle.MISSIONS[battle.mission].name, "call": battle.start}
func left() -> void: battle.stop()
func reset_zone() -> void: battle.stop(); battle._clear(); reset_objects(); fill_pads()
