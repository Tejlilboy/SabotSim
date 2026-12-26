class_name ParkZone
extends Zone
## Machine park: hit a red-centered plate and something happens. The long chain sets off the wrecking ball by itself.

const BRIDGE := Vector3(14, 1.2, -20)      # hinge of the bridge, at the far deck
const SPAN := 5.3
var stations := []        # {"name", "at", "bodies", "used", "back"}
var bridge: Flap
var gate: Flap
var doors := []
var fan := Fan.new()
var blower := Fan.new()
var ball: Machine
var button := PushButton.new()
var marble: PropBody
var _now := {}
var _wait := 0.0

func build() -> void:
	_station("Trapdoor", Vector3(-7, 0, -11), _trapdoor)
	_station("Fan", Vector3(-15, 0, -9), _fan)
	_station("Ball in the air", Vector3(6, 0, -9), _blower)
	_station("Marble run", Vector3(0, 0, -22), _marbles)
	_station("Wrecking ball", Vector3(-14, 0, -26), _wrecker)
	_station("Drawbridge", Vector3(14, 0, -17), _drawbridge)
	_box(Vector3(46, 4, 0.6), Vector3(0, 2, -39), DARK)

func _station(title: String, at: Vector3, make: Callable) -> void:
	var from := _loose.size(); stations.append({"name": title, "at": at, "bodies": [], "used": false, "back": Callable()})
	make.call(at, stations[-1])
	for i in range(from, _loose.size()): stations[-1].bodies.append(_loose[i][0])

func _switch(at: Vector3, does: Callable, s: Dictionary) -> Machine:
	var m := Machines.switch_plate(self, at); _machines.append(m); m.plate.struck.connect(func() -> void: s.used = true; does.call()); return m

func _post(at: Vector3, h: float) -> void: _box(Vector3(0.24, h, 0.24), at + Vector3(0, h / 2, 0), DARK)

# two doors under a load of things, with a box to catch them
func _trapdoor(o: Vector3, s: Dictionary) -> void:
	for x: float in [-1.75, 1.75]: for z: float in [-1.0, 1.0]: _post(o + Vector3(x, 0, z), 3.4)
	for x: float in [-1.0, 1.0]: doors.append(Machines.flap(self, o + Vector3(x * 1.6, 3.4, 0), Vector3(2.2, 0.1, 1.58), Vector3(0, 0, -0.8), 0.0, -1.5, Color(0.70, 0.54, 0.35), PI / 2 * x))
	for x: float in [-1.7, 1.7]: _box(Vector3(0.12, 0.7, 2.6), o + Vector3(x, 0.35, 0), STONE)
	for z: float in [-1.3, 1.3]: _box(Vector3(3.5, 0.7, 0.12), o + Vector3(0, 0.35, z), STONE)
	for q: Array in [["crate", -0.75, 0, 0], ["crate", 0.75, 0, 0], ["bottle", -1.05, 1.206, -0.2], ["red_cup", 0.42, 1.206, 0.2], ["paper_cup", 1.1, 1.206, -0.35], ["bottle", -0.4, 1.206, 0.3]]: _drop(q[0], o + Vector3(q[1], 3.45 + q[2], q[3]))
	_sign("Trapdoor", o + Vector3(0, 7.0, -1.2), 0.9)
	_switch(o + Vector3(3.3, 0, 0.8), func() -> void: for d: Flap in doors: d.set_off(); _wake(s), s)
	s.back = func() -> void: for d: Flap in doors: d.put_back()

func _wake(s: Dictionary) -> void:
	for b: PropBody in s.bodies: b.sleeping = false; b.apply_central_impulse(Vector3.DOWN * b.mass * 0.05)

# blows a cup pyramid off its table
func _fan(o: Vector3, s: Dictionary) -> void:
	fan.position = o + Vector3(3.6, 2.6, -4.0); fan.rotation.y = PI / 2; add_child(fan); _post(fan.position * Vector3(1, 0, 1) + Vector3(0.3, 0, 0), 2.6)
	_box(Vector3(1.4, 1.2, 4.2), o + Vector3(-1.0, 0.6, -4.0))
	for row in 3: for i in 3 - row: _drop("paper_cup" if (row + i) % 2 else "red_cup", o + Vector3(-1.0, 1.2 + row * 0.95, -4.0 + (i - (2 - row) * 0.5) * 0.82))
	_drop("foam_ball", o + Vector3(-1.0, 1.2, -5.7)); _sign("Fan", o + Vector3(1.4, 5.0, -4.0), 0.9)
	_switch(o + Vector3(2.2, 0, 0.2), fan.toggle, s); s.back = func() -> void: fan.on = false; fan.power = 0.0

