class_name Ruins
extends RefCounted
## Bombed-out apartment blocks, heaps of rubble and bare trees. Each kind is made once and shared by every copy, so a whole city of them loads fast.
## Front is +Z, the middle of the footprint is the origin, the ground is y = 0.

const BAY := 3.0             # width of a window bay, and height of a floor
## bays wide, bays deep, floors, damage 0 to 1, seed. One line adds a building.
const HOUSES := [[3, 3, 5, 0.15, 1], [4, 3, 7, 0.35, 2], [4, 3, 8, 0.65, 3], [5, 3, 7, 0.85, 4], [5, 3, 8, 0.5, 5], [3, 3, 6, 0.95, 6], [3, 3, 8, 0.6, 7], [6, 3, 6, 0.75, 8], [4, 3, 4, 0.12, 9], [5, 3, 5, 0.25, 10], [2, 3, 7, 0.45, 11], [2, 3, 5, 0.8, 12]]
const HEAPS := 5
static var _made := {}
static var _cube := []
static var _parts := []      # surface -> [points, normals, numbers]
static var _rng := RandomNumberGenerator.new()

static func _begin(surfaces: int, start: int) -> void:
	if _cube.is_empty(): _cube = BoxMesh.new().get_mesh_arrays()
	_rng.seed = start; _parts = []
	for i in surfaces: _parts.append([PackedVector3Array(), PackedVector3Array(), PackedInt32Array()])

