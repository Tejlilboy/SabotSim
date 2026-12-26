class_name Builder
extends Node3D
## Build mode: place, move, turn, copy, delete and link things, and save the result as a layout.
## The world keeps running while he builds. Sabot stands still.

const SLOTS := 5
const MOST_LOOSE := 400
const MOST_THINGS := 300
static var folder := "user://layouts/"
static var keep := true         # tests turn this off, so his own layouts are left alone
var game: Sandbox
var active := false
var things := []                # every Built on the map
var group := 0
var pick := 0                   ## 0 is the empty hand, then the things of the group
var snap := true
var cursor := Vector3.ZERO
var heading := 0.0
var slot := 1
var linking: Built              ## waiting for the second thing of a link
var note := ""
var cam := Camera3D.new()
var _yaw := 0.0
var _tilt := 0.75
var _dist := 16.0
var _focus := Vector3.ZERO
var _ghost: Built
var _over: Built                # what the hand or the delete button would take
var _moving := {}               # taken from here: {"id", "at", "number", "links"}
var _next := 1
var _ring := MeshInstance3D.new()
var _wires := MeshInstance3D.new()
var _turn_wait := 0.0
var _note_for := 0.0
var _look := Vector2.ZERO
var _good := StandardMaterial3D.new()
var _bad := StandardMaterial3D.new()
var _lit := StandardMaterial3D.new()
var _panel: BuilderHud

func setup(g: Sandbox) -> void:
	game = g; process_mode = Node.PROCESS_MODE_PAUSABLE
	for m: Array in [[_good, Color(0.25, 0.85, 1.0, 0.30)], [_bad, Color(1.0, 0.15, 0.1, 0.45)], [_lit, Color(0.98, 0.72, 0.22, 0.35)]]: m[0].albedo_color = m[1]; m[0].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m[0].shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; cam.fov = 45.0; add_child(cam); WorldLook.add_ink(cam, 13)
	var t := TorusMesh.new(); t.inner_radius = 0.34; t.outer_radius = 0.42; t.rings = 32; t.ring_segments = 6; _ring.mesh = t
	for n: MeshInstance3D in [_ring, _wires]:
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.98, 0.72, 0.22); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.no_depth_test = true
		n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; n.hide(); add_child(n)
	_panel = BuilderHud.new(); _panel.builder = self; add_child(_panel)
	if keep: read_from(folder + "current.json")

# --- on and off -----------------------------------------------------------------------------------------------------
func start() -> void:
	if active: return
	var p := game.player; active = true
	if p.mode != SabotPlayer.Mode.WALK: p.toggle_mode()
	p.stick = Vector2.ZERO; p.turn = 0.0; p.tilt = 0.0; p.fire = false; p.spin = false; p.squeeze = 0.0
	p.set_process(false); p.set_process_unhandled_input(false); game.hud.hide(); p.inset_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_yaw = p.gait.yaw; heading = snappedf(_yaw, PI / 12); cursor = p.gait.pos + Basis(Vector3.UP, _yaw) * Vector3(0, 0, -7); _focus = cursor; _free = cursor
	cam.make_current(); _ring.show(); _wires.show(); _panel.show(); _remake(); _panel.grid.open()

func stop() -> void:
	if not active: return
	if _panel.grid.visible: _panel.grid.close()
	_put_down(); active = false; linking = null; _light(null)
	if _ghost: _ghost.queue_free(); _ghost = null
	var p := game.player; p.set_process(true); p.set_process_unhandled_input(true); game.hud.show(); p.inset_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	p.cam.make_current(); _ring.hide(); _wires.hide(); _panel.hide(); store("current")

# --- what is in the hand --------------------------------------------------------------------------------------------
func list() -> Array: return Catalog.things(Catalog.groups()[group])
func holding() -> String: return _moving.id if _moving else (list()[pick - 1][0] if pick > 0 else "")

func choose(d: int) -> void: _put_down(); pick = posmod(pick + d, list().size() + 1); _remake()
func choose_group(d: int) -> void: _put_down(); group = posmod(group + d, Catalog.groups().size()); pick = 1; _remake()

## Straight to one part, from the grid.
func hold(g: int, n: int) -> void: _put_down(); group = g; pick = n; _remake()

