class_name Props
extends RefCounted
## Every loose object in one table. Add a line here and it exists.
## size in units (1 = 10 cm), mass in kg. com = how far the center of mass sits above the middle.
## Shapes: box [x, y, z], cup [top r, bottom r, height] (hollow, open below), can [r, height], ball [r], bottle [r, height].
## breaks = {"at": impulse that breaks it, "into": [x, y, z] pieces}. A gel carries about 0.1, a heavy round 0.9.
## "shot" = a different limit for being shot.

const MATERIALS := {
	"paper":   {"friction": 0.45, "bounce": 0.15, "sound": "cup_hit", "loud": -8.0},
	"foam":    {"friction": 0.70, "bounce": 0.20, "sound": "foam_hit", "loud": -8.0},
	"wood":    {"friction": 0.50, "bounce": 0.10, "sound": "wood_hit", "loud": -4.0},
	"tin":     {"friction": 0.35, "bounce": 0.15, "sound": "can_hit", "loud": -9.0},
	"steel":   {"friction": 0.35, "bounce": 0.30, "sound": "plate_ding", "loud": -8.0},
	"glass":   {"friction": 0.35, "bounce": 0.10, "sound": "can_hit", "loud": -10.0, "break_sound": "glass_break"},
	"plaster": {"friction": 0.60, "bounce": 0.05, "sound": "wood_hit", "loud": -10.0, "break_sound": "plaster_break"},
	"drum":    {"friction": 0.40, "bounce": 0.10, "sound": "can_hit", "loud": -6.0, "break_sound": "plaster_break"},
	"rubber":  {"friction": 0.80, "bounce": 0.60, "sound": "foam_hit", "loud": -8.0},
}
const TABLE := {
	"paper_cup":   {"shape": "cup", "size": [0.27, 0.38, 0.95], "mass": 0.003, "material": "paper", "color": Color(0.86, 0.85, 0.80)},
	"red_cup":     {"shape": "cup", "size": [0.27, 0.38, 0.95], "mass": 0.003, "material": "paper", "color": Color(0.72, 0.22, 0.20)},
	"foam_block":  {"shape": "box", "size": [0.5, 0.5, 0.5], "mass": 0.005, "material": "foam", "color": Color(0.72, 0.24, 0.20)},
	"foam_plank":  {"shape": "box", "size": [1.5, 0.3, 0.5], "mass": 0.006, "material": "foam", "color": Color(0.80, 0.79, 0.75)},
	"foam_ball":   {"shape": "ball", "size": [0.35], "mass": 0.006, "material": "rubber", "color": Color(0.85, 0.62, 0.18)},
	"foam_brick":  {"shape": "box", "size": [1.0, 0.5, 0.5], "mass": 0.010, "material": "foam", "color": Color(0.78, 0.36, 0.28)},
	"wood_block":  {"shape": "box", "size": [0.4, 0.4, 0.8], "mass": 0.080, "material": "wood", "color": Color(0.70, 0.54, 0.35)},
	"domino":      {"shape": "box", "size": [0.5, 1.0, 0.16], "mass": 0.008, "material": "wood", "color": Color(0.80, 0.79, 0.75)},
	"empty_can":   {"shape": "can", "size": [0.33, 1.2], "mass": 0.014, "material": "tin", "color": Color(0.62, 0.65, 0.68)},
	"steel_ball":  {"shape": "ball", "size": [0.25], "mass": 0.510, "material": "steel", "color": Color(0.55, 0.57, 0.60)},
	# small enough for the claw, which opens 2.8 cm
	"small_cup":   {"shape": "cup", "size": [0.09, 0.12, 0.30], "mass": 0.002, "material": "paper", "color": Color(0.86, 0.85, 0.80)},
	"red_cube":    {"shape": "box", "size": [0.24, 0.24, 0.24], "mass": 0.008, "material": "wood", "color": Color(0.72, 0.22, 0.20)},
	"white_cube":  {"shape": "box", "size": [0.24, 0.24, 0.24], "mass": 0.008, "material": "wood", "color": Color(0.86, 0.85, 0.80)},
	"steel_crate": {"shape": "box", "size": [0.8, 0.8, 0.8], "mass": 0.300, "material": "steel", "color": Color(0.50, 0.53, 0.57)},
	"pebble":      {"shape": "box", "size": [0.24, 0.16, 0.28], "mass": 0.012, "material": "plaster", "color": Color(0.47, 0.46, 0.44)},
	"boulder":     {"shape": "ball", "size": [0.55], "mass": 0.150, "material": "plaster", "color": Color(0.50, 0.49, 0.47)},
	"puck":        {"shape": "can", "size": [0.42, 0.24], "mass": 0.020, "material": "steel", "color": Color(0.70, 0.22, 0.20)},
	"cone":        {"shape": "cup", "size": [0.07, 0.30, 0.70], "mass": 0.006, "material": "rubber", "color": Color(0.86, 0.42, 0.14)},
	# car: width, length, height
	"red_car":     {"shape": "car", "size": [1.1, 2.4, 0.95], "mass": 0.120, "material": "tin", "com": -0.2, "color": Color(0.66, 0.20, 0.18)},
	"white_car":   {"shape": "car", "size": [1.1, 2.4, 0.95], "mass": 0.120, "material": "tin", "com": -0.2, "color": Color(0.80, 0.80, 0.78)},
	"grey_car":    {"shape": "car", "size": [1.1, 2.4, 0.95], "mass": 0.120, "material": "tin", "com": -0.2, "color": Color(0.36, 0.40, 0.45)},
	# goes off when shot: pushes loose things within "blast" units and breaks what is close
	"fuel_barrel": {"shape": "can", "size": [0.36, 1.0], "mass": 0.050, "material": "drum", "color": Color(0.74, 0.20, 0.16), "breaks": {"at": 0.9, "shot": 0.05, "into": [2, 3, 2]}, "blast": 4.5},
	"carton":      {"shape": "box", "size": [1.4, 1.1, 1.4], "mass": 0.120, "material": "paper", "color": Color(0.60, 0.47, 0.32)},
	"bottle":      {"shape": "bottle", "size": [0.32, 1.5], "mass": 0.030, "material": "glass", "com": -0.2, "color": Color(0.30, 0.52, 0.40), "breaks": {"at": 0.05, "into": [2, 3, 2]}},
	"tile":        {"shape": "box", "size": [1.0, 1.0, 0.2], "mass": 0.060, "material": "plaster", "color": Color(0.80, 0.79, 0.76), "breaks": {"at": 0.06, "into": [3, 3, 1]}},
	"crate":       {"shape": "box", "size": [1.2, 1.2, 1.2], "mass": 0.200, "material": "wood", "color": Color(0.58, 0.44, 0.28), "breaks": {"at": 1.2, "shot": 0.5, "into": [2, 2, 2]}},
}
const WORLD := 1    # collision layers: things he walks on
const LOOSE := 2    # things he pushes
const SABOT := 4
static var _cache := {}   # meshes, shapes and materials are shared by every object of a kind

