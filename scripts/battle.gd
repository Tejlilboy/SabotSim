class_name Battle
extends Node3D
## A mission in the battle district: brings in the tanks, tells them where to go, flies their shells and keeps count.

const MISSIONS := {
	"sweep": {"name": "Clear the district", "brief": "Eight tanks in three groups. The last one is a heavy."},
	"deathmatch": {"name": "Deathmatch", "brief": "Five minutes. Destroyed tanks are replaced. Being knocked out costs 2 points."},
	"stand": {"name": "Last stand", "brief": "More tanks every wave. See how far you get."},
}
const WAVES := [["light", "light"], ["medium", "light", "medium"], ["medium", "medium", "heavy"]]
## How many tanks may aim at once, how badly they miss, how hard they hit, how fast they load.
const LEVELS := {"easy": {"name": "Easy", "aim": 1, "miss": 1.6, "hurt": 0.32, "reload": 1.4}, "normal": {"name": "Normal", "aim": 2, "miss": 1.1, "hurt": 0.5, "reload": 1.0}, "hard": {"name": "Hard", "aim": 3, "miss": 0.75, "hurt": 0.85, "reload": 0.8}}
const FULL := 100.0
const SHELL := 130.0          # units per second
const MATCH := 300.0
var zone: DistrictZone
var player: SabotPlayer
var mission := "sweep"
var running := false
var armor := FULL
var kills := 0
var points := 0
var lost := 0                 ## times Sabot was knocked out
var time := 0.0
var wave := 0
var tanks := []
var result := []              ## lines of the last result
var said := ""                ## big line in the middle of the screen
var said_for := 0.0
var here := false             ## Sabot is in the city: nothing of a mission shows anywhere else
var hits_from := []           ## [direction in the world, seconds left], for the red arcs
var safe := 0.0               ## nothing hurts him just after he comes back
var _shells := []
var _wait := 0.0
var _fired := 0
var _landed := 0
var _rng := RandomNumberGenerator.new()
static var _shell_mesh: Mesh

func setup(z: DistrictZone) -> void: zone = z; player = z.player; _rng.randomize()
static func level() -> Dictionary: return LEVELS.get(Settings.value("battle_level"), LEVELS.normal)
func alive() -> Array: return tanks.filter(func(t: Tank) -> bool: return not t.dead)
func say(t: String, secs := 3.0) -> void: said = t; said_for = secs

# --- the mission ----------------------------------------------------------------------------------------------------
func start(what := mission) -> void:
	_clear(); mission = what; player.set_tool(false); player.gun.clear(); zone.reset_objects(); zone.fill_pads()
	player.place(zone.start(), 0.0); running = true; armor = FULL; kills = 0; points = 0; lost = 0; time = 0.0; wave = 0; result = []; hits_from = []; safe = 2.0; _fired = player.gun.fired; _landed = 0; _wait = 1.5; Blast.hurts = _barrel
	say(MISSIONS[mission].name, 3.0)

func stop() -> void:
	if running: _end("Mission stopped")

func _end(title: String, better := false) -> void:
	running = false; Blast.hurts = Callable(); var shots := player.gun.fired - _fired
	result = [title + ("    new best!" if better else ""), "Tanks destroyed: %d" % kills, "Time: %s" % CourseZone.clock(time), "Hits: %d of %d shots" % [_landed, shots], "Knocked out: %d" % lost if mission == "deathmatch" else "Armor left: %d%%" % roundi(maxf(armor, 0.0))]
	if mission == "deathmatch": result[1] += "    points: %d" % points
	if mission == "stand": result[1] += "    wave: %d" % wave
	say(title, 2.5); zone.news = 2.5 + Zone.NEWS
	for t: Tank in alive(): t.remove()
	tanks.clear(); _drop_shells()

func _clear() -> void:
	running = false; result = []; zone.news = 0.0; said_for = 0.0; Blast.hurts = Callable()
	for t: Variant in tanks: if is_instance_valid(t): t.remove()
	for t: Node in zone.get_children(): if t is Tank: t.remove()
	tanks.clear(); _drop_shells()
func _drop_shells() -> void:
	for s: Dictionary in _shells: s.node.queue_free()
	_shells.clear()

