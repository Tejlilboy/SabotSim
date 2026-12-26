class_name DistrictZone
extends Zone
## Big city (the battle district): a ruined city with a real street plan, made for fighting tanks. NODES and ROADS are the whole plan: the pavements, blocks,
## buildings, lamps and the routes of the tanks all follow from them, so a new street is one line.

## Crossings, x and z.
const NODES := {"gate": Vector2(0, -16), "s1": Vector2(56, -16), "s2": Vector2(112, -16), "w1": Vector2(-60, -58), "a1": Vector2(0, -58), "b1": Vector2(50, -60), "c1": Vector2(104, -62),
	"w2": Vector2(-60, -104), "circle": Vector2(0, -104), "b2": Vector2(50, -104), "c2": Vector2(104, -104), "e2": Vector2(156, -104),
	"w3": Vector2(-60, -148), "a3": Vector2(0, -156), "b3": Vector2(46, -148), "c3": Vector2(102, -152), "e3": Vector2(156, -150),
	"w4": Vector2(-60, -196), "a4": Vector2(13, -202), "b4": Vector2(58, -200), "c4": Vector2(108, -200), "e4": Vector2(156, -194),
	"n1": Vector2(28, -244), "n2": Vector2(76, -244), "n3": Vector2(126, -244)}
## from, to, kind, corners in between (rounded off). The ring comes first and in order: it closes the city.
const ROADS := [["gate", "s1", "ring"], ["s1", "s2", "ring"], ["s2", "e2", "ring", Vector2(156, -16)], ["e2", "e3", "ring"], ["e3", "e4", "ring"], ["e4", "n3", "ring", Vector2(156, -244)], ["n3", "n2", "ring"], ["n2", "n1", "ring"],
	["n1", "w4", "ring", Vector2(-60, -244)], ["w4", "w3", "ring"], ["w3", "w2", "ring"], ["w2", "w1", "ring"], ["w1", "gate", "ring", Vector2(-60, -16)],
	["gate", "a1", "avenue"], ["a1", "circle", "avenue"], ["circle", "a3", "avenue"], ["a3", "a4", "avenue"], ["a4", "n1", "avenue"],
	["w2", "circle", "avenue"], ["circle", "b2", "avenue"], ["b2", "c2", "avenue"], ["c2", "e2", "avenue"],
	["circle", "b3", "main"], ["b3", "c4", "main"], ["c4", "n3", "main"],
	["w1", "a1", "street"], ["a1", "b1", "street"], ["b1", "c1", "street"], ["s1", "b1", "street"], ["b1", "b2", "street"], ["s2", "c1", "street"], ["c1", "c2", "street"], ["b2", "b3", "street"], ["c2", "c3", "street"], ["c3", "e3", "street"], ["c3", "c4", "street"], ["c4", "e4", "street"],
	["w3", "a3", "street"], ["a4", "b4", "street"], ["b3", "b4", "street", Vector2(44, -178)], ["b4", "n2", "street", Vector2(76, -212)]]
## Half the width, and how far from the middle the tanks keep: they drive on the right.
const KINDS := {"avenue": {"half": 8.0, "lane": 2.6}, "main": {"half": 6.0, "lane": 2.8}, "ring": {"half": 6.0, "lane": 2.8}, "street": {"half": 5.0, "lane": 2.2}}
const CIRCLE := "circle"     # this crossing is a roundabout
const ISLAND := 7.0
const ROUND := 18.0          # outer edge of the roundabout
const WALK := 3.0            # width of the pavement
## Places with something special instead of houses: what, middle, size.
const SPECIAL := [["plaza", Vector2(22, -80), Vector2(22, 23)], ["deck", Vector2(82, -38), Vector2(20, 24)], ["yard", Vector2(131, -44), Vector2(22, 20)], ["tower", Vector2(130, -128), Vector2(21, 21)], ["park", Vector2(-24, -190), Vector2(38, 40)], ["yard", Vector2(-26, -37), Vector2(22, 20)]]
const WALLS := [Color(0.56, 0.53, 0.48), Color(0.62, 0.58, 0.51), Color(0.50, 0.50, 0.49), Color(0.66, 0.63, 0.58), Color(0.53, 0.48, 0.42)]
const ROAD := Color(0.30, 0.31, 0.33)
const GLASS := Color(0.20, 0.25, 0.31)
var battle := Battle.new()
var pads := []               # {"at", "left", "node"}
var roads := []              # {"a", "b", "line", "half", "lane", "kind"}, line from a to b
var arms := {}               # crossing -> its roads
var houses := 0
var _rng := RandomNumberGenerator.new()
var _taken := []             # what stands already: [middle, half size, turn]