func _remake() -> void:
	if _ghost: _ghost.queue_free(); _ghost = null
	if holding() and active: _ghost = Built.new(); _ghost.player = game.player; _ghost.setup(holding(), _spot(), true); add_child(_ghost); _ghost.build(); _ghost.tint(_good)

func _spot() -> Transform3D: return Transform3D(Basis(Vector3.UP, heading), cursor)

## Lets go of a thing that was being moved: it returns to where it was.
func _put_down() -> void:
	if _moving: _add(_moving.id, _moving.at, _moving.number, _moving.links); _moving = {}

## Why it cannot be put here, or nothing.
func problem(id: String, at: Transform3D, box: AABB) -> String:
	var p := at.affine_inverse() * game.player.gait.pos; var near := Vector3(clampf(p.x, box.position.x, box.end.x), 0, clampf(p.z, box.position.z, box.end.z))
	if Vector2(p.x - near.x, p.z - near.z).length() < 2.4 and absf(p.y) < 5.0: return "Too close to Sabot"
	if _moving: return ""
	if things.size() >= MOST_THINGS: return "That is the most this can hold"
	if things.reduce(func(n: int, b: Built) -> int: return n + b._loose.size(), 0) >= MOST_LOOSE and (Props.TABLE.has(id) or id in Catalog.GROUPS.Stacks.map(func(t: Array) -> String: return t[0])): return "That is the most loose objects"
	return ""

func _add(id: String, at: Transform3D, number := 0, links := []) -> Built:
	var b := Built.new(); b.player = game.player; b.setup(id, at); b.number = number if number else _next; _next = maxi(_next, b.number) + 1; b.links = links.duplicate()
	add_child(b); b.build(); b.hit.connect(_set_off.bind(b)); things.append(b); return b

func _set_off(b: Built) -> void:
	for n: int in b.links:
		for t: Built in things: if t.number == n and t.act: t.act.call()

func by_number(n: int) -> Built:
	for t: Built in things: if t.number == n: return t
	return null

# --- buttons --------------------------------------------------------------------------------------------------------
## A: put it here, or take what is under the ring.
func use() -> void:
	if not holding():
		if _over: _take(_over)
		return
	var why := problem(holding(), _spot(), _ghost.box)
	if why: say(why); return
	if _moving: _add(_moving.id, _spot(), _moving.number, _moving.links); _moving = {}; _remake()
	else: _add(holding(), _spot())
	game.player._click.play()

func _take(b: Built) -> void:
	heading = b.global_rotation.y; _moving = {"id": b.id, "at": b.global_transform, "number": b.number, "links": b.links}
	_drop_thing(b); _remake()

func delete() -> void:
	if _moving: _moving = {}; _remake(); return
	if _over: say(Catalog.title(_over.id) + " removed"); _drop_thing(_over)

func _drop_thing(b: Built) -> void:
	if b == _over: _light(null)
	if b == linking: linking = null
	b.wake_near(); things.erase(b); b.queue_free()

## Takes a copy of the thing under the ring in the hand. Works on loose objects of the zones too.
func copy() -> void:
	var id := _over.id if _over else ""
	if not id:
		var near := 1.2
		for z: Zone in game.zones:
			for o: Array in z._loose:
				var d: float = o[0].global_position.distance_to(cursor)
				if d < near and not o[0].broken: near = d; id = o[0].kind
	if not id: say("Nothing here to copy"); return
	if _over: heading = _over.global_rotation.y
	_put_down(); group = Catalog.groups().find(Catalog.group_of(id)); pick = list().map(func(t: Array) -> String: return t[0]).find(id) + 1; _remake()

## First press: the thing that is hit. Second press: the thing that then moves. The same pair again takes the link away.
func link() -> void:
	if not _over: linking = null; say("Point at a target first"); return
	if not linking:
		if not _over.hit.has_connections() or not _is_trigger(_over.id): say("A link starts at a target or button"); return
		linking = _over; say("Now point at a machine and press again"); return
	if not _over.act: say(Catalog.title(_over.id) + " has nothing to set off")
	elif _over.number in linking.links: linking.links.erase(_over.number); say("Link removed")
	else: linking.links.append(_over.number); say("Hitting the %s now sets off the %s" % [Catalog.title(linking.id).to_lower(), Catalog.title(_over.id).to_lower()])
	linking = null

