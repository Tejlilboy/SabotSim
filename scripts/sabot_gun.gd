class_name SabotGun
extends Node3D
## Flywheels, magazine, flying gels, marks and the landing prediction. Numbers live in data/tuning.json.

const DT := 1.0 / 120.0
const HITS := Props.WORLD | Props.LOOSE
var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tuning.json"))
var rig: SabotRig
var gravity := 98.1
var heavy := false
var shots := 0
var wheels := 0.0         ## 0..1
var reloading := 0.0      ## seconds left
var kick := 0.0           ## recoil, eased out by the player scene
var fired := 0
var gels := []            # {pos, vel, node, age, heavy}
var last_hit := Vector3.INF     ## last burst
var last_touch := Vector3.INF   ## last contact, bounces included
signal shot
var _wait := 0.0
var _feed := 1.0
var _marks := []
var _rng := RandomNumberGenerator.new()
var sound := ShotSound.new()
var _gel_mesh := SphereMesh.new()
var _gel_mat := StandardMaterial3D.new()
var _ball := SphereShape3D.new()
var _mark_mat := StandardMaterial3D.new()
var _bit := SphereMesh.new()

func setup(r: SabotRig) -> void:
	rig = r; shots = int(t.gel.magazine); _rng.randomize()
	resize()
	_gel_mesh.radial_segments = 10; _gel_mesh.rings = 5
	_gel_mat.albedo_color = Color(0.16, 0.62, 0.86); _gel_mat.emission_enabled = true; _gel_mat.emission = Color(0.05, 0.3, 0.5); _gel_mat.roughness = 0.2
	_mark_mat.albedo_color = Color(0.20, 0.62, 0.84, 0.9); _mark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _mark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED; _mark_mat.roughness = 0.15
	_bit.radius = 0.022; _bit.height = 0.044; _bit.radial_segments = 6; _bit.rings = 3; _bit.material = _gel_mat
	add_child(sound)

## Shows a gel, a mark and a spray in front of the camera while the game loads. Without it the first shot froze the picture for half a second.
func warm(on: Node3D, at: Vector3) -> void:
	launch(at, Vector3.DOWN * 0.01); var g: Dictionary = gels[-1]; _show(g); g.still = true
	_splat({"node": Node3D.new(), "heavy": false}, {"point": at, "normal": Vector3.UP, "collider": on}, false)

## After a change of gel size.
func resize() -> void: _ball.radius = radius(); _gel_mesh.radius = radius(); _gel_mesh.height = radius() * 2.0
func radius() -> float: return t.gel.diameter_mm * 0.005
func mass() -> float: return t.gel.mass_g * 0.001 * (t.gel.heavy_factor if heavy else 1.0)
func speed() -> float: return (t.gel.heavy_speed_m_s if heavy else t.gel.muzzle_speed_m_s) * 10.0
func drag() -> float: return Ballistics.drag(t.gel.diameter_mm, t.gel.mass_g * (t.gel.heavy_factor if heavy else 1.0), t.gel.drag_cd)
func ready_to_fire() -> bool: return wheels >= 0.98 and shots > 0 and reloading <= 0.0

func reload() -> void:
	if reloading <= 0.0 and shots < int(t.gel.magazine): reloading = t.gun.reload_s

func clear() -> void:
	for g: Dictionary in gels: g.node.queue_free()
	for m: Variant in _marks: if is_instance_valid(m): m.queue_free()
	gels.clear(); _marks.clear(); shots = int(t.gel.magazine); reloading = 0.0; last_hit = Vector3.INF

## Once per physics tick, after the robot is posed.
func tick(dt: float, spin: bool, fire: bool) -> void:
	wheels = move_toward(wheels, 1.0 if spin else 0.0, dt / (t.gun.spin_up_s if spin else t.gun.spin_down_s))
	if reloading > 0.0:
		reloading -= dt
		if reloading <= 0.0: shots = int(t.gel.magazine)
	_wait = maxf(_wait - dt, 0.0)
	if fire and _wait <= 0.0 and ready_to_fire(): _fire()
	if shots <= 0: reload()
	_feed = minf(_feed + dt * t.gun.shots_per_s * 1.15, 1.0)
	rig.set_feed(sin(PI * _feed))
	rig.spin_wheels(wheels * 60.0 * dt)
	kick *= exp(-dt * 11.0)
	_fly(dt)

func _fire() -> void:
	shots -= 1; fired += 1; _wait = 1.0 / t.gun.shots_per_s; _feed = 0.0
	var m := rig.node("muzzle").global_transform
	var dir := -m.basis.z.normalized()
	dir = dir.rotated(m.basis.x.normalized(), deg_to_rad(_rng.randfn(0, t.gel.spread_deg * 0.5))).rotated(m.basis.y.normalized(), deg_to_rad(_rng.randfn(0, t.gel.spread_deg * 0.5)))
	launch(m.origin, dir * speed() * (1.0 + _rng.randfn(0, t.gel.speed_variation * 0.5)))
	kick = t.gun.kick_units * (1.8 if heavy else 1.0)
	sound.fire(heavy)
	shot.emit()