static func v3(p: Vector2, y := 0.0) -> Vector3: return Vector3(p.x, y, p.y)
static func yaw(way: Vector2) -> float: return atan2(way.x, way.y)

func build() -> void:
	_rng.seed = 8; _plan()
	# the ring closes the city; every other road cuts it into blocks
	var ring := PackedVector2Array()
	for r: Dictionary in roads: if r.kind == "ring": ring.append_array(r.line.slice(0, -1))
	if Geometry2D.is_polygon_clockwise(ring): ring.reverse()
	var blocks: Array = Geometry2D.offset_polygon(ring, -KINDS.ring.half); var cut := {}
	for r: Dictionary in roads: if r.kind == "ring": cut[r.a] = true; cut[r.b] = true
	var todo := roads.filter(func(r: Dictionary) -> bool: return r.kind != "ring")
	while todo:      # always go on from a road that is cut already, or a block would get a hole in it
		for r: Dictionary in todo.duplicate():
			if not (cut.has(r.a) or cut.has(r.b)): continue
			todo.erase(r); cut[r.a] = true; cut[r.b] = true; blocks = _cut(blocks, Geometry2D.offset_polyline(r.line, r.half)[0])
	var disc := PackedVector2Array()
	for i in 48: disc.append(NODES[CIRCLE] + Vector2.from_angle(i * TAU / 48) * ROUND)
	blocks = _cut(blocks, disc)
	_face(ring, 0.006, ROAD, "road")      # under everything: shows where a corner is rounded off
	for r: Dictionary in roads: _face(Geometry2D.offset_polyline(r.line, r.half + 0.05, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)[0], 0.012, ROAD, "road")
	_face(disc, 0.012, ROAD, "road")
	for s: Array in SPECIAL: _taken.append([s[1], s[2] / 2, 0.0]); call("_" + s[0], v3(s[1], 0.12))
	for b: PackedVector2Array in blocks:
		for c: PackedVector2Array in Geometry2D.offset_polygon(b, -2.2): for d: PackedVector2Array in Geometry2D.offset_polygon(c, 2.2, Geometry2D.JOIN_ROUND):
			_block(d)
			for lot: PackedVector2Array in Geometry2D.offset_polygon(b, -WALK): _face(lot, 0.128, Color(0.47, 0.45, 0.41), "sand"); _fill(lot)
	# outside the ring: a closed row of houses, open at the gate
	var outer := Geometry2D.offset_polygon(ring, KINDS.ring.half)[0]; var far := Geometry2D.offset_polygon(ring, KINDS.ring.half + WALK + 10.5)[0]; var gate := PackedVector2Array([Vector2(-8, -30), Vector2(8, -30), Vector2(8, 30), Vector2(-8, 30)])
	for side: float in [-1.0, 1.0]:
		var half := PackedVector2Array([Vector2(0, 100), Vector2(300 * side, 100), Vector2(300 * side, -400), Vector2(0, -400)])
		for b: PackedVector2Array in _cut(_cut(Geometry2D.intersect_polygons(far, half), outer), gate):
			_block(b); var near := Geometry2D.offset_polygon(ring, KINDS.ring.half + WALK)[0]; for lot: PackedVector2Array in _cut([b], near): _fill(lot, near)
	_face(PackedVector2Array([Vector2(-8, -22), Vector2(8, -22), Vector2(8, 5), Vector2(-8, 5)]), 0.012, ROAD, "road")
	for s: float in [-1.0, 1.0]: _box(Vector3(0.5, 4.6, 0.5), Vector3(s * 8.4, 2.3, -4.6), DARK)
	_box(Vector3(17.3, 0.9, 0.5), Vector3(0, 5.0, -4.6), RED); _sign("BIG CITY", Vector3(0, 5.0, -4.33), 1.0)
	_roundabout(); _marks(); _street_things()
	for n: String in ["a1", "b1", "c1", "w2", "circle", "b2", "c2", "e3", "a3", "b3", "a4", "c4", "w4", "n2"]: WorldLook.add_lamp(self, v3(NODES[n], 15.0))
	add_child(battle); battle.setup(self)