func _spawn(kind: String) -> void:
	# at a crossing far from Sabot, out of his sight, and not on top of another tank
	var best := "gate"; var most := -INF
	for n: String in zone.nodes():
		var at := zone.node_at(n); var d := at.distance_to(player.gait.pos); if tanks.any(func(t: Tank) -> bool: return t.global_position.distance_to(at) < 9.0): continue
		var score := -absf(d - 75.0) + _rng.randf() * 45.0 - (200.0 if d < 38.0 else 0.0) - (60.0 if zone.open(at + Vector3(0, 1.5, 0), player.gait.pos + Vector3(0, 2.4, 0)) else 0.0)
		if score > most: most = score; best = n
	var t := Tank.new(kind); t.player = player; t.battle = self; t.aim_time = 0.9 if Settings.value("battle_level") != "hard" else 0.6
	var at := zone.node_at(best); zone.add_child(t); t.global_position = at; var to := player.gait.pos - at; t.heading = snappedf(atan2(-to.x, -to.z), PI / 2); t._rot = t.heading; t.global_rotation.y = t.heading; t.reset_physics_interpolation(); t.died.connect(_killed); tanks.append(t)

func _killed(t: Tank) -> void:
	kills += 1; points += t.data.worth; tanks.erase(t); _wait = 2.5
	if running: say(t.data.name + " destroyed", 1.8)

func _next_wave() -> void:
	wave += 1; var list: Array
	if mission == "sweep": list = WAVES[wave - 1]; say("Last group. Heavy tank coming" if wave == WAVES.size() else "Group %d of %d" % [wave, WAVES.size()], 3.0)
	else:
		for i in mini(1 + wave, 7): list.append("heavy" if i > 0 and i % 4 == 3 and wave > 2 else ("medium" if (i + wave) % 2 else "light"))
		say("Wave %d" % wave, 3.0)
	if wave > 1: armor = minf(armor + 30.0, FULL)      # a breather between groups
	for k: String in list: _spawn(k)

func _physics_process(dt: float) -> void:
	said_for -= dt; safe -= dt; _fly(dt)
	for h: Array in hits_from.duplicate(): h[1] -= dt; if h[1] <= 0.0: hits_from.erase(h)
	if not running: return
	time += dt; _wait -= dt; armor = minf(armor + zone.repair(dt, armor < FULL), FULL)
	if mission == "deathmatch":
		if time >= MATCH: _end("Time is up: %d points" % points, points > 0 and Scores.offer("deathmatch", points)); return
		if _wait <= 0.0 and tanks.size() < 4: _wait = 3.0; var n := kills + tanks.size(); _spawn("heavy" if n % 7 == 6 else ("light" if n % 2 else "medium"))
	elif tanks.is_empty() and _wait <= 0.0:
		if mission == "sweep" and wave >= WAVES.size(): _end("District cleared", Scores.offer("district", time, true)); return
		_next_wave()

func tank_hit(t: Tank, much: float, at: Vector3) -> void: _landed += 1; zone._pop("%d" % roundi(much), (at if at != Vector3.INF else t.global_position) + Vector3(0, 0.9, 0), Zone.RED if much > 15 else Zone.PALE)

## Something hit Sabot, coming from that way.
func hurt(much: float, from: Vector3) -> void:
	if not running or safe > 0.0: return
	armor -= much * level().hurt; var d := from - player.gait.pos; hits_from.append([Vector3(d.x, 0, d.z).normalized(), 1.6]); player.shake = 1.0; HitSounds.play(self, "steel", player.gait.pos, 70.0)
	if Settings.on("rumble"): Input.start_joy_vibration(0, 0.8, 0.6, 0.25)
	if armor > 0.0: return
	lost += 1; Blast.flash(self, player.gait.pos + Vector3(0, 1.5, 0), 98.1, 1.6); HitSounds.play(self, "plaster", player.gait.pos, 80.0, true)
	if mission != "deathmatch": var best := "Last stand: wave %d" % wave if mission == "stand" else "Sabot is knocked out"; _end(best, mission == "stand" and Scores.offer("stand", wave)); return
	points = maxi(points - 2, 0); armor = FULL; safe = 4.0; say("Knocked out. Back at the start", 3.0); player.place(zone.start(), 0.0)