func launch(pos: Vector3, vel: Vector3) -> void:
	# the barrel may be poking through something: start from its root
	var back := pos - vel.normalized() * 1.6
	var block := _ray(back, pos)
	var n := MeshInstance3D.new(); n.mesh = _gel_mesh; n.material_override = _gel_mat; n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(n)
	var g := {"pos": back if block else pos, "vel": vel, "node": n, "age": 0.0, "heavy": heavy, "mass": mass(), "drag": drag(), "still": false, "rest": 0}
	gels.append(g); _show(g)
	while gels.size() > int(t.gel.max_gels): _drop(gels[0])

func _drop(g: Dictionary) -> void:
	g.node.queue_free(); gels.erase(g)

func _fly(dt: float) -> void:
	for g: Dictionary in gels.duplicate():
		g.age += dt
		if g.age > float(t.gel.life_s) or g.pos.y < -30.0: _drop(g); continue
		if g.still:      # lying on something. Now and then it checks that this is still there, or it would hang in the air
			g.rest += 1
			if g.rest % 15 or _cast(g.pos + Vector3.UP * 0.02, Vector3.DOWN * 0.08): continue
			g.still = false; g.vel = Vector3.ZERO
		var s := Ballistics.step(g.vel, dt, gravity, g.drag, WorldRules.wind)
		g.vel = s[1]
		_sweep(g, s[0])
	for g: Dictionary in gels: _show(g)

## Moves a gel along its path with a swept sphere, so it can never skip through a wall.
func _sweep(g: Dictionary, move: Vector3) -> void:
	for i in 3:
		if move.length() < 0.0001: return
		var hit := _cast(g.pos, move)
		if not hit: g.pos += move; return
		g.pos = hit.at + hit.normal * 0.004
		last_touch = hit.point
		var into: float = -g.vel.dot(hit.normal)
		var body: Object = hit.collider
		var push := Vector3.ZERO
		if body is RigidBody3D: push = (body as RigidBody3D).linear_velocity
		into -= -push.dot(hit.normal)
		if into > t.gel.burst_speed_m_s * 10.0:
			_shove(body, (g.vel - push) * g.mass, hit.point, g.mass)
			_splat(g, hit); return
		var v0: Vector3 = g.vel
		g.vel = v0 + hit.normal * maxf(into, 0.0) * (1.0 + float(t.gel.bounce))
		g.vel -= (g.vel - hit.normal * g.vel.dot(hit.normal)) * 0.12
		_shove(body, (v0 - g.vel) * g.mass, hit.point, g.mass)
		if g.vel.length() < 2.5 and hit.normal.y > 0.7: g.still = true; return
		move = move.slide(hit.normal) * (1.0 - hit.frac)

## Pushes what was hit. Two rules keep it believable:
## the gel and the object can at most end up moving together, so a light cup never leaves faster than the gel pushes it;
## and with softer gravity the world runs like slow motion, so the knock is slowed by the same amount. Without that things sail several times too far.
func _shove(body: Object, impulse: Vector3, at: Vector3, kg: float) -> void:
	if body is RigidBody3D and impulse != Vector3.ZERO:
		var b := body as RigidBody3D
		b.apply_impulse(impulse * _share(b, kg, impulse.normalized(), at) * WorldRules.pace(gravity), at - b.global_position)
	if body.has_method("hit_by_gel"): body.hit_by_gel(at, impulse)

## How much of a gel's push an object can take, 0..1. Off-center hits spin it, which counts as being lighter.
func _share(b: RigidBody3D, kg: float, dir: Vector3, at: Vector3) -> float:
	var s := PhysicsServer3D.body_get_direct_state(b.get_rid())
	if not s: return 1.0 / (1.0 + kg / b.mass)
	var arm := at - s.transform * s.center_of_mass_local
	return 1.0 / (1.0 + kg * (1.0 / b.mass + dir.dot((s.inverse_inertia_tensor * arm.cross(dir)).cross(arm))))

