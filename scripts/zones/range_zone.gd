class_name RangeZone
extends Zone
## Firing range: scoring boards, plates, swinging, moving and pop-up targets, and a long lane out to 20 m.

const RUN := 45.0
var points := 0
var hits := 0
var last := ""
var run_left := 0.0
var run_hits := 0
var _pops := []
var _up: Machine
var _up_for := 0.0
var _gap := 0.0
var _result := ""

func build() -> void:
	_box(Vector3(40, 0.06, 0.25), Vector3(0, 0.0, -2.6), RED)
	# scoring boards at 1.5, 3 and 6 m
	for b: Array in [[-3.4, 15.0, 1.7], [1.8, 30.0, 2.3], [11.5, 60.0, 3.2]]:
		var s := ScoreBoard.new(b[2]); s.position = Vector3(b[0], b[2] * 1.1 + 0.9, -b[1]); add_child(s)
		for x: float in [-0.7, 0.7]: _box(Vector3(0.18, 1.4, 0.18), Vector3(b[0] + x * b[2], 0.7, -b[1] - 0.05), DARK)
		s.scored.connect(_scored.bind(b[1]))
		_sign("%.1f m" % (b[1] * 0.1), Vector3(b[0], b[2] * 2.2 + 1.35, -b[1]), 0.8 + b[1] * 0.012)
	# plate rack
	_box(Vector3(9.5, 1.0, 1.0), Vector3(-13, 0.5, -16)); _sign("Plates", Vector3(-13, 3.6, -16))
	for i in 5: _plate(Machines.steel_plate(self, Vector3(-16.6 + i * 1.8, 1.0, -16)), 5)
	# swinging
	_sign("Swinging", Vector3(-12.4, 5.2, -24))
	for i in 2:
		var m := Machines.swinging_target(self, Vector3(-14 + i * 3.2, 0, -24)); _machines.append(m)
		m.parts[0][0].struck.connect(_count.bind(5, m.parts[0][0]))
	# moving
	_sign("Moving", Vector3(13, 3.8, -20))
	_plate(Machines.rail_target(self, Vector3(13, 0, -15), 3.2, 2.2), 10); _plate(Machines.rail_target(self, Vector3(13, 0, -22), 4.0, 4.0), 15)
	# pop-ups, on both sides of the middle lane
	for p: Array in [[-7.5, -13], [-6.5, -27], [3.2, -12], [6.5, -26], [9.0, -34], [-9.5, -36], [0.0, -20]]:
		var m := Machines.pop_up(self, Vector3(p[0], 0, p[1])); _pops.append(m); _machines.append(m)
		m.plate.struck.connect(_pop_hit.bind(m))
	# long lane
	for d: int in [40, 80, 100, 150, 200]: _sign("%d m" % (d / 10), Vector3(17, 1.6 + d * 0.012, -d), 1.0 + d * 0.02)
	for d: int in [100, 150, 200]:
		_box(Vector3(5, 0.4, 1), Vector3(20.5, 0.2, -d)); _plate(Machines.steel_plate(self, Vector3(20.5, 0.4, -d)), d / 5)
	_box(Vector3(60, 9, 0.6), Vector3(0, 4.5, -225), DARK)
	# cans on a table, for something that falls over
	_box(Vector3(5, 0.8, 1.6), Vector3(-0.2, 0.4, -8.5))
	for i in 4: _drop("empty_can", Vector3(-1.7 + i * 1.05, 0.8, -8.5))

func _plate(m: Machine, worth: int) -> void:
	_machines.append(m); m.plate.struck.connect(_count.bind(worth, m.plate))

func _count(worth: int, what: Node3D) -> void:
	points += worth; hits += 1; last = "+%d" % worth
	_pop(last, what.global_position + Vector3(0, 1.8, 0))

func _scored(p: int, at: Vector3, dist: float) -> void:
	points += p; hits += 1; last = "%d at %.1f m" % [p, dist * 0.1]
	_pop("%d" % p, at + Vector3(0, 0.4, 0.4), RED if p >= 9 else PALE)

func _pop_hit(m: Machine) -> void:
	if run_left <= 0.0: _count(5, m.plate); return
	run_hits += 1; points += 10; _pop("%d" % run_hits, m.global_position + Vector3(0, 2.0, 0), RED); _up = null; _gap = 0.35

func start_run() -> void:
	run_left = RUN; run_hits = 0; _up = null; _gap = 1.5; _result = ""
	for m: Machine in _pops: m.plate.lower()

func zone_tick(dt: float) -> void:
	if _up:
		_up_for -= dt
		if _up_for <= 0.0: _up.plate.lower(); _up = null; _gap = 0.5
	else:
		_gap -= dt
		if _gap <= 0.0:
			_up = _pops[randi() % _pops.size()]; _up.plate.raise(); _up_for = 4.0 if run_left > 0.0 else 7.0; _gap = 1.0
	if run_left > 0.0:
		run_left -= dt
		if run_left <= 0.0:
			run_left = 0.0; var better := run_hits > 0 and Scores.offer("popup_run", run_hits)
			news = NEWS; _result = "Pop-up run: %d hits%s" % [run_hits, ", new best!" if better else ""]

func status() -> String:
	if run_left > 0.0: return "Pop-up run    %d hits    %.0f s left" % [run_hits, ceilf(run_left)]
	if news > 0.0: return _result + _best()
	return "Score %d%s" % [points, "    last: " + last if last else ""] + _best()

func _best() -> String: return "    best run: %d" % Scores.best("popup_run") if Scores.best("popup_run") > 0 else ""

func action() -> Dictionary:
	if run_left > 0.0: return {"text": "Stop the run", "call": func() -> void: run_left = 0.0; _result = "Run stopped"; news = 3.0}
	return {"text": "Pop-up run, 45 seconds", "call": start_run} if here().length() < 12.0 else {}

func left() -> void: run_left = 0.0; news = 0.0
func reset_zone() -> void:
	reset_objects(); points = 0; hits = 0; last = ""; run_left = 0.0; _result = ""; news = 0.0; _up = null; _gap = 1.0
