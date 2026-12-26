class_name CourseZone
extends Zone
## Obstacle course with a timer: out along the left side, back along the right.

const FAR := 15.0        # sideways distance between the two halves
const GATES := [          # points to pass in order
	["Start", Vector3(0, 0, -3)], ["Ramp", Vector3(0, 0, -12.5)], ["Stairs", Vector3(0, 0, -21.5)], ["Rubble", Vector3(0, 0, -31.5)],
	["Stepping stones", Vector3(0, 0, -41)], ["Turn", Vector3(0, 0, -51)], ["Turn", Vector3(FAR, 0, -52)], ["Tunnel", Vector3(FAR, 0, -43)],
	["Beams", Vector3(FAR, 0, -30)], ["Seesaw", Vector3(FAR, 0, -15)], ["Gaps", Vector3(FAR, 0, -1)], ["Finish", Vector3(FAR, 0, 8)]]
var running := false
var time := 0.0
var next := 0
var last := -1.0
var better := false
var seesaw: WalkSeesaw
var _arrow := MeshInstance3D.new()
var _t := 0.0

func build() -> void:
	_arch("START", Vector3(0, 0, -3), 0.0); _arch("FINISH", Vector3(FAR, 0, 8), PI)
	# ramp up, stairs down
	_ramp(5, 1.4, 7, Vector3(0, 0, -8.5)); _box(Vector3(5, 1.4, 3), Vector3(0, 0.7, -13.5))
	for i in 6: _box(Vector3(5, 1.2 - i * 0.2, 1.0), Vector3(0, 0.6 - i * 0.1, -15.5 - i))
	# rubble
	var rng := RandomNumberGenerator.new(); rng.seed = 21
	for i in 110:
		var s := Vector3(rng.randf_range(0.5, 1.5), rng.randf_range(0.1, 0.32), rng.randf_range(0.5, 1.5))
		_box(s, Vector3(rng.randf_range(-2.8, 2.8), s.y * 0.3, rng.randf_range(-31, -23)), STONE.lightened(rng.randf_range(-0.1, 0.15)), true, Vector3(rng.randf_range(-0.08, 0.08), rng.randf() * TAU, rng.randf_range(-0.08, 0.08)))
	# stepping stones
	_ramp(5, 0.6, 3, Vector3(0, 0, -34.5))
	for iz in 7:
		for ix in 5: _box(Vector3(0.8, 0.6, 1.0), Vector3(-2 + ix, 0.3, -36.6 - iz * 1.3))
	_ramp(5, 0.6, 3, Vector3(0, 0, -46.4), true)
	# low tunnel: he has to crouch
	for x: float in [-2.7, 2.7]: _box(Vector3(0.4, 2.5, 8), Vector3(FAR + x, 1.25, -43))
	_box(Vector3(5.8, 0.35, 8), Vector3(FAR, 2.325, -43), DARK)
	# two narrow beams, one for each side's feet
	_ramp(5, 0.6, 3, Vector3(FAR, 0, -35.5), true)
	for x: float in [-1.5, 1.5]: _box(Vector3(0.8, 0.6, 8), Vector3(FAR + x, 0.3, -30), Color(0.70, 0.54, 0.35))
	_ramp(5, 0.6, 3, Vector3(FAR, 0, -24.5))
	# seesaw
	seesaw = WalkSeesaw.new(); seesaw.zone = self; seesaw.position = Vector3(FAR, WalkSeesaw.PIVOT, -15); add_child(seesaw)
	for x: float in [-2.6, 2.6]: _box(Vector3(0.2, 0.9, 0.6), Vector3(FAR + x, 0.45, -15), DARK)
	_reset_seesaw()
	# deck with gaps
	_ramp(5, 0.6, 3, Vector3(FAR, 0, -7), true)
	for i in 4: _box(Vector3(5, 0.6, 1.8), Vector3(FAR, 0.3, -4.6 + i * 2.2))
	_ramp(5, 0.6, 2.6, Vector3(FAR, 0, 4.2))
	for g: Array in GATES:
		if g[0] in ["Start", "Turn", "Finish"]: continue
		_sign(g[0], g[1] + Vector3(-4.2 if g[1].x == 0.0 else 4.2, 2.4, 0), 0.9, 0.0 if g[1].x == 0.0 else PI)
	# arrow over the next gate
	var c := CylinderMesh.new(); c.top_radius = 0.45; c.bottom_radius = 0.0; c.height = 0.9; _arrow.mesh = c; _arrow.material_override = Machines._look(RED); _arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_arrow)

func _arch(text: String, at: Vector3, turned: float) -> void:
	for x: float in [-3.4, 3.4]: _box(Vector3(0.3, 4.6, 0.3), at + Vector3(x, 2.3, 0), DARK)
	_box(Vector3(7.1, 0.9, 0.3), at + Vector3(0, 4.6, 0), RED)
	_sign(text, at + Basis(Vector3.UP, turned) * Vector3(0, 4.6, 0.17), 1.0, turned)
	for i in 14: _box(Vector3(0.45, 0.02, 0.45), at + Vector3(-3.0 + i * 0.46, 0.01, 0.23 if i % 2 else -0.23), PALE if i % 2 else DARK)

func _reset_seesaw() -> void: seesaw.angle = -0.115; seesaw._speed = 0.0; seesaw.rotation.x = -0.115

func zone_tick(dt: float) -> void:
	_t += dt
	if running: time += dt
	var g: Vector3 = GATES[next][1]
	_arrow.position = g + Vector3(0, 5.6 + sin(_t * 3.0) * 0.15 if next in [0, GATES.size() - 1] else 4.0 + sin(_t * 3.0) * 0.15, 0)
	var p := here()
	# leaving the course or walking back behind the start line gives up
	if running and next == 1 and p.z > -1.0: running = false; next = 0; return
	if absf(p.x - g.x) > 3.2 or absf(p.z - g.z) > 0.6: return
	if next == 0: running = true; time = 0.0; better = false; _reset_seesaw()
	next += 1
	if next >= GATES.size():
		running = false; next = 0; last = time; news = NEWS
		better = Scores.offer("course_" + player.feel, time, true)
		_pop(clock(time), player.gait.pos + Vector3(0, 3.4, 0), RED if better else PALE)

static func clock(s: float) -> String: return "%d:%04.1f" % [int(s / 60), fmod(s, 60.0)]

func status() -> String:
	var b := Scores.best("course_" + player.feel)
	var tail := "    best (%s): %s" % [player.feel, clock(b)] if b > 0 else ""
	if running: return "%s    next: %s%s" % [clock(time), GATES[next][0], tail]
	if news > 0.0: return "Finished in %s%s%s" % [clock(last), ", new best!" if better else "", tail]
	return "Walk through START to begin" + tail

func left() -> void: last = -1.0; news = 0.0; running = false; next = 0
func reset_zone() -> void: reset_objects(); running = false; next = 0; time = 0.0; last = -1.0; news = 0.0; _reset_seesaw()

func action() -> Dictionary:
	if running or last > 0: return {"text": "Back to the start", "call": func() -> void: reset_zone(); player.place(global_position, global_rotation.y)}
	return {}
