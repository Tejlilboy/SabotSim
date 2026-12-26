class_name Sandbox
extends Node3D
## The game: one open map, all zones side by side, nothing locked.

## Add a line and the zone appears on the map, in fast travel and in the reset list.
const ZONES := [
	{"title": "Firing range", "about": "Bullseyes, steel plates, moving and pop-up targets, and a lane out to 20 m.", "short": "Range", "script": preload("res://scripts/zones/range_zone.gd"), "at": Vector3(0, 0, 0), "area": Rect2(-21, -230, 45, 240)},
	{"title": "Knockdown yard", "about": "Stacks of everything. Knock them down, press A to rebuild.", "short": "Yard", "script": preload("res://scripts/zones/knockdown_zone.gd"), "at": Vector3(-58, 0, 0), "area": Rect2(-30, -30, 60, 40)},
	{"title": "Obstacle course", "about": "Ramps, stairs, rubble, a tunnel and a seesaw, against the clock.", "short": "Course", "script": preload("res://scripts/zones/course_zone.gd"), "at": Vector3(42, 0, 0), "area": Rect2(-6, -56, 28, 68), "mark": 7.5},
	{"title": "Workshop", "about": "Gripper arm benches: sorting, stacking and a crane.", "short": "Workshop", "script": preload("res://scripts/zones/workshop_zone.gd"), "at": Vector3(0, 0, 34), "area": Rect2(-17, -16, 34, 26)},
	{"title": "Terrain field", "about": "Hills, craters, mud and gravel, a flag run and curling on ice.", "short": "Terrain", "script": preload("res://scripts/zones/terrain_zone.gd"), "at": Vector3(-50, 0, 72), "area": Rect2(-27, -53, 54, 62)},
	{"title": "Small ruins", "about": "Two ruined streets, cars, red barrels, and 11 hidden targets.", "short": "Ruins", "script": preload("res://scripts/zones/city_zone.gd"), "at": Vector3(50, 0, 72), "area": Rect2(-25, -48, 50, 57)},
	{"title": "Machine park", "about": "Hit a red plate and something happens.", "short": "Machines", "script": preload("res://scripts/zones/park_zone.gd"), "at": Vector3(0, 0, 88), "area": Rect2(-22, -40, 44, 49)},
	{"title": "Big city", "about": "A ruined city of 25 x 27 m. Missions against tanks that hunt you.", "short": "Big city", "script": preload("res://scripts/zones/district_zone.gd"), "at": Vector3(164, 0, 92), "area": Rect2(-80, -264, 256, 270)},
]
## True small-scale gravity looks sped up on a robot this big on screen. Tejwant picked Floaty. Falls take 1/sqrt(share) as long.
## The first three are on the D-pad, the rest in the physics panel. The last one is his own, set with a slider.
const GRAVITY := [["Floaty", 0.2], ["Soft", 0.4], ["True scale", 1.0], ["Moon", 0.165], ["Mars", 0.378], ["None", 0.0], ["Own", -1.0]]
const WINDS := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]     # where it blows to
const TIMES := [0.1, 0.25, 0.5, 1.0, 1.5]
## The help page in the menu: what, controller, keyboard and mouse.
const CONTROLS := [
	["Walk", "Left stick", "W A S D"], ["Turn, or aim in fire mode", "Right stick", "Arrow keys or mouse"], ["Fire mode on or off", "LB", "Space"],
	["Spin up the wheels", "RT half way", "Right click"], ["Fire", "RT all the way", "Left click or Enter"], ["Reload", "B", "T"], ["Heavy round", "Left stick click", "H"],
	["Do what the screen offers", "A", "X"], ["Swap the two views", "Y", "Q"], ["Free camera", "Right stick click", "V"], ["Zoom", "D-pad up, down", "R, E"],
	["Next zone", "RB", "Tab"], ["Put this zone back", "D-pad left", "Backspace"], ["Change gravity", "D-pad right", "G"], ["Real or arcade feel", "X", "F"],
	["Swap cannon and gripper arm", "", "K"], ["Arm: swivel and reach", "Left stick", "W A S D"], ["Arm: height and hand tilt", "Right stick", "Arrow keys"], ["Claw: close, open", "RT, LT", "Left, right click"],
	["Change skin", "", "C"], ["Build mode", "Menu, Build", "N"], ["Aim arc", "", "L"], ["Full screen", "", "F11"], ["Menu", "Menu", "Esc"], ["This page", "View", "F1"],
]
var player := SabotPlayer.new()
var hud := SabotHud.new()
var menu := GameMenu.new()
var hud_editor := HudEditor.new()
var zones := []
var zone: Zone
var battle: Battle
var _away := {}           # zone -> seconds since he was last in it
var pull := 0
var builder := Builder.new()
var wind := 0.0           ## real m/s
var wind_to := 2
var time := 1.0
var _wind_wait := 0
var _gel_normal := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	WorldLook.now = Settings.value("style")
	WorldLook.add_to(self)
	var base := Zone.new(); add_child(base); base._box(Vector3(3000, 2, 3000), Vector3(0, -1, 0), Color.WHITE, false)
	for z: Dictionary in ZONES:
		var n: Zone = z.script.new(); n.name = z.title.replace(" ", ""); n.player = player; n.position = z.at
		add_child(n); n.build(); n.merge_still(); zones.append(n)
		if n is DistrictZone: battle = n.battle
		n._sign(z.title, Vector3(0, 0.03, 6.5), 1.6).rotation = Vector3(-PI / 2, 0, 0)
		for lamp: Vector3 in [Vector3(-10, 13, -8), Vector3(10, 13, -24)]: WorldLook.add_lamp(self, z.at + lamp)
		hud.places.append({"name": z.short, "at": z.at + Vector3(z.get("mark", 0.0), 0, 0)})
	zone = zones[0]
	add_child(player); add_child(hud); hud.setup(player); hud.battle = battle
	add_child(menu); menu.setup(self); add_child(hud_editor); hud_editor.setup(hud, menu)
	_gel_normal = player.gun.t.gel.duplicate(); apply_settings(); travel(0)
	add_child(builder); builder.setup(self)
	if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_warm_up.call_deferred()      # the tree is still being set up here