static func _box(s: int, size: Vector3, at: Vector3, on := Transform3D.IDENTITY, turned := Vector3.ZERO) -> void:
	var b := on.basis * Basis.from_euler(turned); var p: Array = _parts[s]; var first: int = p[0].size()
	p[0].append_array(Transform3D(b * Basis.from_scale(size), on * at) * (_cube[Mesh.ARRAY_VERTEX] as PackedVector3Array)); p[1].append_array(Transform3D(b, Vector3.ZERO) * (_cube[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	for k: int in _cube[Mesh.ARRAY_INDEX]: p[2].append(first + k)

static func _end() -> Dictionary:
	var mesh := ArrayMesh.new()
	for p: Array in _parts:
		if p[0].is_empty(): p[0].append_array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]); p[1].append_array([Vector3.UP, Vector3.UP, Vector3.UP]); p[2].append_array([0, 1, 2])
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = p[0]; a[Mesh.ARRAY_NORMAL] = p[1]; a[Mesh.ARRAY_INDEX] = p[2]; mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return {"mesh": mesh, "shape": mesh.create_trimesh_shape()}

static func _r(a: float, b: float) -> float: return _rng.randf_range(a, b)

## {"mesh", "shape", "w", "d", "hurt"}. Surfaces: wall, concrete, dark inside, steel.
static func house(kind: int) -> Dictionary:
	if _made.has(kind): return _made[kind]
	var q: Array = HOUSES[kind]; var nx: int = q[0]; var nz: int = q[1]; var floors: int = q[2]; var hurt: float = q[3]; _begin(4, q[4])
	var w := nx * BAY; var d := nz * BAY
	# how many floors still stand in each bay: bites taken out of the top, mostly at the corners
	var bites := []
	for i in (0 if hurt < 0.3 else (1 if hurt < 0.6 else 2)): bites.append([Vector2(0.0 if _rng.randf() < 0.5 else nx - 1.0, _r(0, nz - 1.0)), _r(1.8, 3.4) + hurt])
	var top := []
	for x in nx:
		top.append([])
		for z in nz:
			var h := float(floors)
			for b: Array in bites: h -= maxf(1.0 - Vector2(x, z).distance_to(b[0]) / b[1], 0.0) * floors * (0.2 + hurt * 0.75)
			top[x].append(clampi(roundi(h - (_r(0, 1.0) if hurt > 0.3 else 0.0)), 1, floors))
	var at_top := func(x: int, z: int) -> int: return top[x][z] if x >= 0 and z >= 0 and x < nx and z < nz else 0
	for z in range(1, nz - 1): for x in range(1, nx - 1):      # nothing in the middle stands on its own
		var by := [at_top.call(x - 1, z), at_top.call(x + 1, z), at_top.call(x, z - 1), at_top.call(x, z + 1)]; by.sort(); top[x][z] = mini(top[x][z], by[2])
	for z in nz:
		for x in nx:
			var c := Vector3((x + 0.5) * BAY - w / 2, 0, (z + 0.5) * BAY - d / 2)
			for f in range(1, int(top[x][z]) + 1):
				_box(1, Vector3(BAY, 0.26, BAY + (0.24 if z in [0, nz - 1] else 0.0)), c + Vector3(0, f * BAY, 0.12 * (int(z == nz - 1) - int(z == 0))))
				for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:      # torn edge: steel bars and hanging pieces
					var o := Vector2i(x, z) + n; if o.x < 0 or o.y < 0 or o.x >= nx or o.y >= nz or top[o.x][o.y] >= f: continue
					var out := Vector3(n.x, 0, n.y); var side := Vector3(n.y, 0, n.x)
					for k in 3: var l := _r(0.3, 1.3); _box(3, Vector3(0.05, 0.05, 0.05) + out.abs() * l, c + out * (BAY / 2 + l / 2) + side * _r(-1.3, 1.3) + Vector3(0, f * BAY, 0), Transform3D.IDENTITY, Vector3(_r(-0.3, 0.3), _r(-0.3, 0.3), _r(-0.3, 0.3)))
					for k in 2: _box(1, Vector3(_r(0.4, 1.2), 0.24, _r(0.4, 1.2)), c + out * (BAY / 2 + _r(0.0, 0.4)) + side * _r(-1.0, 1.0) + Vector3(0, f * BAY - _r(0.0, 0.25), 0), Transform3D.IDENTITY, Vector3(_r(-0.5, 0.5), _r(0, 3), _r(-0.5, 0.5)))
			var low: int = [at_top.call(x - 1, z), at_top.call(x + 1, z), at_top.call(x, z - 1), at_top.call(x, z + 1)].min()
			for f in range(0 if hurt > 0.3 else 99, int(top[x][z])):      # the concrete frame, where it can be seen
				if f >= low: for sx: float in [-1.0, 1.0]: for sz: float in [-1.0, 1.0]: _box(1, Vector3(0.26, BAY, 0.26), c + Vector3(sx * (BAY / 2 - 0.16), (f + 0.5) * BAY, sz * (BAY / 2 - 0.16)))
			for f in int(top[x][z]):       # walls inside
				if z == 0 and _rng.randf() > hurt * 0.25: _box(2, Vector3(BAY, BAY - 0.2, 0.16), c + Vector3(0, (f + 0.5) * BAY, BAY / 2))
				if x > 0 and x % 2 == 0 and _rng.randf() > hurt * 0.35: _box(2, Vector3(0.16, BAY - 0.2, BAY), c + Vector3(-BAY / 2, (f + 0.5) * BAY, 0))
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI / 2); var n: int = nx if side % 2 == 0 else nz; var deep := (d if side % 2 == 0 else w) / 2 - 0.15
		for i in n:
			var on := Transform3D(turn, turn * Vector3((i + 0.5 - n / 2.0) * BAY, 0, deep)); var in_x := clampi(floori((on.origin.x + w / 2) / BAY), 0, nx - 1); var in_z := clampi(floori((on.origin.z + d / 2) / BAY), 0, nz - 1); var up: int = top[in_x][in_z]
			for f in up: _bay(on.translated_local(Vector3(0, f * BAY, 0)), f, hurt, side == 0, n > 1)
			if up < floors:      # stumps of the next floor
				for s: float in [-1.0, 1.0]: if _rng.randf() < 0.75: var h := _r(0.4, 2.7); var wide := _r(0.5, 1.2); _box(0, Vector3(wide, h, 0.3), Vector3(s * (BAY - wide) / 2, up * BAY + h / 2, 0), on)
			else: _box(0, Vector3(BAY + 0.1, 0.75, 0.24), Vector3(0, floors * BAY + 0.45, 0), on)
	var x := nx - 1; var z := 0      # water tank and aerial, on a bay that still has its roof
	while z < nz and top[x][z] < floors: x -= 1; if x < 0: x = nx - 1; z += 1
	if z < nz: var c := Vector3((x + 0.5) * BAY - w / 2, floors * BAY, (z + 0.5) * BAY - d / 2); _box(1, Vector3(1.9, 1.5, 1.9), c + Vector3(0, 0.85, 0)); _box(3, Vector3(0.07, 3.4, 0.07), c + Vector3(1.2, 1.7, 1.2))
	_made[kind] = _end(); _made[kind].merge({"w": w, "d": d, "hurt": hurt}); return _made[kind]