# a ball that floats on a stream of air
func _blower(o: Vector3, s: Dictionary) -> void:
	blower.position = o + Vector3(0, 0.5, 0); blower.rotation.x = PI / 2; blower.wind = 85.0; blower.reach = 9.0; add_child(blower)
	for x: float in [-1.75, 1.75]: _box(Vector3(0.14, 0.62, 3.6), o + Vector3(x, 0.31, 0))
	for z: float in [-1.75, 1.75]: _box(Vector3(3.6, 0.62, 0.14), o + Vector3(0, 0.31, z))
	_box(Vector3(0.7, 0.74, 0.7), o + Vector3(0, 0.37, 0), DARK); _drop("foam_ball", o + Vector3(0, 0.74, 0))
	_sign("Ball in the air", o + Vector3(0, 6.4, -1.5), 0.9); _switch(o + Vector3(-3.0, 0, 0.8), blower.toggle, s)
	s.back = func() -> void: blower.on = false; blower.power = 0.0

# marble down three slopes, along the dominoes, onto a button that lets the wrecking ball go
func _marbles(o: Vector3, s: Dictionary) -> void:
	var tilt := 0.15
	for r: Array in [[-1.3, 5.0, -1.0], [1.3, 2.9, 1.0], [-1.3, 0.78, -1.0]]:    # middle x, height, which way it goes down (-1 = to the right)
		var f := Transform3D(Basis(Vector3.BACK, r[2] * tilt), o + Vector3(r[0], r[1], 0))
		_piece(f, Vector3(8.0, 0.14, 0.8), Vector3.ZERO, Color(0.70, 0.54, 0.35)); _piece(f, Vector3(8.0, 0.4, 0.08), Vector3(0, 0.2, -0.44), STONE); _piece(f, Vector3(8.0, 0.22, 0.08), Vector3(0, 0.1, 0.44), STONE)
	_box(Vector3(0.2, 6.4, 1.0), o + Vector3(-5.3, 3.2, 0), DARK); _box(Vector3(0.2, 4.4, 1.0), o + Vector3(5.3, 4.2, 0), DARK)      # end walls. The right one is open below, that is the way out
	for x: float in [-3.4, 3.4]: _post(o + Vector3(x, 0, -0.7), 6.0)
	marble = _drop("steel_ball", o + Vector3(-3.7, 5.437, 0))
	gate = Machines.flap(self, o + Vector3(-3.38, 6.39, 0), Vector3(0.7, 0.95, 0.08), Vector3(0, -0.475, 0), 0.0, 1.9, RED, -PI / 2)
	_switch(o + Vector3(-7.4, 0, 1.0), func() -> void: gate.set_off(); marble.sleeping = false; marble.apply_central_impulse(Vector3.RIGHT * marble.mass * 0.3), s)
	# from the lowest slope the marble runs into the dominoes, which walk around to the button
	var p := o + Vector3(5.5, 0, 0); var way := Vector3.RIGHT; var last := p
	for i in 17:
		var b := _drop("domino", p); b.rotation.y = atan2(-way.z, way.x) + PI / 2; b.home = b.global_transform; _loose[-1][1] = b.transform
		last = p; way = way.rotated(Vector3.UP, 0.0 if i < 1 or i > 14 else 0.224); p += way * 0.56
	button.position = last + way * 0.72; add_child(button); button.pressed.connect(func() -> void: if s.used: _pop("Chain complete!", button.global_position + Vector3(0, 2.6, 0), RED); _let_go())
	_sign("Marble run", o + Vector3(0, 7.2, 0), 0.9)
	s.back = func() -> void: gate.put_back()

func _piece(f: Transform3D, size: Vector3, at: Vector3, color: Color) -> void:
	var m := BoxMesh.new(); m.size = size; var c := BoxShape3D.new(); c.size = size; _solid(m, c, f * Transform3D(Basis.IDENTITY, at), color)