static func _is_trigger(id: String) -> bool: return Catalog.group_of(id) == "Targets"

func leave() -> void:
	if linking: linking = null; return
	if _moving: _put_down(); pick = 0; _remake(); return
	if pick > 0: pick = 0; _remake(); return
	stop()

func say(t: String) -> void: note = t; _note_for = 3.0

func _light(b: Built) -> void:
	if b == _over: return
	if is_instance_valid(_over): _over.tint(null)
	_over = b
	if b: b.tint(_lit)

func _unhandled_input(e: InputEvent) -> void:
	if not active: return
	if _panel.grid.visible: _panel.grid.input(e); return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: _look += Vector2(e.relative.x, e.relative.y) * 0.0035; return
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT: use()
			MOUSE_BUTTON_RIGHT: leave()
			MOUSE_BUTTON_WHEEL_UP: choose(-1)
			MOUSE_BUTTON_WHEEL_DOWN: choose(1)
		return
	if not e.is_pressed(): return
	if e is InputEventJoypadButton:
		match e.button_index:
			JOY_BUTTON_A: use()
			JOY_BUTTON_B: leave()
			JOY_BUTTON_X: delete()
			JOY_BUTTON_Y: copy()
			JOY_BUTTON_LEFT_SHOULDER: choose_group(-1)
			JOY_BUTTON_RIGHT_SHOULDER: choose_group(1)
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT: _panel.grid.open()
			JOY_BUTTON_LEFT_STICK: link()
			JOY_BUTTON_RIGHT_STICK: snap = not snap
	elif e is InputEventKey:
		match e.physical_keycode:
			KEY_LEFT: choose(-1)
			KEY_RIGHT: choose(1)
			KEY_TAB: if not e.echo: _panel.grid.open()
			KEY_X, KEY_DELETE: if not e.echo: delete()
			KEY_C: if not e.echo: copy()
			KEY_L: if not e.echo: link()
			KEY_G: if not e.echo: snap = not snap
			KEY_ENTER: if not e.echo: use()

func _process(real: float) -> void:
	if not active: return
	var dt := real / maxf(Engine.time_scale, 0.01)     # building does not slow down in slow motion
	if _panel.grid.visible: step(dt, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0); return
	var p := game.player
	var move := SabotGait.shape(Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))) + Vector2(p._keys(KEY_A, KEY_D), p._keys(KEY_S, KEY_W))
	var look := SabotGait.shape(Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)))
	var spin := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) + p._keys(KEY_E, KEY_Q)
	var zoom := float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP)) + p._keys(KEY_UP, KEY_DOWN)
	step(dt, move.limit_length(1.0), look, spin, zoom)

func step(dt: float, move: Vector2, look: Vector2, spin: float, zoom: float) -> void:
	_yaw -= look.x * 2.2 * dt + _look.x; _tilt = clampf(_tilt + look.y * 1.4 * dt + _look.y, 0.15, 1.5); _look = Vector2.ZERO
	_dist = clampf(_dist * exp(zoom * dt * 1.4), 5.0, 70.0)
	var go := Basis(Vector3.UP, _yaw) * Vector3(move.x, 0, -move.y) * _dist * 0.75 * dt
	if _free == Vector3.INF: _free = cursor
	_free = (_free + go).clamp(Vector3(-300, -10, -300), Vector3(300, 60, 300))
	_place_cursor()
	_turn_wait -= dt
	if absf(spin) > 0.3:
		if not snap: heading += spin * 1.8 * dt
		elif _turn_wait <= 0.0: heading = snappedf(heading, PI / 12) + signf(spin) * PI / 12; _turn_wait = 0.16
	else: _turn_wait = 0.0
	_focus = _focus.lerp(cursor, 1.0 - exp(-dt * 12.0))
	var back := Basis(Vector3.UP, _yaw) * Vector3(0, sin(_tilt), cos(_tilt)); cam.global_transform = Transform3D(Basis.looking_at(-back), _focus + back * _dist)
	if _ghost: _ghost.global_transform = _spot(); _ghost.tint(_bad if problem(holding(), _spot(), _ghost.box) else _good)
	_light(_under() if not _ghost else null)
	_ring.global_position = cursor + Vector3(0, 0.03, 0); _ring.scale = Vector3.ONE * clampf(_dist / 14.0, 0.6, 3.0)
	_draw_wires(); _note_for -= dt
	if _note_for <= 0.0: note = ""

