class_name Sandbox
extends Node3D
## The game: one open map, all zones side by side, nothing locked.

## Add a line and the zone appears on the map, in fast travel and in the reset list.
const ZONES := [
	{"title": "Firing range", "script": preload("res://scripts/zones/range_zone.gd"), "at": Vector3(0, 0, 0)},
	{"title": "Knockdown yard", "script": preload("res://scripts/zones/knockdown_zone.gd"), "at": Vector3(-58, 0, 0)},
	{"title": "Obstacle course", "script": preload("res://scripts/zones/course_zone.gd"), "at": Vector3(42, 0, 0)},
]
## True small-scale gravity looks sped up on a robot this big on screen. Tejwant picked Floaty. Falls take 1/sqrt(share) as long.
const GRAVITY := [["Floaty", 0.2], ["Soft", 0.4], ["True scale", 1.0]]
const HELP := "Left stick / WASD: walk     Right stick / arrows / mouse: turn or aim     LB / Space: fire mode     RT / left click: fire (half pull or right click: spin wheels)
A / X: action     Y / Q: swap views     Right stick click / V: free cam     D-pad up, down / R, E: zoom     B / T: reload     Left stick click / H: heavy round
Menu / Esc: menu     RB / Tab: next zone     D-pad left / Backspace: reset zone     D-pad right / G: gravity     L: aim arc     View / F1: hide this"
var player := SabotPlayer.new()
var hud := SabotHud.new()
var menu := GameMenu.new()
var zones := []
var zone: Zone
var pull := 0
var help_on := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	WorldLook.add_to(self)
	var base := Zone.new(); add_child(base); base._box(Vector3(3000, 2, 3000), Vector3(0, -1, 0), Color.WHITE, false)
	for z: Dictionary in ZONES:
		var n: Zone = z.script.new(); n.name = z.title.replace(" ", ""); n.player = player; n.position = z.at
		add_child(n); n.build(); zones.append(n)
		n._sign(z.title, Vector3(0, 0.03, 6.5), 1.6).rotation = Vector3(-PI / 2, 0, 0)
	zone = zones[0]
	add_child(player); add_child(hud); hud.setup(player)
	add_child(menu); menu.setup(self)
	set_pull(0); travel(0)
	if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func hands_off() -> void:
	player.set_process(false); player.set_process_unhandled_input(false); hud.set_process(false); set_process_unhandled_input(false)

func travel(i: int) -> void:
	zone = zones[i]; player.place(zone.global_position, 0.0)

func reset_zone(z: Zone = zone) -> void:
	player.gun.clear(); player.place(z.global_position, 0.0); z.reset_zone()

func reset_all() -> void:
	player.gun.clear()
	for z: Zone in zones: z.reset_zone()
	travel(zones.find(zone))

func set_pull(i: int) -> void:
	pull = i; player.gun.gravity = 98.1 * GRAVITY[i][1]
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, player.gun.gravity)

func _physics_process(dt: float) -> void:
	# the zone he is in: nearest middle line, sideways
	var best := INF
	for i in zones.size():
		var d := absf(player.gait.pos.x - (zones[i] as Zone).global_position.x - (7.5 if zones[i] is CourseZone else 0.0))
		if d < best: best = d; zone = zones[i]
	for z: Zone in zones: z.zone_tick(dt)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_echo() or not e.is_pressed(): return
	var b: int = e.button_index if e is InputEventJoypadButton else -1
	var k: int = e.physical_keycode if e is InputEventKey else 0
	if b == JOY_BUTTON_START or k == KEY_ESCAPE: menu.open()
	elif b == JOY_BUTTON_A or k == KEY_X:
		var a := zone.action()
		if a: a.call.call()
	elif b == JOY_BUTTON_RIGHT_SHOULDER or k == KEY_TAB: travel((zones.find(zone) + 1) % zones.size())
	elif b == JOY_BUTTON_DPAD_LEFT or k == KEY_BACKSPACE: reset_zone()
	elif b == JOY_BUTTON_DPAD_RIGHT or k == KEY_G: set_pull((pull + 1) % GRAVITY.size())
	elif b == JOY_BUTTON_BACK or k == KEY_F1: help_on = not help_on
	elif e is InputEventMouseButton: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(_dt: float) -> void:
	hud.note.text = "%s     %s     Gravity: %s%s" % [ZONES[zones.find(zone)].title, player.feel.capitalize(), GRAVITY[pull][0], "     FREE CAM" if player.free_cam else ""]
	if help_on: hud.note.text += "\n" + HELP
	hud.status = zone.status()
	var a := zone.action(); hud.prompt = a.text if a else ""