# --- from the plan to shapes ----------------------------------------------------------------------------------------
func _plan() -> void:
	for q: Array in ROADS:
		var pts := [NODES[q[0]]] + q.slice(3) + [NODES[q[1]]]; var line := PackedVector2Array([pts[0]])
		for i in range(1, pts.size() - 1):      # round off each corner
			var p: Vector2 = pts[i]; var a: Vector2 = pts[i - 1] - p; var b: Vector2 = pts[i + 1] - p; var r := minf(minf(a.length(), b.length()) * 0.85, 26.0)
			for k in 9: var t := k / 8.0; line.append(p + a.normalized() * r * (1 - t) * (1 - t) + b.normalized() * r * t * t)
		line.append(pts[-1]); var road := {"a": q[0], "b": q[1], "line": line, "kind": q[2]}; road.merge(KINDS[q[2]]); roads.append(road)
		for n: String in [q[0], q[1]]: arms.get_or_add(n, []).append(road)

static func _cut(shapes: Array, away: PackedVector2Array) -> Array:
	var out := []
	for s: PackedVector2Array in shapes:
		for p: PackedVector2Array in Geometry2D.clip_polygons(s, away): if Geometry2D.is_polygon_clockwise(p): push_error("a street plan with a hole in a block")
		out.append_array(Geometry2D.clip_polygons(s, away))
	return out

## A flat patch to look at.
func _face(p: PackedVector2Array, y: float, color: Color, what := "") -> void:
	var a := []; a.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var n := PackedVector3Array(); var t := Geometry2D.triangulate_polygon(p); var up := PackedInt32Array()
	for q: Vector2 in p: v.append(v3(q, y)); n.append(Vector3.UP)
	for i in range(0, t.size(), 3): var turned := (p[t[i + 1]] - p[t[i]]).cross(p[t[i + 2]] - p[t[i]]) < 0.0; up.append_array([t[i], t[i + (2 if turned else 1)], t[i + (1 if turned else 2)]])
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_INDEX] = up; _pile(WorldLook.paint(color, 0.95, 0.0, false, false, what), a, Transform3D.IDENTITY, Basis.IDENTITY)

## Pavement with a kerb, 1.2 cm above the road. Also what he walks on.
func _block(p: PackedVector2Array) -> void:
	var tone := STONE.lightened(0.16); _face(p, 0.12, tone, "pavement"); var v := PackedVector3Array(); var n := PackedVector3Array(); var k := PackedInt32Array()
	for i in p.size():
		var a := p[i]; var b := p[(i + 1) % p.size()]; var out := v3((b - a).orthogonal().normalized()); if Geometry2D.is_point_in_polygon((a + b) / 2 + Vector2(out.x, out.z) * 0.05, p): out = -out
		var f := v.size(); v.append_array([v3(a), v3(b), v3(b, 0.12), v3(a, 0.12)]); for q in 4: n.append(out)
		k.append_array([f, f + 1, f + 2, f, f + 2, f + 3] if (v[f + 1] - v[f]).cross(v[f + 2] - v[f]).dot(out) < 0.0 else [f, f + 2, f + 1, f, f + 3, f + 2])
	var m := []; m.resize(Mesh.ARRAY_MAX); m[Mesh.ARRAY_VERTEX] = v; m[Mesh.ARRAY_NORMAL] = n; m[Mesh.ARRAY_INDEX] = k; _pile(WorldLook.paint(PALE.darkened(0.2)), m, Transform3D.IDENTITY, Basis.IDENTITY)
	var body := _body()
	for part: PackedVector2Array in Geometry2D.decompose_polygon_in_convex(p):
		var pts := PackedVector3Array(); for q: Vector2 in part: pts.append(v3(q, 0.12)); pts.append(v3(q, -0.3))
		var c := CollisionShape3D.new(); c.shape = Props._hull(pts); body.add_child(c)