static func make(kind: String) -> PropBody:
	var d: Dictionary = TABLE[kind]
	var b := PropBody.new()
	b.setup(kind, d, parts(kind))
	return b

## The same color a little lighter or darker, so rows of bricks do not melt into one surface.
static func shade(kind: String, step: int) -> Material:
	return WorldLook.paint((TABLE[kind].color as Color).darkened(step * 0.09), 0.85)

## Air drag per unit travelled, from the average side area and the mass. Air 1.2 kg/m3, drag coefficient about 0.9.
static func air(d: Dictionary) -> float:
	var s: Array = d.size; var area := 0.0      # square units, 1 = 0.01 m2
	match d.shape:
		"box": area = (s[0] * s[1] + s[1] * s[2] + s[0] * s[2]) / 2.0
		"ball": area = PI * s[0] * s[0] * 0.55
		"cup": area = (s[0] + s[1]) * s[2]
		_: area = 2.0 * s[0] * s[-1]
	return 0.5 * 1.2 * 0.9 * area * 0.01 / float(d.mass) * 0.1

## Bodies found by a shape query, each one once: a hollow cup is made of eleven shapes and would be listed eleven times.
static func found(world: World3D, q: PhysicsShapeQueryParameters3D, most: int) -> Array:
	var seen := {}
	for hit: Dictionary in world.direct_space_state.intersect_shape(q, most): seen[hit.collider] = true
	return seen.keys()

