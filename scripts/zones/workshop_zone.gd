class_name WorkshopZone
extends Zone
## Workshop for the gripper arm: sorting bench, stacking bench, and a crane worked with levers.

const DOCKS := [["Sorting", -10.0], ["Stacking", 0.0], ["Crane", 10.0]]     # name, x. Sabot parks here, facing -Z
const DOCK_Z := -5.0
const BINS := {"red_cube": -0.55, "white_cube": 0.55}
var crane := Crane.new()
var bodies := {"Sorting": [], "Stacking": [], "Crane": []}
var sorted := 0
var tower := 0
var loaded := 0
var _wait := 0.0

func build() -> void:
	for d: Array in DOCKS:
		var o := Vector3(d[1], 0, DOCK_Z)
		_sign(d[0], o + Vector3(0, 3.4, -4.2), 1.1)
		for x: float in [-2.1, 2.1]: _box(Vector3(0.08, 0.02, 4.6), o + Vector3(x, 0.01, 0), RED)
		_sign("Park here", o + Vector3(0, 0.03, 3.0), 0.7).rotation = Vector3(-PI / 2, 0, 0)
	# sorting: cubes in front, two open bins behind them
	var s := Vector3(-10, 0, DOCK_Z)
	# everything lies between his front legs: further out his own knees are in the way of the arm
	_box(Vector3(1.4, 0.12, 0.8), s + Vector3(0, 0.06, -1.6), DARK)
	for i in 6: _keep("Sorting", "red_cube" if i % 2 else "white_cube", s + _row(i))
	for k: String in BINS:
		var c := s + Vector3(BINS[k], 0, -2.35); var color := RED if k == "red_cube" else PALE
		_box(Vector3(0.9, 0.06, 0.66), c + Vector3(0, 0.03, 0), color)
		for x: float in [-0.44, 0.44]: _box(Vector3(0.05, 0.30, 0.66), c + Vector3(x, 0.15, 0), color)
		for z: float in [-0.32, 0.32]: _box(Vector3(0.9, 0.30, 0.05), c + Vector3(0, 0.15, z), color)
	# stacking: small cups and cubes in a row, a round spot to build on
	var t := Vector3(0, 0, DOCK_Z)
	_box(Vector3(1.4, 0.12, 0.8), t + Vector3(0, 0.06, -1.6), DARK)
	for i in 6: _keep("Stacking", "small_cup" if i % 2 else "red_cube", t + _row(i))
	_box(Vector3(1.0, 0.12, 0.6), t + Vector3(0, 0.06, -2.35), PALE)
	# crane: two levers and a button on a small desk, the crane behind it
	var c := Vector3(10, 0, DOCK_Z)
	_box(Vector3(2.0, 0.4, 0.5), c + Vector3(0, 0.2, -1.95), DARK)
	for l: Array in [["side", -0.6, "Left, right"], ["lift", 0.05, "Up, down"]]:
		var v := Lever.new(); v.position = c + Vector3(l[1], 0.4, -1.95); add_child(v); crane.set(l[0], v)
		_sign(l[2], c + Vector3(l[1], 0.2, -1.69), 0.16)
	var b := PushButton.new(); b.position = c + Vector3(0.7, 0.4, -1.95); add_child(b); b.pressed.connect(crane.toggle); _sign("Magnet", c + Vector3(0.7, 0.2, -1.69), 0.16)
	crane.position = c + Vector3(0, 0, -6.0); add_child(crane)
	for i in 3: _keep("Crane", "steel_crate", crane.position + Vector3(-3.0 + i * 1.15, 0, 0))
	_box(Vector3(2.9, 0.5, 1.8), crane.position + Vector3(2.4, 0.25, 0), RED); _sign("Load here", crane.position + Vector3(2.4, 0.25, 0.92), 0.4)

## Six places in two rows.
static func _row(i: int) -> Vector3: return Vector3((i % 3 - 1) * 0.46, 0.12, -1.4 - 0.4 * (i / 3))

func _keep(bench: String, kind: String, at: Vector3) -> void: bodies[bench].append(_drop(kind, at))

## The bench he stands at, or nothing.
func bench() -> int:
	var p := here()
	for i in DOCKS.size(): if absf(p.x - DOCKS[i][1]) < 3.5 and absf(p.z - DOCK_Z) < 4.0: return i
	return -1

func zone_tick(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0: return
	_wait = 0.25; sorted = 0; loaded = 0
	for b: PropBody in bodies.Sorting:
		var p := to_local(b.global_position)
		if not _held(b) and p.y < 0.6 and absf(p.x + 10.0 - BINS[b.kind]) < 0.44 and absf(p.z - DOCK_Z + 2.35) < 0.32: sorted += 1
	for b: PropBody in bodies.Crane:
		var p := crane.to_local(b.global_position)
		if not _held(b) and p.y > 0.6 and absf(p.x - 2.4) < 1.45 and absf(p.z) < 0.9: loaded += 1
	# tower height: follow what lies on what, from the round spot upward
	tower = 0; var level := []
	for b: PropBody in bodies.Stacking:
		var p := to_local(b.global_position)
		if not _held(b) and absf(p.x) < 0.5 and absf(p.z - DOCK_Z + 2.35) < 0.35 and b.linear_velocity.length() < 0.5: level.append(p.y - Props.height(b.kind) / 2)
	level.sort(); var last := -1.0
	for y: float in level: if y > last + 0.15: tower += 1; last = y
	if tower > 1: Scores.offer("tower", tower)

func _held(b: PropBody) -> bool: return (player.arm.held and player.arm.held.body == b) or (crane.held and crane.held.body == b)

func status() -> String:
	match bench():
		0: return "Sorted: %d of 6" % sorted + ("    All done!" if sorted == 6 else "")
		1: return "Tower: %d high" % tower + ("    best: %d" % int(Scores.best("tower")) if Scores.best("tower") > 0 else "")
		2: return "Loaded: %d of 3    Magnet %s" % [loaded, "on" if crane.on else "off"] + ("    All done!" if loaded == 3 else "")
	return "Walk between the red lines of a bench, then press LB" if player.arm_fitted else "The benches need the gripper arm"

func action() -> Dictionary:
	if player.mode == SabotPlayer.Mode.WALK and not player.arm_fitted: return {"text": "Fit the gripper arm", "call": player.set_tool.bind(true)}
	var i := bench(); var back := {"text": "Fit the howitzer", "call": player.set_tool.bind(false)}
	if i < 0: return back if player.mode == SabotPlayer.Mode.WALK else {}
	var o := to_global(Vector3(DOCKS[i][1], 0, DOCK_Z))
	if player.mode == SabotPlayer.Mode.WALK:
		if player.gait.pos.distance_to(o) > 0.35 or absf(wrapf(player.gait.yaw, -PI, PI)) > 0.08: return {"text": "Line up with the bench", "call": player.place.bind(o, 0.0)}
		return back
	return {"text": "Put this bench back", "call": reset_bench.bind(DOCKS[i][0])}

func reset_bench(n: String) -> void:
	player.arm.drop()
	if n == "Crane": crane.reset()
	for b: PropBody in bodies[n]: b.put_back(); _to_rest.append(b)
	_rest_ticks = 0

func reset_zone() -> void: player.arm.drop(); crane.reset(); reset_objects()