func _body() -> StaticBody3D: var b := StaticBody3D.new(); b.collision_layer = Props.WORLD; b.collision_mask = 0; var m := PhysicsMaterial.new(); m.friction = 0.7; b.physics_material_override = m; add_child(b); return b

func _shared(make: Dictionary, at: Vector3, turned: float, looks: Array) -> void:
	var b := _body(); b.position = at; b.rotation.y = turned; var c := CollisionShape3D.new(); c.shape = make.shape; b.add_child(c); var m := MeshInstance3D.new(); m.mesh = make.mesh; b.add_child(m)
	if looks.size() == 1: m.material_override = looks[0]; return      # goes into the big meshes
	for i in looks.size(): m.set_surface_override_material(i, looks[i])

# --- buildings ------------------------------------------------------------------------------------------------------
## Puts houses along the edges of a lot, facing the street, with an alley here and there. With `near`, a closed row along that line.
func _fill(lot: PackedVector2Array, near := PackedVector2Array()) -> void:
	if near: _row(lot, near); return
	for i in lot.size():
		var a := lot[i]; var b := lot[(i + 1) % lot.size()]; var l := a.distance_to(b); if l < 6.2: continue
		var way := (b - a) / l; var into := way.orthogonal(); if not Geometry2D.is_point_in_polygon((a + b) / 2 + into * 0.4, lot): into = -into
		var u := 0.1
		while u < l - 6.0:
			var put := false; var first := _rng.randi() % Ruins.HOUSES.size()
			for k in Ruins.HOUSES.size():
				var kind := (first + k * 5) % Ruins.HOUSES.size(); var w: float = Ruins.HOUSES[kind][0] * Ruins.BAY; var d: float = Ruins.HOUSES[kind][1] * Ruins.BAY
				if u + w > l or not _free(a + way * (u + w / 2) + into * (d / 2 + 0.12), Vector2(w, d) / 2, yaw(-into), lot): continue
				_ruin(kind, a + way * (u + w / 2) + into * (d / 2 + 0.12), -into); u += w + (3.6 if _rng.randf() < 0.3 else 0.12); put = true; break
			if not put: u += 1.5
	# courtyards: rubble, dead trees and things people left behind
	var box := Rect2(lot[0], Vector2.ZERO); for p: Vector2 in lot: box = box.expand(p)
	for i in int(box.get_area() / 55.0):
		var at := box.position + Vector2(_rng.randf(), _rng.randf()) * box.size; var t := _rng.randf() * TAU; if not _free(at, Vector2(4.2, 2.2), t, lot): continue
		_taken.append([at, Vector2(3.6, 1.6), t]); var what := _rng.randi() % 8
		if what < 4: _heap(at, Vector2(sin(t), cos(t)))
		elif what < 7: _tree(at)
		else: _facing(["crate", "carton", "fuel_barrel"][_rng.randi() % 3], v3(at, 0.13), rad_to_deg(t))

func _row(lot: PackedVector2Array, near: PackedVector2Array) -> void:
	var line := near.duplicate(); line.append(near[0]); var u := 0.0; var l := _long(line)
	while u < l:
		var put := false; var first := _rng.randi() % Ruins.HOUSES.size()
		for k in Ruins.HOUSES.size():
			var kind := (first + k * 5) % Ruins.HOUSES.size(); var w: float = Ruins.HOUSES[kind][0] * Ruins.BAY; var d: float = Ruins.HOUSES[kind][1] * Ruins.BAY; var p := _along(line, u + w / 2); var into: Vector2 = p[1].orthogonal(); if Geometry2D.is_point_in_polygon(p[0] + into, near): into = -into
			if not _free(p[0] + into * (d / 2 + 0.12), Vector2(w, d) / 2, yaw(-into), lot): continue
			_ruin(kind, p[0] + into * (d / 2 + 0.12), -into); u += w + 0.12; put = true; break
		if not put: u += 0.8