static func height(kind: String) -> float:
	var d: Dictionary = TABLE[kind]
	match d.shape:
		"box": return d.size[1]
		"ball": return d.size[0] * 2.0
	return d.size[-1]

## {"mesh", "look", "shapes", "surface"}
static func parts(kind: String) -> Dictionary:
	if _cache.has(kind): return _cache[kind]
	var d: Dictionary = TABLE[kind]; var s: Array = d.size; var m: Dictionary = MATERIALS[d.material]
	var mesh: Mesh; var shapes := []; var extra := []
	match d.shape:
		"box":
			mesh = BoxMesh.new(); mesh.size = Vector3(s[0], s[1], s[2])
			var q := BoxShape3D.new(); q.size = mesh.size; q.margin = 0.005; shapes.append(q)
		"can":
			mesh = CylinderMesh.new(); mesh.top_radius = s[0]; mesh.bottom_radius = s[0]; mesh.height = s[1]; mesh.radial_segments = 20; mesh.rings = 0
			var q := CylinderShape3D.new(); q.radius = s[0]; q.height = s[1]; q.margin = 0.005; shapes.append(q)
		"ball":
			mesh = SphereMesh.new(); mesh.radius = s[0]; mesh.height = s[0] * 2.0; mesh.radial_segments = 24; mesh.rings = 12
			var q := SphereShape3D.new(); q.radius = s[0]; shapes.append(q)
		"cup":
			var h: float = s[2] / 2; var w := 0.035
			mesh = _lathe([Vector2(0, h), Vector2(s[0], h), Vector2(s[1], -h), Vector2(s[1] - w, -h), Vector2(s[0] - w, h - w), Vector2(0, h - w)])
			var n := 10
			for i in n:   # wall made of ten flat pieces, so the cup is really hollow
				var pts := PackedVector3Array()
				for a: float in [TAU * i / n, TAU * (i + 1) / n]:
					var o := Vector3(cos(a), 0, sin(a))
					for p: Vector2 in [Vector2(s[0], h), Vector2(s[1], -h), Vector2(s[1] - w, -h), Vector2(s[0] - w, h)]: pts.append(o * p.x + Vector3(0, p.y, 0))
				shapes.append(_hull(pts))
			var lid := PackedVector3Array()
			for i in n:
				for y: float in [h, h - w]: lid.append(Vector3(cos(TAU * i / n) * s[0], y, sin(TAU * i / n) * s[0]))
			shapes.append(_hull(lid))
		"car":
			var w: float = s[0]; var l: float = s[1]; var h: float = s[2]
			mesh = _boxes([[Vector3(w, h * 0.42, l), Vector3(0, -h * 0.12, 0)], [Vector3(w * 0.86, h * 0.05, l * 0.44), Vector3(0, h * 0.475, l * 0.06)]])
			extra = [[_boxes([[Vector3(w * 0.82, h * 0.36, l * 0.50), Vector3(0, h * 0.27, l * 0.06)]]), Color(0.16, 0.18, 0.21)], [_wheels(w, l, h * 0.21), Color(0.13, 0.13, 0.14)],
				[_boxes([[Vector3(w * 0.8, h * 0.1, 0.04), Vector3(0, -h * 0.05, -l / 2)]]), Color(0.92, 0.90, 0.80)]]
			var low := BoxShape3D.new(); low.size = Vector3(w, h * 0.59, l); low.margin = 0.005
			var top := BoxShape3D.new(); top.size = Vector3(w * 0.84, h * 0.41, l * 0.48); top.margin = 0.005
			shapes = [[low, Vector3(0, -h * 0.205, 0)], [top, Vector3(0, h * 0.295, l * 0.06)]]
		"bottle":
			var h: float = s[1] / 2; var r: float = s[0]
			var out := [Vector2(0, h - 0.13), Vector2(r * 0.34, h - 0.13), Vector2(r * 0.34, h * 0.5)]
			for i in 9:   # rounded shoulder
				var t := i / 8.0; out.append(Vector2(r * lerpf(0.34, 1.0, sin(t * PI / 2)), lerpf(h * 0.42, h * 0.02, 1.0 - cos(t * PI / 2))))
			for i in 5:   # rounded foot
				var t := i / 4.0 * PI / 2; out.append(Vector2(r * (0.86 + 0.14 * cos(t)), -h + r * 0.14 * (1.0 - sin(t))))
			out.append(Vector2(0, -h + 0.05))
			mesh = _lathe(out)
			extra = [[_lathe([Vector2(0, h), Vector2(r * 0.42, h), Vector2(r * 0.42, h - 0.16), Vector2(0, h - 0.16)]), Color(0.72, 0.20, 0.18)],
				[_lathe([Vector2(r * 1.015, -h * 0.12), Vector2(r * 1.015, -h * 0.72)]), Color(0.90, 0.88, 0.82)]]
			var low := CylinderShape3D.new(); low.radius = r; low.height = h * 1.1
			var neck := CylinderShape3D.new(); neck.radius = r * 0.42; neck.height = h * 0.9
			shapes = [[low, Vector3(0, -h * 0.45, 0)], [neck, Vector3(0, h * 0.55, 0)]]
	var shiny: bool = d.material in ["tin", "steel"]; var glass: bool = d.material == "glass"
	var look := WorldLook.paint(d.color, 0.08 if glass else (0.35 if shiny else 0.85), 0.6 if shiny else 0.0, glass)
	var pm := PhysicsMaterial.new(); pm.friction = m.friction; pm.bounce = m.bounce
	_cache[kind] = {"extra": extra, "mesh": mesh, "look": look, "shapes": shapes, "surface": pm}
	return _cache[kind]