## One window bay of an outer wall: whole, blown open, or gone.
static func _bay(on: Transform3D, f: int, hurt: float, front: bool, open: bool) -> void:
	if _rng.randf() < hurt * 0.26 and open:
		for s: float in [-1.0, 1.0]: for k in 2: var wide := _r(0.15, 0.7); var h := _r(0.7, 1.5); _box(0, Vector3(wide, h, 0.3), Vector3(s * (BAY - wide) / 2, h / 2 if k == 0 else BAY - h / 2, 0), on, Vector3(0, 0, _r(-0.05, 0.05)))
		return
	if not front and _rng.randf() < 0.42:      # blind wall, sometimes with a shell hole
		if _rng.randf() > hurt * 0.4: _box(0, Vector3(BAY, BAY, 0.3), Vector3(0, BAY / 2, 0), on); return
		var x := _r(-0.5, 0.5); var y := _r(1.1, 1.9); var r := _r(0.35, 0.75)
		_box(0, Vector3(BAY, y - r, 0.3), Vector3(0, (y - r) / 2, 0), on); _box(0, Vector3(BAY, BAY - y - r, 0.3), Vector3(0, (BAY + y + r) / 2, 0), on)
		var l := BAY / 2 + x - r; _box(0, Vector3(l, r * 2, 0.3), Vector3(-BAY / 2 + l / 2, y, 0), on); l = BAY / 2 - x - r; _box(0, Vector3(l, r * 2, 0.3), Vector3(BAY / 2 - l / 2, y, 0), on)
		for k in 4: _box(0, Vector3(r, r, 0.28), Vector3(x, y, 0) + Vector3(1 if k % 2 else -1, 1 if k > 1 else -1, 0) * r, on, Vector3(0, 0, PI / 4))
		return
	var ow := 2.2 if f == 0 and front else 1.4; var low := 0.35 if f == 0 and front else 0.95; var high := 2.45; var jamb := (BAY - ow) / 2
	for s: float in [-1.0, 1.0]: _box(0, Vector3(jamb, BAY, 0.3), Vector3(s * (BAY - jamb) / 2, BAY / 2, 0), on)
	_box(0, Vector3(ow, low, 0.3), Vector3(0, low / 2, 0), on); _box(0, Vector3(ow, BAY - high, 0.3), Vector3(0, (BAY + high) / 2, 0), on)
	if _rng.randf() > hurt * 0.9: _box(2, Vector3(ow, high - low, 0.06), Vector3(0, (high + low) / 2, -0.09), on)
	if f > 0: _box(1, Vector3(ow + 0.2, 0.1, 0.44), Vector3(0, low, 0.05), on)
	if f > 0 and front and _rng.randf() < 0.45:      # balcony
		var hang := _r(-0.25, 0.0) if _rng.randf() < hurt * 0.5 else 0.0
		_box(1, Vector3(2.5, 0.16, 1.0), Vector3(0, 0.12, 0.6), on, Vector3(-hang, 0, hang))
		if _rng.randf() > hurt * 0.6: _box(0, Vector3(2.5, 0.8, 0.09), Vector3(0, 0.55, 1.05), on, Vector3(-hang, 0, hang))

## Rubble along the foot of a wall, about 7 long and 2.6 deep. Surfaces: rubble, concrete, steel.
static func heap(kind: int) -> Dictionary:
	var key := "heap%d" % kind
	if _made.has(key): return _made[key]
	_begin(3, 40 + kind); var l := _r(2.8, 3.6); var d := 1.25; var tall := _r(0.7, 1.5); var p: Array = _parts[0]; var hill := func(x: float, z: float) -> float: return tall * maxf(1.0 - x * x, 0.0) * maxf(1.0 - z * z, 0.0)
	var pts := []
	for i in 11: for k in 6: var x := i / 5.0 - 1.0; var z := k / 2.5 - 1.0; var y: float = hill.call(x, z); pts.append(Vector3(x * l, y * _r(0.75, 1.15), z * d))
	for i in 10: for k in 5: for t: Array in [[0, 6, 1], [1, 6, 7]]:
		var a: Array = t.map(func(o: int) -> Vector3: return pts[i * 6 + k + o]); var n: Vector3 = (a[1] - a[0]).cross(a[2] - a[0]).normalized(); if n.y < 0: a.reverse(); n = -n
		for v: Vector3 in [a[0], a[2], a[1]]: p[2].append(p[0].size()); p[0].append(v); p[1].append(n)
	for i in 46:
		var x := _r(-0.95, 0.95); var z := _r(-0.9, 0.9); var s := Vector3(_r(0.2, 0.9), _r(0.12, 0.34), _r(0.2, 0.7)) * _r(0.6, 1.15)
		_box(1 if i % 3 else 0, s, Vector3(x * l, hill.call(x, z) + 0.03, z * (d - 0.3)), Transform3D.IDENTITY, Vector3(_r(-0.6, 0.6), _r(0, TAU), _r(-0.6, 0.6)))
	for i in 5: _box(2, Vector3(0.04, _r(0.6, 1.5), 0.04), Vector3(_r(-0.6, 0.6) * l, tall * 0.7, _r(-0.4, 0.4)), Transform3D.IDENTITY, Vector3(_r(-0.9, 0.9), 0, _r(-0.9, 0.9)))
	_made[key] = _end(); return _made[key]

## A bare, burnt tree.
static func tree(kind: int) -> Dictionary:
	var key := "tree%d" % kind
	if _made.has(key): return _made[key]
	_begin(1, 70 + kind); _limb(Vector3.ZERO, Vector3(_r(-0.1, 0.1), 1, _r(-0.1, 0.1)).normalized(), _r(2.0, 2.8), 0.17, 0); _made[key] = _end()
	var s := CylinderShape3D.new(); s.radius = 0.18; s.height = 5.0; _made[key].shape = s; return _made[key]
static func _limb(at: Vector3, way: Vector3, l: float, thick: float, deep: int) -> void:
	var side := way.cross(Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.UP).normalized(); _box(0, Vector3(thick, l, thick), at + way * l / 2, Transform3D.IDENTITY, Basis(side, way, side.cross(way)).get_euler())
	if deep == 3: return
	for i in 3: _limb(at + way * l * _r(0.75, 1.0), (way + Vector3(_r(-1, 1), _r(0.0, 0.6), _r(-1, 1)) * 0.95).normalized(), l * _r(0.55, 0.8), thick * 0.58, deep + 1)