func _free(at: Vector2, half: Vector2, turned: float, lot: PackedVector2Array) -> bool:
	var x := Vector2(cos(turned), -sin(turned)); var z := Vector2(sin(turned), cos(turned))
	for i: float in [-1.0, 0.0, 1.0]: for k: float in [-1.0, 0.0, 1.0]: if not Geometry2D.is_point_in_polygon(at + x * i * half.x + z * k * half.y, lot): return false
	for t: Array in _taken: if _touch(at, half, turned, t[0], t[1], t[2]): return false
	return true

## Do two turned rectangles overlap?
static func _touch(p: Vector2, a: Vector2, pa: float, q: Vector2, b: Vector2, pb: float) -> bool:
	var ax := [Vector2(cos(pa), -sin(pa)), Vector2(sin(pa), cos(pa))]; var bx := [Vector2(cos(pb), -sin(pb)), Vector2(sin(pb), cos(pb))]
	for n: Vector2 in ax + bx:
		if absf((q - p).dot(n)) > a.x * absf(n.dot(ax[0])) + a.y * absf(n.dot(ax[1])) + b.x * absf(n.dot(bx[0])) + b.y * absf(n.dot(bx[1])) - 0.02: return false
	return true

func _ruin(kind: int, at: Vector2, out: Vector2) -> void:
	var h := Ruins.house(kind); houses += 1; _taken.append([at, Vector2(h.w, h.d) / 2, yaw(out)])
	_shared(h, v3(at, 0.12), yaw(out), [WorldLook.paint(WALLS[_rng.randi() % WALLS.size()], 0.95, 0.0, false, false, "wall"), WorldLook.paint(STONE, 0.95, 0.0, false, false, "concrete"), WorldLook.paint(Color(0.21, 0.20, 0.19), 0.9, 0.0, false, false, "concrete"), WorldLook.paint(Color(0.30, 0.21, 0.16), 0.8)])
	if h.hurt < 0.4: return
	var side := out.orthogonal()
	for u: float in ([0.0] if h.w < 10.0 else [-0.27, 0.27]): if _rng.randf() < h.hurt + 0.1: _heap(at + out * (h.d / 2 + 1.35) + side * (u * h.w + _rng.randf_range(-0.6, 0.6)), out)

func _heap(at: Vector2, out: Vector2) -> void: _shared(Ruins.heap(_rng.randi() % Ruins.HEAPS), v3(at, 0.1), yaw(out), [WorldLook.paint(Color(0.50, 0.47, 0.43), 0.95, 0.0, false, false, "rubble"), WorldLook.paint(STONE.lightened(0.1), 0.95, 0.0, false, false, "concrete"), WorldLook.paint(Color(0.30, 0.21, 0.16), 0.8)])
func _tree(at: Vector2) -> void: _shared(Ruins.tree(_rng.randi() % 4), v3(at, 0.1), _rng.randf() * TAU, [WorldLook.paint(Color(0.24, 0.20, 0.17), 0.95)])
func _facing(kind: String, at: Vector3, deg: float) -> void: var b := _drop(kind, at); b.rotation.y = deg_to_rad(deg); b.home = b.global_transform; _loose[-1][1] = b.transform

## An office tower that still stands: a solid block with bands of glass, pillars, a roof edge and things on the roof.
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

## Open square with a monument, low walls for cover, and a repair pad.
func _plaza(c: Vector3) -> void:
	_box(Vector3(5, 0.24, 5), c + Vector3(0, 0.12, 0), PALE); _box(Vector3(2.4, 2.2, 2.4), c + Vector3(0, 1.3, 0), STONE); _box(Vector3(1.0, 7.0, 1.0), c + Vector3(0, 5.9, 0), PALE); _deco(Vector3(1.3, 0.3, 1.3), c + Vector3(0, 9.5, 0), RED)
	for x: float in [-1.0, 1.0]: for z: float in [-1.0, 1.0]: _wall(c + Vector3(x * 7.5, 0, z * 9.0), 4.5, false); _wall(c + Vector3(x * 9.2, 0, z * 5.0), 3.5, true)
	_pad(c + Vector3(0, 0, 6.0))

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