func _cast(from: Vector3, move: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var len := move.length(); var dir := move / len
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _ball; q.collision_mask = HITS
	# short pieces keep the sweep exact at high speed
	var done := 0.0
	while done < len:
		var part := minf(1.0, len - done)
		q.transform = Transform3D(Basis.IDENTITY, from + dir * done); q.motion = dir * part
		var f := space.cast_motion(q)
		if f[1] < 1.0:
			var at := from + dir * (done + part * f[0])
			q.transform.origin = from + dir * (done + part * f[1]) + dir * 0.004; q.motion = Vector3.ZERO
			var r := space.get_rest_info(q)
			if r: return {"at": at, "normal": r.normal, "point": r.point, "collider": instance_from_id(r.collider_id), "frac": (done + part * f[0]) / len}
			var ray := _ray(at - dir * 0.05, at + dir * 0.3)
			if ray: return {"at": at, "normal": ray.normal, "point": ray.position, "collider": ray.collider, "frac": (done + part * f[0]) / len}
		done += part
	return {}

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, HITS))

func _show(g: Dictionary) -> void:
	var n: MeshInstance3D = g.node
	var v: Vector3 = g.vel
	var streak := clampf(v.length() * 0.004, 0.0, 1.0) if not g.still else 0.0   # fast gels draw as a short streak
	var size := 1.8 if g.heavy else 1.25
	var fade := clampf((float(t.gel.life_s) - g.age), 0.0, 1.0)
	var b := Basis.IDENTITY
	if streak > 0.05 and absf(v.normalized().y) < 0.99: b = Basis.looking_at(v.normalized())
	n.global_transform = Transform3D(b.scaled_local(Vector3(size, size, size + streak * 8.0) * maxf(fade, 0.01)), g.pos)

func _splat(g: Dictionary, hit: Dictionary, loud := true) -> void:
	last_hit = hit.point
	_drop(g)
	var n: Vector3 = hit.normal
	var side := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	# mark: an uneven blob that sticks to whatever was hit
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
	var edge := []
	for i in 14: edge.append(Vector3(cos(TAU * i / 14.0), 0, sin(TAU * i / 14.0)) * _rng.randf_range(0.09, 0.17) * (1.6 if g.heavy else 1.0))
	for i in 14:
		st.add_vertex(Vector3.ZERO); st.add_vertex(edge[i]); st.add_vertex(edge[(i + 1) % 14])
	var m := MeshInstance3D.new(); m.mesh = st.commit()
	m.material_override = _mark_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(hit.collider as Node).add_child(m)
	if hit.collider is PropBody and hit.collider.broken: m.hide()
	m.global_transform = Transform3D(Basis(side, n, side.cross(n)), hit.point + n * _rng.randf_range(0.008, 0.014))
	_marks.append(m)
	while _marks.size() > int(t.gel.max_marks):
		var old: Variant = _marks.pop_front()
		if is_instance_valid(old): old.queue_free()
	# spray
	var p := CPUParticles3D.new(); p.one_shot = true; p.explosiveness = 1.0; p.amount = 12; p.lifetime = 0.5
	p.mesh = _bit
	p.direction = n; p.spread = 65; p.initial_velocity_min = 3; p.initial_velocity_max = 11; p.gravity = Vector3.DOWN * gravity
	add_child(p); p.global_position = hit.point + n * 0.03; p.emitting = true
	var a := AudioStreamPlayer3D.new(); a.unit_size = 16.0; a.bus = "Impacts"; add_child(a); a.global_position = hit.point
	var kind: String = hit.collider.get_meta("kind", "")
	a.stream = HitSounds.stream("cup_hit_%d" % _rng.randi_range(1, 3)) if kind in ["paper_cup", "red_cup", "carton"] else HitSounds.stream("gel_splat_%d" % _rng.randi_range(1, 3))
	a.pitch_scale = _rng.randf_range(0.92, 1.08); 
	if loud: a.play()
	get_tree().create_timer(1.2).timeout.connect(func() -> void: p.queue_free(); a.queue_free())

## Where a perfect shot would land right now: {"points", "hit", "pos", "normal", "metres"}.
func predict(muzzle: Transform3D) -> Dictionary:
	var pos := muzzle.origin; var vel := -muzzle.basis.z.normalized() * speed(); var k := drag()
	var pts := [pos]; var from := pos; var before := pos
	for i in 1200:
		var s := Ballistics.step(vel, DT, gravity, k, WorldRules.wind)
		pos += s[0]; vel = s[1]
		if i % 3 != 2: continue   # look for a hit every third step: the path is almost straight in between
		var h := _ray(from, pos)
		if h:   # the gel has a size, so it touches a little earlier than the thin line does
			var c := _cast(before, from - before)
			if not c: c = _cast(from, pos - from)
			var at: Vector3 = c.point if c else h.position
			pts.append(at)
			return {"points": pts, "hit": true, "pos": at, "normal": c.normal if c else h.normal, "metres": at.distance_to(muzzle.origin) * 0.1}
		before = from; from = pos; pts.append(pos)
		if pos.y < -30.0: break
	return {"points": pts, "hit": false, "pos": pos, "normal": Vector3.UP, "metres": pos.distance_to(muzzle.origin) * 0.1}
