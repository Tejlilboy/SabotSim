class_name Tank
extends AnimatableBody3D
## An enemy tank: drives along the streets, turns its turret, shoots. Without a battle it stands still as a target and only follows Sabot with its turret.

## hp, speed, hull turn and turret turn (degrees/s), seconds between shots, damage, size, likes to fight from this far, color
const KINDS := {
	"light":  {"name": "Light tank", "hp": 60.0, "speed": 3.0, "turn": 80.0, "aim": 60.0, "reload": 3.0, "hurt": 7.0, "size": 0.88, "far": 22.0, "worth": 1, "color": Color(0.60, 0.53, 0.40)},
	"medium": {"name": "Battle tank", "hp": 110.0, "speed": 2.2, "turn": 55.0, "aim": 42.0, "reload": 3.8, "hurt": 12.0, "size": 1.0, "far": 30.0, "worth": 1, "color": Color(0.42, 0.43, 0.38)},
	"heavy":  {"name": "Heavy tank", "hp": 260.0, "speed": 1.4, "turn": 34.0, "aim": 28.0, "reload": 5.0, "hurt": 22.0, "size": 1.25, "far": 38.0, "worth": 3, "color": Color(0.27, 0.28, 0.30)},
}
const MUZZLE := 2.75
var kind := "medium"
var data: Dictionary
var player: SabotPlayer
var battle: Battle          ## none: a practice target
var hp := 1.0
var dead := false
var heading := 0.0
var speed := 0.0
var path := []              ## places still to drive to, in world coordinates
var sees := false
var warned := 0.0           ## seconds it has been taking aim, shown on the HUD
var aim_time := 0.9
var turret := Node3D.new()
var barrel := Node3D.new()
var chassis := Node3D.new()
signal died(t: Tank)
var _reload := 2.0
var _look := 0.0            # seconds until it looks again
var _recoil := 0.0
var _rot := 0.0
var _gone := 0.0
var _stuck := 0.0
var _last_hit := 0.0
var _smoke: CPUParticles3D
var _lid: RigidBody3D       # the turret once it has been blown off
var _engine := AudioStreamPlayer3D.new()
var _bang := AudioStreamPlayer3D.new()
static var _meshes := {}
static var _hum: AudioStream

func _init(what := "medium") -> void:
	kind = what; data = KINDS[kind]; hp = data.hp; sync_to_physics = false; collision_layer = Props.WORLD | Props.LOOSE; collision_mask = 0; set_meta("kind", "tank")
	add_to_group("tanks"); var k: float = data.size
	for b: Array in [[Vector3(2.4, 0.95, 3.9), Vector3(0, 0.62, 0)], [Vector3(1.6, 0.6, 2.0), Vector3(0, 1.45, 0.1)]]:
		var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = b[0] * k; c.shape = s; c.position = b[1] * k; add_child(c)
	add_child(chassis); chassis.scale = Vector3.ONE * k; chassis.add_child(turret); turret.position = Vector3(0, 1.18, 0.1); turret.add_child(barrel); barrel.position = Vector3(0, 0.34, -0.85)
	for p: Array in [["hull", chassis], ["turret", turret], ["barrel", barrel]]:
		for m: Array in model(p[0]): var n := MeshInstance3D.new(); n.mesh = m[0]; n.material_override = WorldLook.paint(data.color if m[1] is String else m[1], 0.75); n.set_meta("paint", m[1]); p[1].add_child(n)

func _ready() -> void:
	heading = global_rotation.y; _rot = heading
	if DisplayServer.get_name() == "headless": return
	if not _hum: _hum = Sound.loop("res://sounds/tank_engine.wav")
	_engine.stream = _hum; _engine.bus = "Tanks"; _engine.unit_size = 9.0; _engine.max_distance = 90.0; _engine.volume_db = -60.0; add_child(_engine)
	_bang.bus = "Tanks"; _bang.unit_size = 30.0; add_child(_bang)
	if battle: _engine.play(randf())

# --- model ----------------------------------------------------------------------------------------------------------
static func _box(s: Vector3, at: Vector3, turned := Vector3.ZERO) -> Array: var m := BoxMesh.new(); m.size = s; return [m, Transform3D(Basis.from_euler(turned), at)]
static func _tube(r: float, h: float, at: Vector3, turned := Vector3.ZERO, top := -1.0) -> Array: var m := CylinderMesh.new(); m.bottom_radius = r; m.top_radius = r if top < 0.0 else top; m.height = h; m.radial_segments = 20; m.rings = 0; return [m, Transform3D(Basis.from_euler(turned), at)]
static func _join(list: Array) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in list: st.append_from(q[0], 0, q[1])
	return st.commit()