var _free := Vector3.INF       # where the stick has moved to, before snapping
func _place_cursor() -> void:
	var at := _free.snapped(Vector3(0.5, 0, 0.5)) if snap and holding() else _free
	# rests on the highest thing under the ring, but not on a roof far above
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, cursor.y + 7.0, at.z), Vector3(at.x, -5, at.z), Props.WORLD | Props.LOOSE); q.hit_from_inside = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q); cursor = Vector3(at.x, hit.position.y if hit else 0.0, at.z)

## The placed thing nearest to the ring.
func _under() -> Built:
	var best: Built; var near := INF
	for b: Built in things:
		var at := b.spot(); var p := (Transform3D(b.global_basis, at)).affine_inverse() * cursor
		var out := Vector2(p.x - clampf(p.x, b.box.position.x, b.box.end.x), p.z - clampf(p.z, b.box.position.z, b.box.end.z)).length()
		if out > 0.45 or p.y < b.box.position.y - 1.5 or p.y > b.box.end.y + 1.5: continue
		var d := out + b.box.size.length() * 0.05 + Vector2(p.x, p.z).length() * 0.1      # small things win over the big ones they stand on
		if d < near: near = d; best = b
	return best

func _draw_wires() -> void:
	var m := ImmediateMesh.new(); var any := false
	for b: Built in things:
		for n: int in b.links:
			var t := by_number(n)
			if t: any = _wire(m, b.spot(), t.spot(), any)
	if linking: any = _wire(m, linking.spot(), cursor, any)
	if any: m.surface_end()
	_wires.mesh = m

func _wire(m: ImmediateMesh, a: Vector3, b: Vector3, begun: bool) -> bool:
	if not begun: m.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in 12: for u: float in [i / 12.0, (i + 1) / 12.0]: m.surface_add_vertex(global_transform.affine_inverse() * (a.lerp(b, u) + Vector3(0, 0.3 + sin(u * PI) * 1.5, 0)))
	return true

# --- layouts --------------------------------------------------------------------------------------------------------
func clear() -> void:
	_moving = {}; linking = null; _light(null)
	for b: Built in things: b.queue_free()
	things.clear()

func reset(z: Zone = null) -> void:
	for b: Built in things: if not z or game.zone_at(b.global_position) == z: b.reset_zone()

func path(n: int) -> String: return folder + "slot_%d.json" % n

func store(n: String) -> bool:
	if not keep: return false
	return write_to(folder + n + ".json")

func write_to(file: String) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)); var out := []
	for b: Built in things: out.append({"id": b.id, "x": b.global_position.x, "y": b.global_position.y, "z": b.global_position.z, "turn": b.global_rotation.y, "number": b.number, "links": b.links})
	var f := FileAccess.open(file, FileAccess.WRITE)
	if not f: return false
	f.store_string(JSON.stringify({"version": 1, "things": out})); return true

## How many things a saved layout holds, -1 for an empty slot.
static func count(file: String) -> int: var a := _read(file); return a[1].size() if a[0] else -1

static func _read(file: String) -> Array:
	if not FileAccess.file_exists(file): return [false, []]
	var j := JSON.new(); if j.parse(FileAccess.get_file_as_string(file)) != OK: return [false, []]
	var d: Variant = j.data
	return [true, d.things] if d is Dictionary and d.get("things") is Array else [false, []]

## Replaces everything he built. Anything this version does not know is left out.
func read_from(file: String) -> bool:
	var got := _read(file)
	if not got[0]: return false
	clear(); _next = 1
	for t: Variant in got[1]:
		if not t is Dictionary or not t.get("id") is String or not Catalog.group_of(t.id) or things.size() >= MOST_THINGS: continue
		var v := [t.get("x"), t.get("y"), t.get("z"), t.get("turn")]
		if v.any(func(n: Variant) -> bool: return not n is float or not is_finite(n) or absf(n) > 1000.0): continue
		var links := []
		if t.get("links") is Array: for n: Variant in t.links: if n is float: links.append(int(n))
		_add(t.id, Transform3D(Basis(Vector3.UP, v[3]), Vector3(v[0], v[1], v[2])), int(t.number) if t.get("number") is float else 0, links)
	if active: _remake()
	return true
