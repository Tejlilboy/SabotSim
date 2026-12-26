class_name Catalog
extends RefCounted
## Everything in the spawn menu. One line in GROUPS plus a case in make() adds a thing. Loose objects come from Props.TABLE by themselves.

const GROUPS := {
	"Stacks": [["cup_pyramid", "Cup pyramid"], ["can_pyramid", "Can pyramid"], ["block_tower", "Block tower"], ["brick_wall", "Brick wall"], ["tile_wall", "Tile wall"], ["crate_stack", "Crates"], ["domino_row", "Dominoes"]],
	"Targets": [["plate", "Steel plate"], ["switch", "Red plate"], ["button", "Floor button"], ["swinging", "Swinging target"], ["moving", "Moving target"], ["board", "Bullseye"], ["tank_light", "Light tank"], ["tank_medium", "Battle tank"], ["tank_heavy", "Heavy tank"]],
	"Building": [["ramp", "Ramp"], ["big_ramp", "Big ramp"], ["stairs", "Stairs"], ["platform", "Platform"], ["block", "Block"], ["wall", "Wall"], ["table", "Table"], ["beam", "Beam"], ["arch", "Archway"], ["ice", "Ice"], ["bouncer", "Bounce pad"]],
	"Machines": [["fan", "Fan"], ["blower", "Floating ball"], ["door", "Door"], ["bridge", "Drawbridge"], ["trapdoor", "Trapdoor"], ["wrecker", "Wrecking ball"], ["seesaw", "Seesaw"]],
}
const WOOD := Color(0.70, 0.54, 0.35)

static func groups() -> Array: return ["Objects"] + GROUPS.keys()
## [[id, title], ...]
static func things(group: String) -> Array:
	return Props.TABLE.keys().map(func(k: String) -> Array: return [k, k.capitalize()]) if group == "Objects" else GROUPS[group]
static func group_of(id: String) -> String:
	for g: String in groups(): if things(g).any(func(t: Array) -> bool: return t[0] == id): return g
	return ""
static func title(id: String) -> String:
	for g: String in groups(): for t: Array in things(g): if t[0] == id: return t[1]
	return id

static func _plate(b: Built, m: Machine) -> void: b._machines.append(m); m.plate.struck.connect(b.struck)
static func _pyramid(b: Built, one: String, two: String, rows: int, gap: float) -> void:
	for row in rows: for i in rows - row: b._drop(one if (row + i) % 2 else two, Vector3((i - (rows - 1 - row) * 0.5) * gap, row * Props.height(one), 0))

static func make(id: String, b: Built) -> void:
	if Props.TABLE.has(id):
		b.single = true; var p := b._drop(id, Vector3.ZERO, false); if p.data.has("blast"): b.act = func() -> void: p.smash(p.global_position, Vector3.UP * 0.1)
		return
	match id:
		"cup_pyramid": _pyramid(b, "paper_cup", "red_cup", 4, 0.82)
		"can_pyramid": _pyramid(b, "empty_can", "empty_can", 4, 0.70)
		"block_tower":
			for row in 12: for i in 3: b.turned("foam_plank", Vector3((i - 1) * 0.51, row * 0.3, 0) if row % 2 else Vector3(0, row * 0.3, (i - 1) * 0.51), 90.0 if row % 2 else 0.0)
		"brick_wall": for row in 6: for i in 6 - row % 2: b._drop("foam_brick", Vector3((i - 2.5 + (row % 2) * 0.5) * 1.01, row * 0.5, 0))
		"tile_wall": for row in 3: for i in 5: b._drop("tile", Vector3((i - 2) * 1.02, row, 0))
		"crate_stack": for q: Array in [[-0.62, 0], [0.62, 0], [0, 1]]: b._drop("crate", Vector3(q[0], q[1] * 1.2, 0))
		"domino_row": for i in 14: b.turned("domino", Vector3(0, 0, (i - 6.5) * 0.56), 0.0)
		"plate": _plate(b, Machines.steel_plate(b, Vector3.ZERO))
		"switch": _plate(b, Machines.switch_plate(b, Vector3.ZERO))
		"moving": _plate(b, Machines.rail_target(b, Vector3.ZERO, 3.0, 2.2))
		"swinging": var m := Machines.swinging_target(b, Vector3.ZERO); b._machines.append(m); m.parts[0][0].struck.connect(b.struck)
		"button": var k := PushButton.new(); b.add_child(k); k.pressed.connect(b.struck); k.scale = Vector3(2, 1.4, 2)
		"tank_light", "tank_medium", "tank_heavy": var t := Tank.new(id.trim_prefix("tank_")); t.player = b.player; b.add_child(t); t.died.connect(func(_t: Tank) -> void: b.struck()); b.back = t.revive
		"board":
			var s := ScoreBoard.new(1.5); s.position = Vector3(0, 2.6, 0); b.add_child(s)
			for x: float in [-1.0, 1.0]: b._box(Vector3(0.18, 1.2, 0.18), Vector3(x, 0.6, -0.05), Zone.DARK)
			s.scored.connect(func(n: int, at: Vector3) -> void: b._pop("%d" % n, at + Vector3(0, 0.4, 0), Zone.RED if n >= 9 else Zone.PALE); b.struck())
		"ramp": b._ramp(5, 1.2, 6, Vector3.ZERO)
		"big_ramp": b._ramp(5, 2.4, 10, Vector3.ZERO)
		"stairs": for i in 6: b._box(Vector3(5, 0.2 * (i + 1), 1.0), Vector3(0, 0.1 * (i + 1), 2.5 - i))
		"platform": b._box(Vector3(5, 1.2, 5), Vector3(0, 0.6, 0))
		"block": b._box(Vector3(1.5, 1.5, 1.5), Vector3(0, 0.75, 0))
		"wall": b._box(Vector3(5, 3.5, 0.4), Vector3(0, 1.75, 0))
		"table": b._box(Vector3(5, 0.15, 1.6), Vector3(0, 1.225, 0), WOOD); for x: float in [-2.2, 2.2]: b._box(Vector3(0.2, 1.15, 1.4), Vector3(x, 0.575, 0), Zone.DARK)
		"beam": b._box(Vector3(0.8, 0.6, 6), Vector3(0, 0.3, 0), WOOD)
		"arch":
			for x: float in [-3.3, 3.3]: b._box(Vector3(0.6, 3.6, 0.8), Vector3(x, 1.8, 0))
			b._box(Vector3(7.2, 0.6, 0.8), Vector3(0, 3.9, 0), Zone.RED)
		"ice": b._box(Vector3(6, 0.06, 6), Vector3(0, 0.03, 0), Color(0.74, 0.82, 0.88)); b.get_child(-1).physics_material_override.friction = 0.012
		"bouncer": b._box(Vector3(2.4, 0.3, 2.4), Vector3(0, 0.15, 0), Color(0.22, 0.45, 0.60)); b.get_child(-1).physics_material_override.bounce = 0.9
		"fan": _fan(b)
		"blower": _blower(b)
		"door":
			for x: float in [-2.9, 2.9]: b._box(Vector3(0.3, 3.6, 0.4), Vector3(x, 1.8, 0), Zone.DARK)
			b._box(Vector3(6.1, 0.3, 0.4), Vector3(0, 3.75, 0), Zone.DARK)
			var f := Machines.flap(b, Vector3(-2.7, 0.05, 0), Vector3(3.5, 5.4, 0.14), Vector3(1.75, -2.7, 0), 0.0, 1.55, WOOD); f.base = Basis(Vector3.BACK, PI / 2); f.put_back(); _hinged(b, [f])
		"bridge":
			for x: float in [-2.9, 2.9]: b._box(Vector3(0.24, 4.0, 0.24), Vector3(x, 2.0, 0), Zone.DARK)
			_hinged(b, [Machines.flap(b, Vector3(0, 0.07, 0), Vector3(4.8, 0.14, 5.3), Vector3(0, 0, 2.65), -1.45, 0.0, WOOD)])
		"trapdoor":
			for x: float in [-1.75, 1.75]: for z: float in [-1.0, 1.0]: b._box(Vector3(0.24, 3.4, 0.24), Vector3(x, 1.7, z), Zone.DARK)
			_hinged(b, [-1.0, 1.0].map(func(x: float) -> Flap: return Machines.flap(b, Vector3(x * 1.6, 3.4, 0), Vector3(2.2, 0.1, 1.58), Vector3(0, 0, -0.8), 0.0, -1.5, WOOD, PI / 2 * x)))
		"wrecker": _wrecker(b)
		"seesaw": b._machines.append(Machines.seesaw(b, Vector3.ZERO))

