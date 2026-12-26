class_name KnockdownZone
extends Zone
## Knockdown yard: stacks of everything. Walk up to one and press A to rebuild it.

var stacks := []       # {"name", "at", "bodies", "machine"}
var _now := {}
var _down := 0
var _wait := 0.0

func build() -> void:
	_stack("Cup pyramid", Vector3(-5, 0, -12), func(o: Vector3) -> void: _table(o, 5, 1.2); _pyramid("paper_cup", "red_cup", 4, o + Vector3(0, 1.2, 0), 0.82, 0.95))
	_stack("Can pyramid", Vector3(5, 0, -12), func(o: Vector3) -> void: _table(o, 4.5, 1.0); _pyramid("empty_can", "empty_can", 4, o + Vector3(0, 1.0, 0), 0.70, 1.2))
	_stack("Bottles", Vector3(-13, 0, -11), func(o: Vector3) -> void:
		_table(o, 6, 1.4)
		for i in 6: _drop("bottle", o + Vector3(-2.25 + i * 0.9, 1.4, 0)))
	_stack("Block tower", Vector3(13, 0, -11), func(o: Vector3) -> void:
		for row in 14:
			for i in 3: _turned("foam_plank", o + (Vector3((i - 1) * 0.51, row * 0.3, 0) if row % 2 else Vector3(0, row * 0.3, (i - 1) * 0.51)), PI / 2 if row % 2 else 0.0))
	_stack("Giant pyramid", Vector3(0, 0, -23), func(o: Vector3) -> void: _pyramid("red_cup", "paper_cup", 7, o, 0.82, 0.95))
	_stack("Brick wall", Vector3(14, 0, -24), func(o: Vector3) -> void:
		for row in 9:
			for i in 8 - row % 2: _drop("foam_brick", o + Vector3((i - 3.5 + (row % 2) * 0.5) * 1.01, row * 0.5, 0)))
	_stack("Tile wall", Vector3(-14, 0, -24), func(o: Vector3) -> void:
		for row in 4:
			for i in 6: _drop("tile", o + Vector3((i - 2.5) * 1.02, row, 0)))
	_stack("Wrecking ball", Vector3(25, 0, -16), func(o: Vector3) -> void:
		stacks[-1].machine = Machines.wrecking_ball(self, o + Vector3(0, 0, 2.2)); _machines.append(stacks[-1].machine)
		for row in 7:
			for i in 2: _drop("foam_brick", o + Vector3((i - 0.5) * 1.02, row * 0.5, 0)))
	_stack("Crates", Vector3(-24, 0, -15), func(o: Vector3) -> void:
		for q: Array in [[-1.25, 0], [0, 0], [1.25, 0], [-0.62, 1], [0.62, 1], [0, 2]]: _drop("crate", o + Vector3(q[0], q[1] * 1.2, 0)))
	_stack("Dominoes", Vector3(-24, 0, -4), func(o: Vector3) -> void:   # a spiral you can walk up to
		var t := 0.0
		while t < 11.0:
			var r := 1.2 + t * 0.32
			_turned("domino", o + Vector3(cos(t), 0, sin(t)) * r, -t); t += 0.52 / r)
	_stack("Seesaw", Vector3(24, 0, -4), func(o: Vector3) -> void:
		stacks[-1].machine = Machines.seesaw(self, o, PI / 2); _machines.append(stacks[-1].machine)
		_drop("steel_ball", o + Vector3(3.6, 0, 1.6)); _drop("foam_ball", o + Vector3(-3.6, 0, 1.6)))

func _stack(title: String, at: Vector3, make: Callable) -> void:
	var from := _loose.size()
	stacks.append({"name": title, "at": at, "bodies": [], "machine": null})
	make.call(at)
	for i in range(from, _loose.size()): stacks[-1].bodies.append(_loose[i][0])

func _table(at: Vector3, w: float, h: float) -> void: _box(Vector3(w, h, 1.4), at + Vector3(0, h / 2, 0))

func _pyramid(a: String, b: String, rows: int, at: Vector3, gap: float, h: float) -> void:
	for row in rows:
		for i in rows - row: _drop(a if (row + i) % 2 else b, at + Vector3((i - (rows - 1 - row) * 0.5) * gap, row * h, 0))

func _turned(kind: String, at: Vector3, angle: float) -> void:
	var b := _drop(kind, at); b.rotation.y = angle; b.home = b.global_transform; _loose[-1][1] = b.transform

static func moved(b: PropBody) -> bool:
	return b.broken or b.global_position.distance_to(b.home.origin) > 0.3 or b.global_basis.y.dot(b.home.basis.y) < 0.7

func zone_tick(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0: return
	_wait = 0.25; _down = 0; _now = {}
	var near := 17.0
	for s: Dictionary in stacks:
		var n := 0
		for b: PropBody in s.bodies: if moved(b): n += 1
		_down += n
		var d := here().distance_to(s.at)
		# the one he is facing wins over one behind him
		d *= 1.0 if (-player.gait.body_transform().basis.z).dot((to_global(s.at) - player.gait.pos).normalized()) > 0.5 else 2.0
		if (n > 0 or s.machine) and d < near: near = d; _now = s

func status() -> String: return "Knocked down: %d of %d" % [_down, _loose.size()]

func action() -> Dictionary:
	if _now.is_empty(): return {}
	return {"text": "Rebuild: " + _now.name, "call": rebuild.bind(_now)}

## Puts one stack back. Refused while he stands in it.
func rebuild(s: Dictionary) -> bool:
	for b: PropBody in s.bodies:
		var d := b.home.origin - player.gait.pos
		if Vector2(d.x, d.z).length() < 2.6: _pop("Step back first", player.gait.pos + Vector3(0, 3, 0), RED); return false
	Debris.clear_near(s.bodies.map(func(b: PropBody) -> Vector3: return b.home.origin), 1.6)
	for b: PropBody in s.bodies: b.put_back(); _to_rest.append(b)
	_rest_ticks = 0
	if s.machine: s.machine.reset()
	_wait = 0.0
	return true