## Dead trees, a dry basin, benches, and a repair pad.
func _park(c: Vector3) -> void:
	for i in 16: var way := Vector2.from_angle(i * TAU / 16) * _rng.randf_range(11, 17); _tree(Vector2(c.x, c.z) + way)
	for i in 12: var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12); _box(Vector3(2.35, 0.7, 0.5), c + way * 4.4 + Vector3(0, 0.35, 0), PALE.darkened(0.2), true, Vector3(0, i * TAU / 12, 0))
	_box(Vector3(1.2, 2.6, 1.2), c + Vector3(0, 1.3, 0), STONE); _pad(c + Vector3(0, 0, 9.0))
	for s: float in [-1.0, 1.0]: _box(Vector3(2.4, 0.45, 0.7), c + Vector3(s * 8.0, 0.22, 0), Color(0.40, 0.30, 0.22), true, Vector3(0, PI / 2, 0))

func _wall(at: Vector3, long: float, along: bool, turned := 0.0) -> void: _box(Vector3(0.5, 1.3, long) if along else Vector3(long, 1.3, 0.5), at + Vector3(0, 0.65, 0), PALE.darkened(0.12), true, Vector3(0, turned, 0))
func _lamp(at: Vector2, out: Vector2) -> void:
	var t := yaw(out); var o := v3(out)
	_box(Vector3(0.16, 5.2, 0.16), v3(at, 2.7), DARK); _deco(Vector3(0.14, 0.12, 1.64), v3(at, 5.3) + o * 0.75, DARK, t); _deco(Vector3(0.3, 0.1, 0.6), v3(at, 5.22) + o * 1.4, PALE, t)

# --- streets --------------------------------------------------------------------------------------------------------
## Distance to the edge of the nearest road, below zero on it. Leaves out one road.
func _off_road(p: Vector2, but := {}) -> float:
	var best := p.distance_to(NODES[CIRCLE]) - ROUND
	for r: Dictionary in roads:
		if r == but: continue
		for i in r.line.size() - 1: best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, r.line[i], r.line[i + 1])) - r.half)
	return best

## Room a crossing takes from the roads that meet there.
func reach(n: String) -> float:
	if n == CIRCLE: return ROUND
	var out := 0.0; for r: Dictionary in arms[n]: out = maxf(out, r.half)
	return out + 1.6

static func _long(line: PackedVector2Array) -> float:
	var l := 0.0; for i in line.size() - 1: l += line[i].distance_to(line[i + 1])
	return l
## [place, direction] so far along a line.
static func _along(line: PackedVector2Array, u: float) -> Array:
	for i in line.size() - 1:
		var l := line[i].distance_to(line[i + 1]); if (u <= l or i == line.size() - 2) and l > 0.0: var w := (line[i + 1] - line[i]) / l; return [line[i] + w * u, w]
		u -= l
	return []

func _roundabout() -> void:
	var c: Vector2 = NODES[CIRCLE]; var p := PackedVector2Array(); for i in 32: p.append(c + Vector2.from_angle(i * TAU / 32) * ISLAND)
	_block(p); _face(PackedVector2Array(Array(p).map(func(q: Vector2) -> Vector2: return c + (q - c) * 0.86)), 0.13, Color(0.47, 0.45, 0.41), "sand"); var at := v3(c, 0.12)
	_box(Vector3(4, 0.8, 4), at + Vector3(0, 0.4, 0), PALE); _box(Vector3(2.4, 2.4, 2.4), at + Vector3(0, 2.0, 0), STONE); _box(Vector3(1.1, 7.0, 1.1), at + Vector3(0, 6.7, 0), PALE, true, Vector3(0, 0, 0.05)); _deco(Vector3(1.4, 0.3, 1.4), at + Vector3(-0.2, 10.2, 0), RED)
	for i in 36: var w := Vector2.from_angle(i * TAU / 36); _deco(Vector3(0.18, 0.02, 1.0), v3(c + w * 12.6, 0.022), PALE, yaw(w.orthogonal()))