## Several boxes in one mesh: [[size, middle], ...]
static func _boxes(list: Array) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Array in list: var m := BoxMesh.new(); m.size = b[0]; st.append_from(m, 0, Transform3D(Basis.IDENTITY, b[1]))
	return st.commit()

static func _wheels(w: float, l: float, r: float) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var m := CylinderMesh.new(); m.top_radius = r; m.bottom_radius = r; m.height = 0.16; m.radial_segments = 16; m.rings = 0
	for x: float in [-1.0, 1.0]: for z: float in [-0.31, 0.31]: st.append_from(m, 0, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(x * w * 0.46, -r * 1.38, z * l)))
	return st.commit()

static func _hull(pts: PackedVector3Array) -> ConvexPolygonShape3D:
	var c := ConvexPolygonShape3D.new(); c.points = pts; c.margin = 0.004; return c

## Spins an outline (radius, height) around the Y axis. Points run from the top, down the outside. Gentle bends come out smooth, sharp ones stay sharp.
static func _lathe(line: Array) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 28; var group := 0
	for k in line.size() - 1:
		var a: Vector2 = line[k]; var b: Vector2 = line[k + 1]
		if k > 0 and absf((a - (line[k - 1] as Vector2)).angle_to(b - a)) > 0.6: group += 1
		st.set_smooth_group(group)
		for i in n:
			var u := TAU * i / n; var v := TAU * ((i + 1) % n) / n
			var q := [Vector3(cos(u) * a.x, a.y, sin(u) * a.x), Vector3(cos(v) * a.x, a.y, sin(v) * a.x), Vector3(cos(v) * b.x, b.y, sin(v) * b.x), Vector3(cos(u) * b.x, b.y, sin(u) * b.x)]
			for t: Array in [[0, 2, 1], [0, 3, 2]]:   # clockwise seen from outside
				if (q[t[0]] as Vector3).is_equal_approx(q[t[1]]) or (q[t[1]] as Vector3).is_equal_approx(q[t[2]]) or (q[t[0]] as Vector3).is_equal_approx(q[t[2]]): continue
				for j: int in t: st.add_vertex(q[j])
	st.generate_normals()
	return st.commit()
