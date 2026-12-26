extends Node3D
## A bare scene for trying the walk. Replace it with the real game scene, or keep it for testing.

var rig := SabotRig.new()
var gait: SabotGait
var cam := Camera3D.new()
var info := Label.new()
var help := Label.new()
var cam_yaw := 0.0
var cam_tilt := 0.32
var free_cam := false
var orbit := Vector2.ZERO   ## eased orbit speed, rad/s
var dist := 11.0
var skin := "camo"
var feel := "real"
var stick := Vector2.ZERO
var turn := 0.0

func _ready() -> void:
	add_child(rig); rig.load_skin(skin); rig.set_attachment(false)
	gait = SabotGait.new(rig.rig)
	draw_robot()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.40, 0.41, 0.43)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.8, 0.85, 0.95); env.ambient_light_energy = 0.38
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_light_color = env.background_color
	env.fog_depth_begin = 25; env.fog_depth_end = 90; env.fog_density = 1.0; env.fog_sky_affect = 0.0; env.fog_sun_scatter = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, 35, 0); sun.light_energy = 0.85; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 60; add_child(sun)
	var floor_mesh := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(400, 400); floor_mesh.mesh = pl
	var sh := Shader.new(); sh.code = "shader_type spatial; varying vec3 w; void vertex(){ w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; } float g(float s, float t){ vec2 c=w.xz/s; vec2 d=fwidth(c); vec2 a=abs(fract(c-0.5)-0.5)/d; return (1.0-clamp(min(a.x,a.y)-t,0.0,1.0)); } void fragment(){ float l=max(g(1.0,0.0)*0.35,g(5.0,0.5)*0.7); l*=smoothstep(60.0,15.0,length(VERTEX)); ALBEDO=mix(vec3(0.27,0.28,0.29),vec3(0.13,0.135,0.14),l); ROUGHNESS=0.9; }"
	var m := ShaderMaterial.new(); m.shader = sh; floor_mesh.material_override = m; add_child(floor_mesh)
	cam.fov = 38; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam)
	var ui := CanvasLayer.new(); add_child(ui)
	for l: Label in [info, help]:
		var ls := LabelSettings.new(); ls.font = load("res://fonts/ChakraPetch.ttf"); ls.font_size = 22; ls.outline_size = 6; ls.outline_color = Color(0.1, 0.1, 0.12, 0.8); l.label_settings = ls; ui.add_child(l)
	info.position = Vector2(28, 24)
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 28)
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help.text = "Left stick / WASD: walk any direction     Right stick / arrows: turn, tilt camera\nClick right stick or V: free cam (right stick orbits)     D-pad up/down or E/Q: zoom\nX or F: real / arcade     Y or C: camo / red-white     Menu or R: reset     Esc: quit"

func _unhandled_input(e: InputEvent) -> void:
	if e.is_echo() or not e.is_pressed(): return
	var b: int = e.button_index if e is InputEventJoypadButton else -1
	var k: int = e.physical_keycode if e is InputEventKey else 0
	if b == JOY_BUTTON_X or k == KEY_F:
		feel = "arcade" if feel == "real" else "real"; gait.set_feel(feel)
	elif b == JOY_BUTTON_Y or k == KEY_C:
		skin = "redwhite" if skin == "camo" else "camo"; rig.load_skin(skin); rig.set_attachment(false)
	elif b == JOY_BUTTON_RIGHT_STICK or k == KEY_V: free_cam = not free_cam
	elif b == JOY_BUTTON_START or k == KEY_R: restart(); cam_yaw = 0.0; cam_tilt = 0.32; dist = 11.0; free_cam = false
	elif k == KEY_ESCAPE: get_tree().quit()

func restart() -> void:
	gait.reset(Vector3.ZERO, 0.0)
	draw_robot()
	rig.reset_physics_interpolation()

func _physics_process(dt: float) -> void:
	gait.update(dt, stick, turn)
	draw_robot()

func _keys(neg: Key, plus: Key) -> float:
	return float(Input.is_physical_key_pressed(plus)) - float(Input.is_physical_key_pressed(neg))

func _process(dt: float) -> void:
	var raw := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	stick = SabotGait.shape(raw)
	var keys := Vector2(_keys(KEY_A, KEY_D), _keys(KEY_S, KEY_W))
	if keys != Vector2.ZERO: stick = keys.normalized()
	var side := clampf(SabotGait.shape(Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), 0)).x + _keys(KEY_LEFT, KEY_RIGHT), -1, 1)
	var tilt := clampf(SabotGait.shape(Vector2(0, Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))).y + _keys(KEY_DOWN, KEY_UP), -1, 1)
	# Free cam: the right stick orbits the bot instead of turning it. The left stick still walks.
	turn = 0.0 if free_cam else side
	orbit = orbit.lerp(Vector2(side * 2.4, tilt * 1.5) if free_cam else Vector2(0, tilt * 0.8), 1.0 - exp(-dt * 10.0))
	cam_tilt = clampf(cam_tilt + orbit.y * dt, 0.04, 1.5)
	var zoom := float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP)) + _keys(KEY_E, KEY_Q)
	dist = clampf(dist * exp(zoom * dt * 1.2), 5.0, 40.0)
	if free_cam: cam_yaw = wrapf(cam_yaw - orbit.x * dt, -PI, PI)
	else: cam_yaw = lerp_angle(cam_yaw, gait.yaw, 1.0 - exp(-dt * 4.0))   # glides back behind him
	place_camera()
	show_info()

func show_info() -> void:
	var worst := 0.0; var who := ""
	for l: String in SabotGait.LEGS:
		var a: Dictionary = rig.angles[l]; var lim: Dictionary = rig.rig.leg_limits_deg
		for p: Array in [["yaw", "yaw", "hip"], ["raise", "femur_raise", "upper leg"], ["knee", "knee_out", "knee"]]:
			var v: float = a[p[0]]; var q: Array = lim[p[1]]
			var u: float = v / q[1] if v > 0 else v / q[0]
			if u > worst: worst = u; who = l + " " + p[2]
	info.text = ("FREE CAM: right stick orbits\n" if free_cam else "") + "%s, %.1f cm/s\nStick %d%% at %d°, turn %d%%\nHardest-working joint: %s, %d%% of its limit" % [feel.capitalize(), gait.vel.length() * 10, roundi(stick.length() * 100), roundi(rad_to_deg(atan2(stick.x, stick.y))), roundi(turn * 100), who, roundi(worst * 100)]

func draw_robot() -> void:
	rig.body.global_transform = gait.body_transform()
	for l: String in SabotGait.LEGS: rig.set_foot(l, gait.feet[l])

func place_camera() -> void:
	var at := rig.body.get_global_transform_interpolated().origin   # smooth on any monitor refresh rate
	var t := Vector3(at.x, at.y + 1.2 - gait.height, at.z)
	var back := Basis(Vector3.UP, cam_yaw) * Vector3(0, sin(cam_tilt), cos(cam_tilt))
	cam.position = t + back * camera_room(t, back)
	cam.look_at(t)

## How far back the camera may sit. Scenes with walls shorten it.
func camera_room(_from: Vector3, _back: Vector3) -> float: return dist