## Shows every kind of effect once, too small to see, so the first explosion does not have to prepare them.
func _warm_up() -> void:
	var at := player.gait.pos + Vector3(0, 3, -12); Blast.flash(self, at, 98.1, 0.004); var m := MeshInstance3D.new(); m.mesh = SphereMesh.new(); m.material_override = Tank._smoke_look(); m.scale = Vector3.ONE * 0.004; add_child(m); m.global_position = at
	player.gun.warm(m, at + Vector3(0, -2.0, 6)); player.gun.sound.warm()
	get_tree().create_timer(0.8).timeout.connect(player.gun.clear)
	for s: String in ["step_1", "step_2", "step_3", "step_4", "gel_splat_1", "gel_splat_2", "gel_splat_3", "cup_hit_1", "cup_hit_2", "cup_hit_3", "shot_tank_boom_1", "shot_tank_boom_2", "shot_tank_boom_3", "shot_tank_boom_4", "tank_blast_1", "tank_blast_2", "tank_blast_3", "plaster_break_1", "plaster_break_2", "wood_hit_1", "wood_hit_2", "plate_ding_1", "plate_ding_2"]: HitSounds.stream(s)
	for kind: String in Props.TABLE: Props.parts(kind)
	get_tree().create_timer(1.0).timeout.connect(m.queue_free)

func apply_settings() -> void:
	set_pull(clampi(Settings.value("pull"), 0, GRAVITY.size() - 1)); player.show_arc = Settings.on("arc")
	player.feel = "arcade" if Settings.value("feel") == "arcade" else "real"; player.gait.set_feel(player.feel)
	if SabotRig.SKINS.has(Settings.value("skin")) and Settings.value("skin") != player.skin: player.set_skin(Settings.value("skin"))
	player.set_tool(Settings.value("tool") == "arm")
	player.arm.said.connect(func(t: String) -> void: zone._pop(t, player.arm.grip().origin + Vector3(0, 0.9, 0)))
	apply_screen()

func apply_screen() -> void:
	var smooth: Viewport.MSAA = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X][clampi(Settings.value("smooth"), 0, 3)]
	get_viewport().msaa_3d = smooth; player.inset_view.msaa_3d = smooth
	if DisplayServer.get_name() == "headless": return
	limit_frames()
	var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if full != Settings.on("fullscreen"): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if Settings.on("fullscreen") else DisplayServer.WINDOW_MODE_WINDOWED)
	if Settings.keep: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if Settings.on("vsync") else DisplayServer.VSYNC_DISABLED)

## Never let the graphics card run flat out for nothing: his PC went down with a driver hang at full screen without a limit (v0.8).
const LIMITS := [60, 120, 144, 240]
func limit_frames(resting := false) -> void: Engine.max_fps = 60 if resting else int(Settings.value("limit"))

func set_style(id: String) -> void: WorldLook.use(id); menu.restyle()

## Stores the choices, also the ones made with buttons while driving.
func remember() -> void:
	for c: Array in [["style", WorldLook.now], ["skin", player.skin], ["arc", player.show_arc], ["feel", player.feel], ["tool", "arm" if player.arm_fitted else "cannon"], ["pull", pull]]: Settings.change(c[0], c[1])
	Settings.save(); builder.store("current")

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN]: limit_frames(what == NOTIFICATION_APPLICATION_FOCUS_OUT or menu.visible)
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready(): remember(); Sound.save()

func hands_off() -> void:
	player.set_process(false); player.set_process_unhandled_input(false); hud.set_process(false); set_process_unhandled_input(false)

func travel(i: int) -> void:
	zone = zones[i]; player.place(_free_spot(zone.start()), 0.0)
	for z: Zone in zones: if z != zone: z.left()

## The place itself, or the nearest one that is not inside something he built there.
func _free_spot(at: Vector3) -> Vector3:
	var q := PhysicsShapeQueryParameters3D.new(); var s := BoxShape3D.new(); s.size = Vector3(3.2, 1.8, 3.2); q.shape = s; q.collision_mask = Props.WORLD
	if not builder.things: return at
	for r in 6: for k in (8 if r else 1):
		var p := at + Vector3(0, 0, r * 3.0).rotated(Vector3.UP, k * PI / 4); q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 1.3, 0))
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty(): return p
	return at

