class_name CityZone
extends Zone
## Mini city: two streets, broken houses with walls that shatter, cars, barrels that go off, and targets hidden in the ruins.

const FLOOR := 3.1
## middle, width, depth, floors, way the front faces (degrees, 0 = toward +Z)
const HOUSES := [
	[Vector3(-9, 0, -9), 6.0, 4.6, 2, 90], [Vector3(-16.5, 0, -11), 5.0, 4.6, 1, 0],
	[Vector3(9, 0, -9), 6.0, 4.6, 2, -90], [Vector3(16.5, 0, -11), 5.0, 4.6, 2, 0],
	[Vector3(-9, 0, -27), 7.0, 4.6, 2, 90], [Vector3(-17, 0, -25), 5.0, 4.6, 2, 0],
	[Vector3(9, 0, -27), 7.0, 4.6, 1, -90], [Vector3(17, 0, -25), 5.0, 4.6, 2, 0]]
var targets := []
var running := false
var time := 0.0
var last := -1.0
var better := false
var hits := 0
var _back := {}           # target -> seconds until it stands up again
var _rng := RandomNumberGenerator.new()

func build() -> void:
	_rng.seed = 11
	# streets: dark lanes with a dashed line, and low pavements he can step onto
	_flat(Vector2(6.4, 42), Vector3(0, 0, -22), DARK); _flat(Vector2(42, 6.0), Vector3(0, 0, -18), DARK)
	for i in 14: if absf(-3.0 - i * 3.0 + 18) > 3.5: _flat(Vector2(0.14, 1.4), Vector3(0, 0.01, -3.0 - i * 3.0), PALE)
	for i in 14: if absf(-19.5 + i * 3.0) > 3.5: _flat(Vector2(1.4, 0.14), Vector3(-19.5 + i * 3.0, 0.01, -18), PALE)
	for x: float in [-1.0, 1.0]:
		_box(Vector3(2.6, 0.12, 12.0), Vector3(x * 4.7, 0.06, -9)); _box(Vector3(2.6, 0.12, 18.0), Vector3(x * 4.7, 0.06, -30))
		_box(Vector3(14, 0.12, 1.6), Vector3(x * 13, 0.06, -14.2)); _box(Vector3(14, 0.12, 1.6), Vector3(x * 13, 0.06, -21.8))
	for h: Array in HOUSES: _house(h[0], h[1], h[2], h[3], h[4])
	_gate(Vector3(0, 0, -38))
	# parked and crashed cars
	for c: Array in [["red_car", -2.2, -6.5, 4], ["white_car", 2.3, -12.0, 183], ["grey_car", -2.3, -25.5, -12], ["white_car", 1.4, -29.0, 60], ["red_car", 12.0, -16.9, 92], ["grey_car", -11.0, -19.2, -85], ["white_car", -17.0, -17.0, 90], ["grey_car", 17.5, -19.3, 265]]: _facing(c[0], Vector3(c[1], 0.02, c[2]), c[3])
	for q: Array in [[-3.0, -14.2], [3.0, -14.2], [-3.0, -21.8], [3.0, -21.8]]: _lamp_post(Vector3(q[0] * 1.27, 0.12, q[1]))
	for q: Array in [[-0.9, -10.0], [0.0, -10.2], [0.9, -10.0], [6.0, -16.0], [6.0, -17.2], [6.0, -18.4]]: _drop("cone", Vector3(q[0], 0.02, q[1]))
	for q: Array in [[-6.4, -17.0], [-7.3, -17.2], [-6.8, -16.2], [4.4, -24.0], [4.5, -25.1], [13.6, -21.7], [-4.6, -12.3]]: _drop("fuel_barrel", Vector3(q[0], 0.12 if absf(q[1] + 18) > 3.0 else 0.02, q[1]))
	for q: Array in [[4.6, -7.0, 0], [4.7, -8.3, 0], [4.65, -7.65, 1], [-4.6, -30.5, 0], [-4.7, -31.8, 0], [-4.65, -31.1, 1], [-13.0, -21.8, 0]]: _drop("crate", Vector3(q[0], 0.12 + q[2] * 1.206, q[1]))
	for q: Array in [[4.4, -30.0], [5.3, -30.3]]: _drop("carton", Vector3(q[0], 0.12, q[1] * 1.0 + (q[0] - 4.4) * -1.6))
	# rubble he can climb over
	for i in 46:
		var side := -1.0 if i % 2 else 1.0; var s := Vector3(_rng.randf_range(0.4, 1.3), _rng.randf_range(0.1, 0.3), _rng.randf_range(0.4, 1.3))
		_box(s, Vector3(side * _rng.randf_range(0.2, 2.9), s.y * 0.3, _rng.randf_range(-36.0, -32.5)), STONE.lightened(_rng.randf_range(-0.1, 0.15)), true, Vector3(_rng.randf_range(-0.08, 0.08), _rng.randf() * TAU, _rng.randf_range(-0.08, 0.08)))
	# targets out in the open but behind cover
	for t: Array in [[-13.4, -24.0, 0.0, 0], [0.0, -42.5, 0.0, 0], [13.0, -12.5, 0.0, -30]]: _target(Transform3D(Basis(Vector3.UP, deg_to_rad(t[3])), Vector3(t[0], t[2], t[1])))
	_box(Vector3(50, 5, 0.6), Vector3(0, 2.5, -47), DARK)