## [[mesh, "body" or a color], ...], shared by all tanks.
static func model(part: String) -> Array:
	if _meshes.has(part): return _meshes[part]
	const DARK := Color(0.13, 0.13, 0.14); const STEEL := Color(0.36, 0.37, 0.39); const SIGN := Color(0.74, 0.20, 0.16); var side := Vector3(0, 0, PI / 2); var out := []
	match part:
		"hull":
			var body := [_box(Vector3(1.5, 0.55, 3.3), Vector3(0, 0.62, 0.05)), _box(Vector3(2.3, 0.26, 3.0), Vector3(0, 1.0, 0.28)), _box(Vector3(1.5, 0.10, 0.95), Vector3(0, 0.98, -1.52), Vector3(-0.42, 0, 0)), _box(Vector3(1.5, 0.10, 0.75), Vector3(0, 0.55, -1.72), Vector3(0.75, 0, 0))]
			var tracks := []; var wheels := []; var bits := []
			for x: float in [-1.0, 1.0]:
				body.append(_box(Vector3(0.56, 0.05, 3.95), Vector3(x * 0.95, 0.93, 0))); body.append(_box(Vector3(0.05, 0.34, 3.0), Vector3(x * 1.215, 0.76, 0.1)))      # mudguard and side skirt
				tracks.append(_box(Vector3(0.46, 0.09, 3.1), Vector3(x * 0.95, 0.045, 0.05))); tracks.append(_box(Vector3(0.46, 0.09, 3.3), Vector3(x * 0.95, 0.80, 0)))
				for z: float in [-1.66, 1.66]: tracks.append(_tube(0.34, 0.46, Vector3(x * 0.95, 0.47, z), side))
				for i in 6: wheels.append(_tube(0.25, 0.40, Vector3(x * 0.97, 0.31, -1.25 + i * 0.5), side))
				for i in 22: tracks.append(_box(Vector3(0.48, 0.05, 0.06), Vector3(x * 0.95, 0.02, -1.5 + i * 0.145)))
				bits.append(_box(Vector3(0.2, 0.14, 0.06), Vector3(x * 0.62, 0.98, -1.95)))      # lamps
				body.append(_box(Vector3(0.36, 0.2, 0.7), Vector3(x * 0.95, 1.05, 1.2)))
			for i in 6: tracks.append(_box(Vector3(1.2, 0.03, 0.07), Vector3(0, 1.145, 1.15 + i * 0.11)))      # engine grille
			for x: float in [-0.5, 0.5]: wheels.append(_tube(0.09, 0.5, Vector3(x, 0.9, 1.85), Vector3(PI / 2, 0, 0)))
			out = [[_join(body), "body"], [_join(tracks), DARK], [_join(wheels), STEEL], [_join(bits), Color(0.92, 0.88, 0.72)]]
		"turret":
			var body := [_tube(0.72, 0.1, Vector3(0, 0.03, 0)), _box(Vector3(1.35, 0.46, 1.25), Vector3(0, 0.32, 0.1)), _box(Vector3(1.0, 0.36, 0.7), Vector3(0, 0.30, 0.95)), _tube(0.27, 0.16, Vector3(0.33, 0.62, 0.2)), _box(Vector3(0.44, 0.38, 0.3), Vector3(0, 0.33, -0.72))]
			for x: float in [-1.0, 1.0]: body.append(_box(Vector3(0.72, 0.44, 0.09), Vector3(x * 0.42, 0.32, -0.62), Vector3(0, -x * 0.62, 0)))
			var steel := [_tube(0.21, 0.05, Vector3(0.33, 0.72, 0.2)), _box(Vector3(0.09, 0.09, 0.5), Vector3(0.33, 0.83, -0.02)), _tube(0.012, 1.5, Vector3(-0.5, 1.25, 0.7))]
			for x: float in [-1.0, 1.0]: for i in 3: steel.append(_tube(0.045, 0.2, Vector3(x * 0.72, 0.45, -0.2 + i * 0.14), Vector3(0, 0, -x * 0.9)))      # smoke launchers
			out = [[_join(body), "body"], [_join(steel), STEEL], [_join([_box(Vector3(1.36, 0.09, 1.26), Vector3(0, 0.47, 0.1)), _box(Vector3(1.01, 0.09, 0.02), Vector3(0, 0.4, 1.3))]), SIGN]]
		"barrel": out = [[_join([_tube(0.075, 1.9, Vector3(0, 0, -0.95), Vector3(PI / 2, 0, 0)), _tube(0.10, 0.5, Vector3(0, 0, -0.9), Vector3(PI / 2, 0, 0))]), "body"], [_join([_tube(0.115, 0.26, Vector3(0, 0, -1.9), Vector3(PI / 2, 0, 0))]), DARK]]
	_meshes[part] = out; return out