# the ball hangs pulled back until its plate is hit, or until the marble run lets it go
func _wrecker(o: Vector3, s: Dictionary) -> void:
	ball = Machines.wrecking_ball(self, o, PI / 2)
	var top := Vector3(0, 5.85, 0); var back := Transform3D(Basis(Vector3.RIGHT, 1.0), Vector3.ZERO)
	for p: Array in ball.parts: p[1] = Transform3D(Basis.IDENTITY, top) * back * Transform3D(Basis.IDENTITY, -top) * p[1]
	for row in 7: for i in 4: _facing("foam_brick", o + Vector3(-2.6, row * 0.503, (i - 1.5) * 1.02 + (row % 2) * 0.25), 90)
	_sign("Wrecking ball", o + Vector3(0, 7.6, 0), 0.9); _switch(o + Vector3(3.4, 0, 4.6), _let_go, s); s.back = _hold; _hold()

func _facing(kind: String, at: Vector3, deg: float) -> void:
	var b := _drop(kind, at); b.rotation.y = deg_to_rad(deg); b.home = b.global_transform; _loose[-1][1] = b.transform

func _hold() -> void:
	for p: Array in ball.parts: p[0].freeze = true
	ball.reset()
func _let_go() -> void:
	stations.filter(func(s: Dictionary) -> bool: return s.name == "Wrecking ball")[0].used = true
	for p: Array in ball.parts: p[0].freeze = false; p[0].sleeping = false

# he can only cross once the bridge is down
func _drawbridge(_o: Vector3, s: Dictionary) -> void:
	var x := BRIDGE.x; var h := BRIDGE.y
	_ramp(5, h, 6, Vector3(x, 0, -9)); _box(Vector3(5, h, 3), Vector3(x, h / 2, -13.5)); _box(Vector3(5, h, 4), Vector3(x, h / 2, -22)); _ramp(5, h, 6, Vector3(x, 0, -27), true)
	bridge = Machines.flap(self, BRIDGE + Vector3(0, -0.07, 0), Vector3(4.8, 0.14, SPAN), Vector3(0, 0, SPAN / 2), -1.45, 0.0, Color(0.70, 0.54, 0.35))
	bridge.blocked = func() -> bool: var p := here(); return bridge.done > 0.35 and bridge.done < 0.98 and absf(p.x - x) < 4.0 and p.z < -12.0 and p.z > -21.0
	for q: float in [-2.9, 2.9]: _post(Vector3(x + q, 0, -20), 4.4)
	_box(Vector3(5, 0.03, 0.2), Vector3(x, h + 0.01, -12.1), RED)
	_box(Vector3(1.4, 2.4, 1.0), Vector3(x + 4.6, 1.2, -21)); _switch(Vector3(x + 4.6, 2.4, -21), bridge.set_off, s)
	_sign("Drawbridge", Vector3(x, 6.6, -20), 0.9)
	s.back = func() -> void: bridge.put_back()

func zone_tick(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0: return
	_wait = 0.25; _now = {}; var near := 15.0
	for s: Dictionary in stations:
		if not s.used and s.bodies.any(KnockdownZone.moved): s.used = true
		var d := here().distance_to(s.at) * (1.0 if (-player.gait.body_transform().basis.z).dot((to_global(s.at) - player.gait.pos).normalized()) > 0.5 else 2.0)
		if s.used and d < near: near = d; _now = s

func status() -> String:
	if bridge.falling and bridge.blocked.call(): return "Step back behind the red line, the bridge is coming down"
	var n := stations.filter(func(s: Dictionary) -> bool: return s.used).size()
	return "Hit the red plates    machines set off: %d of %d" % [n, stations.size()] + ("    All of them!" if n == stations.size() else "")

func action() -> Dictionary: return {"text": "Set up again: " + _now.name, "call": again.bind(_now)} if _now else {}

func again(s: Dictionary) -> bool:
	var p := here()
	if s.name == "Drawbridge" and absf(p.x - BRIDGE.x) < 4.0 and p.z < -11.0 and p.z > -24.0 or s.bodies.any(func(b: PropBody) -> bool: var d := b.home.origin - player.gait.pos; return Vector2(d.x, d.z).length() < 2.6):
		_pop("Step back first", player.gait.pos + Vector3(0, 3, 0), RED); return false
	Debris.clear_near(s.bodies.map(func(b: PropBody) -> Vector3: return b.home.origin), 3.0)
	s.back.call()
	for b: PropBody in s.bodies: b.put_back(); _to_rest.append(b)
	_rest_ticks = 0; s.used = false; _wait = 0.0; return true

func reset_zone() -> void:
	reset_objects()
	for s: Dictionary in stations: s.back.call(); s.used = false
