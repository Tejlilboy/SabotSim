class_name PropBody
extends RigidBody3D
## A loose object: makes the right sound for its material, may break, and can be put back.

var kind := ""
var data := {}
var home := Transform3D.IDENTITY
var broken := false
var lives := 0         ## goes up each time it is put back, so a late explosion does not hit the new one
signal smashed
var _break_at := INF
var _tick := 0
var _air := 0.0       # air drag per unit travelled. Cups and foam weigh so little that air stops them quickly
var _air_spin := 0.0
static var _count := 0

func setup(k: String, d: Dictionary, p: Dictionary) -> void:
	kind = k; data = d; set_meta("kind", k)
	mass = d.mass; collision_layer = Props.LOOSE; collision_mask = Props.WORLD | Props.LOOSE | Props.SABOT
	continuous_cd = true; angular_damp = 1.0; physics_material_override = p.surface
	if d.has("com"): center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM; center_of_mass = Vector3(0, d.com, 0)
	if d.shape == "ball": angular_damp = 0.4
	var mi := MeshInstance3D.new(); mi.mesh = p.mesh; mi.material_override = p.look; add_child(mi)
	if k in ["foam_brick", "foam_plank", "tile", "crate"]: _count += 1; mi.material_override = Props.shade(k, hash(_count * 7919) % 4)
	_air = Props.air(d); _air_spin = _air * Props.height(k) * 0.2
	for e: Array in p.extra:
		var x := MeshInstance3D.new(); x.mesh = e[0]; x.material_override = WorldLook.paint(e[1], 0.6); add_child(x)
	for s: Variant in p.shapes:
		var c := CollisionShape3D.new(); c.shape = s[0] if s is Array else s
		if s is Array: c.position = s[1]
		add_child(c)
	contact_monitor = true; max_contacts_reported = 1
	body_entered.connect(_touched)
	if d.has("breaks"): _break_at = d.breaks.at; max_contacts_reported = 4
	else: set_physics_process(false)

func _touched(other: Node) -> void:
	var v := linear_velocity
	if other is RigidBody3D: v -= (other as RigidBody3D).linear_velocity
	if v.length() > 4.0: HitSounds.play(self, data.material, global_position, v.length())

func hit_by_gel(at: Vector3, impulse: Vector3) -> void:
	if _break_at < INF and impulse.length() >= float(data.breaks.get("shot", _break_at)): smash(at, impulse)

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var v := state.linear_velocity - WorldRules.wind; var speed := v.length()
	if speed > 3.0: state.linear_velocity = WorldRules.wind + v / (1.0 + _air * speed * state.step)
	var w := state.angular_velocity; var turning := w.length()
	if turning > 3.0: state.angular_velocity = w / (1.0 + _air_spin * turning * state.step)
	if _break_at == INF or broken: return
	_tick += 1
	if _tick < 60: return   # settling after being placed does not count
	for i in state.get_contact_count():
		var j := state.get_contact_impulse(i)
		if j.length() >= _break_at: smash.call_deferred(global_position, j * 0.2); return

## Swaps the object for a few pieces. The pieces are capped and fade away.
func smash(at: Vector3, impulse: Vector3) -> void:
	if broken: return
	broken = true
	HitSounds.play(self, data.material, global_position, 60.0, true)
	var n: Array = data.breaks.into; var s: Array = data.size
	var size := Vector3(s[0], s[1], s[2]) if data.shape == "box" else Vector3(s[0] * 1.5, s[-1], s[0] * 1.5)
	var part := Vector3(size.x / n[0], size.y / n[1], size.z / n[2])
	var kick := impulse.normalized() if impulse != Vector3.ZERO else Vector3.ZERO     # pieces also burst out along the hit, so they do not stay wedged where they were
	for x in n[0]:
		for y in n[1]:
			for z in n[2]:
				var o := Vector3((x + 0.5) * part.x, (y + 0.5) * part.y, (z + 0.5) * part.z) - size / 2
				var where := global_transform * Transform3D(Basis.IDENTITY, o)
				Debris.add(get_parent(), part * 0.88, where, mass / (n[0] * n[1] * n[2]), kind, linear_velocity + (where.origin - at).normalized() * 6.0 + kick * randf_range(4.0, 10.0) + impulse / maxf(mass, 0.02) * 0.15)
	_wake_neighbours()
	_present(false)
	if data.has("blast"): Blast.go(self, global_position, data.blast)
	smashed.emit()

## Whatever rested on this has to notice that it is gone.
func _wake_neighbours() -> void:
	var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = get_child(0).get_aabb().size.length() * 0.5 + 0.3
	q.shape = s; q.transform = global_transform; q.collision_mask = Props.LOOSE; q.exclude = [get_rid()]
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 32):
		if hit.collider is RigidBody3D: hit.collider.sleeping = false; hit.collider.apply_central_impulse(Vector3.DOWN * hit.collider.mass * 0.05)

func _present(on: bool) -> void:
	visible = on; freeze = not on
	collision_layer = Props.LOOSE if on else 0
	collision_mask = (Props.WORLD | Props.LOOSE | Props.SABOT) if on else 0

## Asleep, but the wind is strong enough to move it.
func feels_wind(pull: float) -> bool: return sleeping and not freeze and _air * WorldRules.wind.length_squared() > pull * float(Props.MATERIALS[data.material].friction) * 0.5

func put_back() -> void:
	broken = false; lives += 1; _tick = 0; gravity_scale = 1.0; _present(true)
	linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO; global_transform = home
	reset_physics_interpolation()