## Swings one way, and back up when set off again.
static func _hinged(b: Built, flaps: Array) -> void:
	# never sweeps through Sabot
	var in_way := func() -> bool: var p := b.here(); return not b.ghost and absf(p.x) < 4.5 and absf(p.z) < 7.0 and absf(p.y) < 3.0
	b.back = func() -> void: for f: Flap in flaps: f.put_back()
	b.act = func() -> void:
		if flaps[0].done > 0.0:
			if in_way.call(): b._pop("Step back first", b.player.gait.pos + Vector3(0, 3, 0), Zone.RED)
			else: b.back.call()
		else: for f: Flap in flaps: f.set_off()
		b.wake_near()
	for f: Flap in flaps: f.blocked = func() -> bool: return f.done > 0.1 and f.done < 0.98 and in_way.call()

static func _fan(b: Built) -> void:
	var f := Fan.new(); f.position = Vector3(0, 2.0, 0); f.on = true; b.add_child(f); b._box(Vector3(0.24, 1.8, 0.24), Vector3(0, 0.9, 0.35), Zone.DARK); b._box(Vector3(2.2, 0.12, 1.4), Vector3(0, 0.06, 0.2), Zone.DARK)
	b.act = f.toggle; b.back = func() -> void: f.on = true

static func _blower(b: Built) -> void:
	var f := Fan.new(); f.position = Vector3(0, 0.5, 0); f.rotation.x = PI / 2; f.wind = 85.0; f.reach = 9.0; f.on = true; b.add_child(f)
	for x: float in [-1.75, 1.75]: b._box(Vector3(0.14, 0.62, 3.6), Vector3(x, 0.31, 0)); b._box(Vector3(3.6, 0.62, 0.14), Vector3(0, 0.31, x))
	b._box(Vector3(0.7, 0.74, 0.7), Vector3(0, 0.37, 0), Zone.DARK); b._drop("foam_ball", Vector3(0, 0.74, 0)); b.act = f.toggle; b.back = func() -> void: f.on = true

## Hangs pulled back. Goes when it is hit, or when something linked to it is.
static func _wrecker(b: Built) -> void:
	var m := Machines.wrecking_ball(b, Vector3.ZERO, PI / 2); var top := Transform3D(Basis.IDENTITY, Vector3(0, 5.85, 0)); b._machines.append(m)
	for p: Array in m.parts: p[1] = top * Transform3D(Basis(Vector3.RIGHT, 1.0)) * top.affine_inverse() * p[1]
	b.back = func() -> void:
		for p: Array in m.parts: p[0].freeze = true
		m.reset()
	b.act = func() -> void: for p: Array in m.parts: p[0].freeze = false; p[0].sleeping = false
	m.parts[-1][0].struck.connect(b.act); b.back.call()