func _barrel(at: Vector3, reach: float) -> void: var d := at.distance_to(player.gait.pos); if d < reach: hurt(25.0 * (1.0 - d / reach), at)
func _exit_tree() -> void: Blast.hurts = Callable()

# --- what the tanks do ----------------------------------------------------------------------------------------------
## Only a few aim at the same time: the ones already busy with it, then the nearest.
func may_aim(t: Tank) -> bool:
	if t.warned > 0.0: return true
	return tanks.filter(func(o: Tank) -> bool: return o.warned > 0.0).size() < int(level().aim)

## Something right in front: another tank, a wreck, or Sabot.
func in_way(t: Tank) -> bool:
	var ahead := -t.global_basis.z
	for o: Node3D in get_tree().get_nodes_in_group("tanks"):
		if o == t: continue
		var d := o.global_position - t.global_position; if d.length() < 5.6 and d.normalized().dot(ahead) > 0.8: return true
	var s := player.gait.pos - t.global_position; return s.length() < 8.0 and s.normalized().dot(ahead) > 0.6

## Picks where to drive once it has nothing left to do: a crossing from which it can see down Sabot's street.
func think(t: Tank, far: float) -> void:
	if t.path or (t.sees and far < t.data.far): return
	var from := zone.nearest(t.global_position); var me := zone.nearest(player.gait.pos); var around := zone.next_to(me) + [me]; var to: String = around[_rng.randi() % around.size()]
	t.path = zone.route(from, to, t.global_position)
	if t.path.is_empty(): t.path = zone.route(from, me if me != from else zone.nodes()[_rng.randi() % zone.nodes().size()], t.global_position)

# --- shells ---------------------------------------------------------------------------------------------------------
func shell(t: Tank) -> void:
	var from := t.muzzle(); var to := t.target(); var far := from.distance_to(to); var miss: float = far * 0.026 * level().miss * (1.7 if player.gait.vel.length() > 0.3 else 1.0)
	to += Vector3(_rng.randfn(0, miss), _rng.randfn(0, miss * 0.5), _rng.randfn(0, miss))
	if not _shell_mesh: var c := CapsuleMesh.new(); c.radius = 0.09; c.height = 1.5; c.radial_segments = 10; c.rings = 3; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(1.0, 0.72, 0.3); c.material = m; _shell_mesh = c
	var n := MeshInstance3D.new(); n.mesh = _shell_mesh; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n); var dir := (to - from).normalized()
	n.global_transform = Transform3D(Basis.looking_at(dir) * Basis(Vector3.RIGHT, PI / 2), from); n.reset_physics_interpolation(); _shells.append({"at": from, "dir": dir, "node": n, "age": 0.0, "from": t.global_position, "hurt": t.data.hurt, "skip": t.get_rid()})

func _fly(dt: float) -> void:
	for s: Dictionary in _shells.duplicate():
		s.age += dt; var to: Vector3 = s.at + s.dir * SHELL * dt
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(s.at, to, Props.WORLD | Props.LOOSE | Props.SABOT, [s.skip]))
		if not hit and s.age < 3.0: s.at = to; s.node.global_position = to; continue
		s.node.queue_free(); _shells.erase(s)
		if hit: _burst(s, hit)

func _burst(s: Dictionary, hit: Dictionary) -> void:
	var pull: float = player.gun.gravity; Blast.flash(self, hit.position, pull, 0.7); var o: Object = hit.collider
	if o is CollisionObject3D and o.collision_layer & Props.SABOT: hurt(s.hurt, s.from); return
	HitSounds.play(self, "plaster", hit.position, 40.0)
	if o is PropBody and o.data.has("breaks"): o.smash(hit.position, s.dir * 0.5)
	elif o is RigidBody3D: o.sleeping = false; o.apply_impulse(s.dir * o.mass * 14.0 * WorldRules.pace(pull), hit.position - o.global_position)
	if hit.position.distance_to(player.gait.pos + Vector3(0, 1, 0)) < 2.2: hurt(s.hurt * 0.3, s.from)      # close by still stings