# --- being hit ------------------------------------------------------------------------------------------------------
func hit_by_gel(at: Vector3, impulse: Vector3) -> void:
	if dead: return
	HitSounds.play(self, "steel", at, 45.0)
	var from := -impulse.normalized(); var ahead := -global_basis.z; var way := Vector2(from.x, from.z).normalized().dot(Vector2(ahead.x, ahead.z))
	# thick in front, thin at the back
	hurt(11.0 * pow(impulse.length() / 0.095, 0.4) * (0.6 if way > 0.7 else (2.0 if way < -0.7 else 1.1)), at)

func hurt(much: float, at := Vector3.INF) -> void:
	if dead: return
	if battle: battle.tank_hit(self, much, at)
	hp -= much; _last_hit = 4.0; _look = 0.0
	if hp <= 0.0: _die()

func _die() -> void:
	dead = true; hp = 0.0; sees = false; warned = 0.0; path = []; _gone = 0.0; var pull: float = PhysicsServer3D.area_get_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY)
	Blast.flash(self, global_position + Vector3(0, 1.6, 0), pull, 1.7 * data.size); _sound("tank_blast_%d" % randi_range(1, 3), 2.0); _engine.stop()
	_burnt(true)
	# the turret comes off and tumbles down
	_lid = RigidBody3D.new(); _lid.mass = 0.25; _lid.collision_layer = Props.LOOSE; _lid.collision_mask = Props.WORLD | Props.LOOSE; _lid.add_collision_exception_with(self); _lid.continuous_cd = true
	var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(1.4, 0.6, 1.9) * data.size; c.shape = s; c.position.y = 0.32 * data.size; _lid.add_child(c); var t := turret.global_transform.orthonormalized(); get_parent().add_child(_lid); _lid.global_transform = t.translated(Vector3(0, 0.25, 0))
	turret.reparent(_lid); (get_child(1) as CollisionShape3D).set_deferred("disabled", true); _lid.reset_physics_interpolation()
	var pace := WorldRules.pace(pull); _lid.linear_velocity = (Vector3(0, randf_range(17, 23), 0) + Vector3(randf_range(5, 9), 0, 0).rotated(Vector3.UP, randf() * TAU)) * pace; _lid.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-3, 3), randf_range(-5, 5)) * pace
	_smoke = CPUParticles3D.new(); _smoke.amount = 26; _smoke.lifetime = 3.0; _smoke.direction = Vector3.UP; _smoke.spread = 9.0; _smoke.initial_velocity_min = 1.6; _smoke.initial_velocity_max = 2.8; _smoke.gravity = Vector3(0.25, 0.3, 0); var m := SphereMesh.new(); m.radius = 0.42; m.height = 0.84; m.radial_segments = 10; m.rings = 5; m.material = _smoke_look(); _smoke.mesh = m
	var grow := Curve.new(); grow.add_point(Vector2(0, 0.35)); grow.add_point(Vector2(0.6, 1.0)); grow.add_point(Vector2(1, 0)); _smoke.scale_amount_curve = grow; _smoke.position = Vector3(0, 1.1 * data.size, 0.2); add_child(_smoke)
	var lid := _lid; get_tree().create_timer(0.5, false).timeout.connect(func() -> void: if is_instance_valid(lid) and is_instance_valid(self): lid.remove_collision_exception_with(self))      # clear of the hull by now: it may land on it, not in it
	died.emit(self)

static var _sooty: StandardMaterial3D
static func _smoke_look() -> Material:
	if not _sooty: _sooty = StandardMaterial3D.new(); _sooty.albedo_color = Color(0.13, 0.13, 0.14, 0.75); _sooty.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _sooty.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _sooty