func _flat(size: Vector2, at: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(size.x, 0.02, size.y); m.mesh = b; m.position = at + Vector3(0, 0.002 if size.x < size.y else 0.004, 0); m.material_override = WorldLook.paint(color); add_child(m); m.set_meta("still", true)

func _facing(kind: String, at: Vector3, deg: float) -> void:
	var b := _drop(kind, at); b.rotation.y = deg_to_rad(deg); b.home = b.global_transform; _loose[-1][1] = b.transform

## Box in a turned frame.
func _part(f: Transform3D, size: Vector3, at: Vector3, color := STONE) -> void:
	var m := BoxMesh.new(); m.size = size; var s := BoxShape3D.new(); s.size = size; _solid(m, s, f * Transform3D(Basis.IDENTITY, at), color)

func _house(at: Vector3, w: float, d: float, floors: int, deg: float) -> void:
	var f := Transform3D(Basis(Vector3.UP, deg_to_rad(deg)), at); var shade := STONE.lightened(_rng.randf_range(0.0, 0.22)); var bays := int(w - 0.8)
	for n in floors:
		var y := n * FLOOR; var top := n == floors - 1
		for x: float in [-1.0, 1.0]:
			_part(f, Vector3(0.34, FLOOR - 0.1, 0.34), Vector3(x * (w / 2 - 0.17), y + (FLOOR - 0.1) / 2, d / 2 - 0.17), shade)
			# side walls: jagged where the top floor is broken
			for i in 4:
				var share: float = [1.0, 0.86, 0.55, 0.72][absi(i + n + int(at.x)) % 4] if top and i > 0 else 1.0
				var h := (FLOOR - 0.1) * share
				_part(f, Vector3(0.24, h, (d - 0.4) / 4), Vector3(x * (w / 2 - 0.12), y + h / 2, -d / 2 + (i + 0.5) * (d - 0.4) / 4), shade)
		# back wall with a window
		_part(f, Vector3(w - 0.5, 1.0, 0.24), Vector3(0, y + 0.5, -d / 2 + 0.12), shade); _part(f, Vector3(w - 0.5, 0.6, 0.24), Vector3(0, y + FLOOR - 0.4, -d / 2 + 0.12), shade)
		for x: float in [-1.0, 1.0]: _part(f, Vector3((w - 2.1) / 2, 1.4, 0.24), Vector3(x * (w + 1.1) / 4, y + 1.7, -d / 2 + 0.12), shade)
		# the slab above. The highest one is half gone
		if not top: _part(f, Vector3(w, 0.1, d), Vector3(0, y + FLOOR - 0.05, 0), DARK)
		else: _part(f, Vector3(w, 0.1, d * 0.42), Vector3(0, y + FLOOR - 0.05, -d * 0.29), DARK)
		# front: plaster panels that shatter, with a gap for a door or window
		var gap := _rng.randi_range(0, bays - 1); var high := 3 if n == 0 else 2
		for i in bays:
			if i == gap: continue
			for k in (high if _rng.randf() < 0.65 else high - 1):
				var b := _drop("tile", Vector3.ZERO); b.transform = f * Transform3D(Basis.IDENTITY, Vector3((i - (bays - 1) / 2.0) * 1.02, y + 0.503 + k * 1.0, d / 2 - 0.17)); b.home = b.global_transform; _loose[-1][1] = b.transform
		if n == 1 or floors == 1: _target(f * Transform3D(Basis.IDENTITY, Vector3((gap - (bays - 1) / 2.0) * 1.02, y, 0.4)))

## Broken tower across the street with a way through that he fits under.
func _gate(at: Vector3) -> void:
	for x: float in [-1.0, 1.0]:
		_box(Vector3(2.6, 4.2, 3.0), at + Vector3(x * 4.6, 2.1, 0)); _box(Vector3(2.0, 2.0 + x * 0.7, 2.4), at + Vector3(x * 4.7, 5.7 + x * 0.35, 0), STONE.lightened(0.1))
	_box(Vector3(6.8, 0.7, 3.0), at + Vector3(0, 3.85, 0), DARK); _box(Vector3(2.2, 0.8, 0.5), at + Vector3(-1.2, 4.6, 0.8), STONE.lightened(0.1))

func _lamp_post(at: Vector3) -> void:
	_box(Vector3(0.14, 4.4, 0.14), at + Vector3(0, 2.2, 0), DARK); _box(Vector3(1.1, 0.1, 0.14), at + Vector3(-signf(at.x) * 0.5, 4.4, 0), DARK); _box(Vector3(0.4, 0.08, 0.2), at + Vector3(-signf(at.x) * 0.85, 4.32, 0), PALE)

func _target(at: Transform3D) -> void:
	var m := Machines.pop_up(self, at.origin, at.basis.get_euler().y); m.plate.raise(); targets.append(m); _machines.append(m)
	m.plate.struck.connect(_struck.bind(m))

func _struck(m: Machine) -> void:
	hits += 1; _pop("%d of %d" % [_fallen() + 1, targets.size()] if running else "+1", m.global_position + Vector3(0, 2.2, 0), RED)
	if not running: _back[m] = 8.0

## Targets that have been hit and are down.
func _fallen() -> int: return targets.filter(func(m: Machine) -> bool: return m.plate.knocked).size()

func zone_tick(dt: float) -> void:
	for m: Machine in _back.keys():
		_back[m] -= dt
		if _back[m] <= 0.0: m.plate.raise(); _back.erase(m)
	if not running: return
	time += dt
	if _fallen() == targets.size():
		running = false; last = time; news = NEWS; better = Scores.offer("city_sweep", time, true)
		for m: Machine in targets: _back[m] = 6.0

func status() -> String:
	var b := Scores.best("city_sweep"); var tail := "    best: " + CourseZone.clock(b) if b > 0 else ""
	if running: return "Sweep: %d of %d    %s%s" % [_fallen(), targets.size(), CourseZone.clock(time), tail]
	if news > 0.0: return "City cleared in %s%s%s" % [CourseZone.clock(last), ", new best!" if better else "", tail]
	return "Targets hit: %d    red barrels go off when shot%s" % [hits, tail]

func action() -> Dictionary:
	if running: return {"text": "Stop the sweep", "call": func() -> void: running = false; _raise()}
	if player.mode != SabotPlayer.Mode.WALK or player.arm_fitted: return {}
	return {"text": "City sweep: hit all %d targets" % targets.size(), "call": start_run}

func _raise() -> void:
	_back.clear()
	for m: Machine in targets: m.plate.raise()

## The city is put back first, so every sweep starts the same.
func start_run() -> void: player.place(global_position, global_rotation.y); reset_zone(); time = 0.0; running = true

func left() -> void:
	news = 0.0; if running: running = false; _raise()
func reset_zone() -> void: reset_objects(); running = false; last = -1.0; news = 0.0; hits = 0; _raise()