## Middle lines, lanes, a raised strip on the avenue, zebra crossings and stop lines.
func _marks() -> void:
	for r: Dictionary in roads:
		var l := _long(r.line); var from := reach(r.a) + 4.6; var to := l - reach(r.b) - 4.6; var u := from
		while u < to:
			var p := _along(r.line, u); var side: Vector2 = p[1].orthogonal(); var t := yaw(p[1])
			if r.kind == "avenue":
				for s: float in [-4.4, 4.4]: _deco(Vector3(0.16, 0.02, 2.0), v3(p[0] + side * s, 0.022), PALE, t)
				_box(Vector3(0.7, 0.16, 4.4), v3(p[0], 0.08), PALE.darkened(0.2), true, Vector3(0, t, 0))
			elif r.kind == "street": _deco(Vector3(0.16, 0.02, 2.0), v3(p[0], 0.022), PALE, t)
			else:
				_deco(Vector3(0.16, 0.02, 3.2), v3(p[0], 0.022), PALE, t)
				for s: float in [-1.0, 1.0]: _deco(Vector3(0.12, 0.02, 4.5 if r.line.size() == 2 else 2.4), v3(p[0] + side * s * (r.half - 0.5), 0.022), PALE, t)
			u += 4.4
		for e in 2:
			var n: String = r.a if e == 0 else r.b; var p := _along(r.line, reach(n) + 1.2 if e == 0 else l - reach(n) - 1.2); var way: Vector2 = p[1] * (1 if e else -1); var side := way.orthogonal(); var count := int(r.half * 2 / 1.25)
			for i in count: _deco(Vector3(0.62, 0.02, 1.9), v3(p[0] + side * ((i + 0.5) * 1.25 - count * 0.625), 0.022), PALE, yaw(way))
			_deco(Vector3(r.half - 0.6, 0.02, 0.35), v3(p[0] - way * 1.6 - side * (r.half / 2) * (-1 if _right(way).dot(side) > 0 else 1), 0.022), PALE, yaw(way))

static func _right(way: Vector2) -> Vector2: return Vector2(-way.y, way.x)

## Lamps, parked and wrecked cars, low walls on the middle line to hide behind, trees, barrels and cones.
func _street_things() -> void:
	var i := 0
	for r: Dictionary in roads:
		i += 1; var l := _long(r.line); var from := reach(r.a) + 3.0; var to := l - reach(r.b) - 3.0; var u := from + 2.0; var k := 0
		while u < to:
			var p := _along(r.line, u); var out: Vector2 = p[1].orthogonal() * (1 if k % 2 else -1); var at: Vector2 = p[0] + out * (r.half + 0.45); k += 1; u += 9.0
			if _off_road(at, r) > 0.4 and absf(at.x) + absf(at.y + 5.0) > 14.0 and _rng.randf() < 0.8:
				if r.kind == "avenue" and k % 4 == 0: _tree(at)
				else: _lamp(at, -out)
		if l > 34.0 and r.kind != "avenue":
			var p := _along(r.line, l / 2); _wall(v3(p[0]), 4.5, true, yaw(p[1]))
			if i % 3 == 0: for q in 2: var o := _along(r.line, l / 2 + 4.0 + q * 0.95); _drop("fuel_barrel", v3(o[0] + _right(o[1]) * (r.half - 0.8), 0.02))
		for s: float in [-1.0, 1.0]:
			if (i * 2 + int(s)) % 3 == 0 or l < 30.0: continue
			var p := _along(r.line, from + _rng.randf_range(4.0, maxf(to - from - 4.0, 5.0))); var at: Vector2 = p[0] + _right(p[1]) * s * (r.half - 1.0)
			if _off_road(at, r) > 2.0: _facing(["red_car", "white_car", "grey_car"][_rng.randi() % 3], v3(at, 0.02), rad_to_deg(yaw(p[1])) + _rng.randf_range(-7, 7))
	for x: float in [-3.2, 0.0, 3.2]: _drop("cone", Vector3(x, 0.02, -7.5))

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
func nodes() -> Array: return NODES.keys()
func next_to(n: String) -> Array: return arms[n].map(func(r: Dictionary) -> String: return r.b if r.a == n else r.a)
## A free place at a crossing. On the roundabout that is beside the island.
func node_at(n: String) -> Vector3: return to_global(v3(NODES[n] + (Vector2(12.6, 0).rotated(PI / 4) if n == CIRCLE else Vector2.ZERO)))
func nearest(at: Vector3) -> String:
	var l := to_local(at); var p := Vector2(l.x, l.z); var best := "gate"
	for n: String in NODES: if p.distance_to(NODES[n]) < p.distance_to(NODES[best]): best = n
	return best