func _burnt(on: bool) -> void:
	for n: Node in chassis.find_children("*", "MeshInstance3D", true, false): n.material_override = WorldLook.paint(Color(0.10, 0.095, 0.09) if on else (data.color if n.get_meta("paint") is String else n.get_meta("paint")), 0.95 if on else 0.75)

## A practice tank is whole again after a reset.
func revive() -> void:
	if dead: turret.reparent(chassis); turret.transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.18, 0.1)); _lid.queue_free(); _lid = null; _smoke.queue_free(); (get_child(1) as CollisionShape3D).set_deferred("disabled", false)
	dead = false; hp = data.hp; _burnt(false)

func remove() -> void:
	if is_instance_valid(_lid): _lid.queue_free()
	queue_free()

func _sound(name: String, db := 0.0) -> void:
	if not _bang.is_inside_tree(): return
	_bang.stream = HitSounds.stream(name); _bang.volume_db = db; _bang.pitch_scale = randf_range(0.93, 1.07) / sqrt(data.size); _bang.play()

# --- living ---------------------------------------------------------------------------------------------------------
func eye() -> Vector3: return global_position + Vector3(0, 1.5 * data.size, 0)
func muzzle() -> Vector3: return barrel.global_transform * Vector3(0, 0, -2.05)
func target() -> Vector3: return player.gait.pos + Vector3(0, 1.35, 0)

func _physics_process(dt: float) -> void:
	if dead:
		if not battle: return
		_gone += dt      # a wreck stays as cover for a while and then sinks away
		if _gone > 22.0: global_position.y -= dt * 0.7
		if _gone > 25.0: remove()
		return
	_last_hit = maxf(_last_hit - dt, 0.0); _reload = maxf(_reload - dt, 0.0); _recoil *= exp(-dt * 7.0)
	var to := target() - eye(); var far := to.length()
	_look -= dt
	if _look <= 0.0: _look = 0.3; sees = far < 75.0 and _clear()
	# turret: at Sabot when it sees him, else straight ahead
	var want := atan2(-to.x, -to.z) if sees else heading; _rot = rotate_toward(_rot, want, deg_to_rad(data.aim) * dt); var off := absf(wrapf(want - _rot, -PI, PI))
	turret.rotation.y = _rot - heading; barrel.rotation.x = move_toward(barrel.rotation.x, clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.12, 0.35) if sees else 0.0, dt * 0.5); barrel.position.z = -0.85 + _recoil * 0.35; chassis.rotation.x = _recoil * 0.05
	if not battle: return
	battle.think(self, far)
	_drive(dt, far)
	if sees and off < 0.035 and _reload <= 0.0 and battle.may_aim(self):
		warned += dt
		if warned >= aim_time: _fire()
	elif not sees or off > 0.2: warned = 0.0

func _clear() -> bool:
	var q := PhysicsRayQueryParameters3D.create(eye(), target(), Props.WORLD, [get_rid()]); return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _fire() -> void:
	warned = 0.0; _reload = data.reload * randf_range(0.9, 1.2) * battle.level().reload; _recoil = 1.0; Blast.flash(self, muzzle(), 98.1, 0.45); _sound("shot_tank_boom_%d" % randi_range(1, 4), 0.0); battle.shell(self)

## Follows its path. Turns first when the corner is sharp, waits for others.
func _drive(dt: float, far: float) -> void:
	var go := 0.0
	if path and not (sees and far < data.far):
		var d: Vector3 = path[0] - global_position; d.y = 0.0
		if d.length() < 0.7: path.pop_front()
		else:
			var diff := wrapf(atan2(-d.x, -d.z) - heading, -PI, PI); heading += clampf(diff, -deg_to_rad(data.turn) * dt, deg_to_rad(data.turn) * dt); go = data.speed * clampf(1.0 - absf(diff) / 0.7, 0.0, 1.0)
			if go > 0.0 and battle.in_way(self): go = 0.0; _stuck += dt
			else: _stuck = 0.0
			if _stuck > 3.0: _stuck = 0.0; path = []      # think of another way
	speed = move_toward(speed, go, dt * 3.0)
	global_transform = Transform3D(Basis(Vector3.UP, heading), global_position + Basis(Vector3.UP, heading) * Vector3(0, 0, -speed * dt))
	if _engine.playing: _engine.volume_db = lerpf(-14.0, -5.0, speed / data.speed); _engine.pitch_scale = (0.8 + 0.45 * speed / data.speed) / data.size