func reset_zone(z: Zone = zone) -> void:
	player.gun.clear(); player.place(z.start(), 0.0); z.reset_zone(); builder.reset(z)

func reset_all() -> void:
	player.gun.clear()
	for z: Zone in zones: z.reset_zone()
	builder.reset()
	travel(zones.find(zone))

func set_pull(i: int) -> void:
	pull = i; player.gun.gravity = 98.1 * (GRAVITY[i][1] if GRAVITY[i][1] >= 0.0 else float(Settings.value("own_pull")))
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, player.gun.gravity)
	set_wind(wind, wind_to)

func set_own_pull(share: float) -> void: Settings.change("own_pull", share); set_pull(GRAVITY.size() - 1)

func set_wind(speed: float, to: int) -> void:
	wind = speed; wind_to = posmod(to, WINDS.size())
	WorldRules.wind = Vector3(0, 0, -1).rotated(Vector3.UP, -wind_to * PI / 4) * wind * 10.0 * WorldRules.pace(player.gun.gravity)

func set_time(t: float) -> void: time = t; Engine.time_scale = 1.0 if menu.visible else t

## Changes one number of the gel. The weight follows the size.
func set_gel(what: String, v: float) -> void:
	var g: Dictionary = player.gun.t.gel; g[what] = v
	if what == "diameter_mm": g.mass_g = _gel_normal.mass_g * pow(v / _gel_normal.diameter_mm, 3.0); player.gun.clear(); player.gun.resize()

func normal_physics() -> void:
	player.gun.t.gel.merge(_gel_normal, true); player.gun.clear(); player.gun.resize(); player.gun.heavy = false; set_wind(0.0, 2); set_time(1.0); set_pull(0)

func _exit_tree() -> void: Engine.time_scale = 1.0; WorldRules.wind = Vector3.ZERO

func _physics_process(dt: float) -> void:
	zone = zone_at(player.gait.pos)
	_wind_wait += 1
	if wind > 0.0 and _wind_wait % 30 == 0:
		for z: Zone in zones + builder.things: for o: Array in z._loose: if o[0].feels_wind(player.gun.gravity): o[0].sleeping = false
	for z: Zone in zones:
		z.news -= dt; z.zone_tick(dt)
		_away[z] = 0.0 if z == zone else _away.get(z, 0.0) + dt
		if _away[z] > 4.0 and _away[z] - dt <= 4.0: z.left()

## The zone a place belongs to: the nearest area. The one he is in wins at the edge.
func zone_at(at: Vector3) -> Zone:
	var best := INF; var found := zone
	for i in zones.size():
		var a: Rect2 = ZONES[i].area; var p := zones[i].to_local(at) as Vector3; var q := Vector2(p.x, p.z)
		var d := q.distance_to(q.clamp(a.position, a.end)) + (0.0 if zones[i] == zone else 0.5)
		if d < best: best = d; found = zones[i]
	return found

func _unhandled_input(e: InputEvent) -> void:
	if e.is_echo() or not e.is_pressed(): return
	var b: int = e.button_index if e is InputEventJoypadButton else -1
	var k: int = e.physical_keycode if e is InputEventKey else 0
	if b == JOY_BUTTON_START or k == KEY_ESCAPE: menu.open()
	elif k == KEY_N:
		if builder.active: builder.stop()
		else: builder.start()
	elif builder.active: return
	elif b == JOY_BUTTON_A or k == KEY_X:
		var a := zone.action()
		if a: a.call.call()
	elif battle.running and (b in [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_LEFT] or k in [KEY_TAB, KEY_BACKSPACE]): battle.say("Stop the mission in the menu first", 2.0)      # one wrong button must not end it
	elif b == JOY_BUTTON_RIGHT_SHOULDER or k == KEY_TAB: travel((zones.find(zone) + 1) % zones.size())
	elif b == JOY_BUTTON_DPAD_LEFT or k == KEY_BACKSPACE: reset_zone()
	elif b == JOY_BUTTON_DPAD_RIGHT or k == KEY_G: set_pull((pull + 1) % 3 if pull < 3 else 0)
	elif b == JOY_BUTTON_BACK or k == KEY_F1: menu.open("help")
	elif k == KEY_F11: Settings.change("fullscreen", not Settings.on("fullscreen")); apply_screen()
	elif e is InputEventMouseButton: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(_dt: float) -> void:
	hud.note.text = "%s     %s     Gravity: %s%s" % [ZONES[zones.find(zone)].title, player.feel.capitalize(), GRAVITY[pull][0], ("     FREE CAM" if player.free_cam else "") + ("     Wind %.0f m/s" % wind if wind > 0.0 else "") + ("     Time %d%%" % roundi(time * 100) if time != 1.0 else "")]
	for i in zones.size(): hud.places[i].here = zones[i] == zone
	hud.status = zone.status(); battle.here = zone == battle.zone
	var a := zone.action(); hud.prompt = a.text if a else ""