func open(a: Vector3, b: Vector3) -> bool: return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, Props.WORLD)).is_empty()

## The right-hand lane of a road, driving away from crossing `from`, between the crossings at both ends.
func lane(r: Dictionary, from: String) -> Array:
	var line: PackedVector2Array = r.line.duplicate(); var to: String = r.b; if r.a != from: line.reverse(); to = r.a
	var u := reach(from); var end := _long(line) - reach(to); var out := []; var n := maxi(ceili((end - u) / 7.0), 1)
	for i in n + 1: var p := _along(line, lerpf(u, end, float(i) / n)); out.append(p[0] + _right(p[1]) * r.lane)
	return out

## Places to drive through from one crossing to another. Takes a random one of the short ways.
func route(from: String, to: String, start: Vector3) -> Array:
	var here2 := to_local(start); var p := Vector2(here2.x, here2.z); var out := []
	if p.distance_to(NODES[from]) > reach(from) + 5.0:      # still halfway a street: first drive to its end
		var best := INF; var on := {}
		for r: Dictionary in roads: for i in r.line.size() - 1: var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, r.line[i], r.line[i + 1])); if d < best: best = d; on = r
		from = on.a if p.distance_to(NODES[on.a]) < p.distance_to(NODES[on.b]) else on.b; out = lane(on, on.b if from == on.a else on.a)
		var k := 0; for i in out.size(): if p.distance_to(out[i]) < p.distance_to(out[k]): k = i
		out = out.slice(mini(k + 1, out.size() - 1))
	var cost := {to: 0.0}; var next := {}; var todo := [to]      # shortest way, counted back from the goal
	while todo:
		todo.sort_custom(func(a: String, b: String) -> bool: return cost[a] < cost[b]); var n: String = todo.pop_front()
		for r: Dictionary in arms[n]:
			var o: String = r.b if r.a == n else r.a; var c: float = cost[n] + _long(r.line) * randf_range(1.0, 1.5)
			if not cost.has(o) or (c < cost[o] and o in todo): cost[o] = c; next[o] = r; if not o in todo: todo.append(o)
	var at := from
	while at != to:
		var r: Dictionary = next[at]; var go := lane(r, at); if at == CIRCLE: _around(out, out[-1] if out else p, go[0])
		out.append_array(go); at = r.b if r.a == at else r.a
	if out.is_empty() and p.distance_to(NODES[to]) > 14.0: out = [NODES[to]]
	return out.map(func(q: Vector2) -> Vector3: return to_global(v3(q)))

## Round the island, always against the clock.
func _around(out: Array, from: Vector2, to: Vector2) -> void:
	var c: Vector2 = NODES[CIRCLE]; var a := (from - c).angle(); var turn := fposmod(a - (to - c).angle(), TAU); var n := int(turn / 0.4)
	for i in range(1, n): out.append(c + Vector2.from_angle(a - turn * i / n) * 12.6)

# --- zone -----------------------------------------------------------------------------------------------------------
func status() -> String:
	if battle.running:
		var n := battle.alive().size(); var t := CourseZone.clock(maxf(Battle.MATCH - battle.time, 0.0)) + " left    %d points" % battle.points if battle.mission == "deathmatch" else CourseZone.clock(battle.time)
		return "%s    %s    tanks here: %d" % [Battle.MISSIONS[battle.mission].name, t, n]
	var b := Scores.best("district"); return "Big city    pick a mission in the menu under Battle" + ("    best: " + CourseZone.clock(b) if b > 0 else "")

func action() -> Dictionary: return {} if battle.running or player.mode != SabotPlayer.Mode.WALK else {"text": ("Again: " if battle.result else "Start: ") + Battle.MISSIONS[battle.mission].name, "call": battle.start}
func left() -> void: battle.stop(); battle.result = []; battle.said_for = 0.0; news = 0.0
## In the middle of the streets, on the avenue, looking at the roundabout. The gate is for walking in.
func start() -> Vector3: return node_at("a1")
func reset_zone() -> void: battle.stop(); battle._clear(); reset_objects(); fill_pads()
