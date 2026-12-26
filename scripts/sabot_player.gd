class_name SabotPlayer
extends Node3D
## Sabot with a driver: input, walk and fire modes, both cameras.

enum Mode { WALK, FIRE, ARM }
const SIT := 0.40          # units the body sinks before the arm works
const AIM_LOW := -12.0     # degrees. The gun does 0..25, the body leans for the rest
const AIM_HIGH := 44.0
var rig := SabotRig.new()
var gait: SabotGait
var body := SabotBody.new()
var gun := SabotGun.new()
var arm := SabotArm.new()
var arm_fitted := false    ## which tool is on the mount
var sit := 0.0             ## 0 standing, 1 sitting with the leg servos off
var slow := 1.0            ## below 1 in mud: shorter, slower steps
var squeeze := 0.0         ## claw: +1 closes, -1 opens
var cam := Camera3D.new()          ## main view
var inset_view := SubViewport.new()
var inset_cam := Camera3D.new()
var mode := Mode.WALK
var stick := Vector2.ZERO
var turn := 0.0
var tilt := 0.0
var spin := false
var fire := false
var aim := 0.0             ## barrel degrees above the hull's own level
var swapped := false
var free_cam := false
var show_arc := true
var skin := "camo"
var feel := "real"
var prediction := {}
var shake := 0.0           ## 0..1, the camera trembles after a hit
var cam_yaw := 0.0
var cam_tilt := 0.32
var dist := 11.0
var _orbit := Vector2.ZERO
var _arm_view := 0.0
var _can_sink := true
var _fire_view := 0.0      # 0 walk camera, 1 behind the gun
var _fire_look := Basis.IDENTITY
var _fire_at := Vector3.ZERO
var _mouse := Vector2.ZERO
var _aim_speed := 0.0
var _click := AudioStreamPlayer.new()
var noises: RobotSound

func _ready() -> void:
	Sound.setup(); noises = RobotSound.new()
	add_child(rig); rig.load_skin(skin); rig.set_attachment(false)
	gait = SabotGait.new(rig.rig)
	add_child(gun); gun.setup(rig)
	add_child(noises); gun.shot.connect(noises.shot)
	gun.shot.connect(func() -> void: if Settings.on("rumble"): Input.start_joy_vibration(0, 0.3, 0.9, 0.12))
	_pose_robot()
	add_child(body); body.setup(rig, gait)
	add_child(arm); arm.setup(rig, body._hull); arm.grabbed.connect(func() -> void: HitSounds.play(self, "wood", arm.grip().origin, 12.0); if Settings.on("rumble"): Input.start_joy_vibration(0, 0.25, 0.0, 0.08))
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.make_current()
	inset_view.msaa_3d = Viewport.MSAA_4X; inset_view.size = Vector2i(400, 225); inset_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	inset_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	inset_view.add_child(inset_cam); add_child(inset_view); inset_cam.make_current()
	WorldLook.add_ink(cam, 11); WorldLook.add_ink(inset_cam, 12)
	_click.stream = load("res://sounds/mode_switch.wav"); _click.volume_db = -10; _click.bus = "Interface"; add_child(_click)

func place(p: Vector3, heading: float) -> void:
	gait._y = p.y; gait.reset(p, heading)
	mode = Mode.WALK; aim = 0.0; cam_yaw = heading; sit = 0.0; arm.drop(); arm.stow()
	rig.set_gun(0.0); _pose_robot(); body.follow(); rig.reset_physics_interpolation()

func set_skin(s: String) -> void:
	skin = s; rig.load_skin(s); rig.set_attachment(arm_fitted); rig.set_gun(clampf(aim, 0, 25)); _pose_robot(); rig.reset_physics_interpolation()

## Swaps cannon and gripper arm. They share one mount, so only one is ever on.
func set_tool(with_arm: bool) -> void:
	if with_arm == arm_fitted: return
	if mode != Mode.WALK or sit > 0.0: place(gait.pos, gait.yaw)
	arm_fitted = with_arm; rig.set_attachment(with_arm); arm.fit(with_arm); body.fit(with_arm); _click.play()

func toggle_mode() -> void:
	mode = (Mode.ARM if arm_fitted else Mode.FIRE) if mode == Mode.WALK else Mode.WALK
	_can_sink = true
	aim = 0.0; _mouse = Vector2.ZERO; _click.play()

func _pose_robot() -> void:
	rig.body.global_transform = Transform3D(Basis.IDENTITY, Vector3.DOWN * SIT * smoothstep(0.0, 1.0, sit)) * gait.body_transform() * Transform3D(Basis(Vector3.RIGHT, gun.kick * 0.22), Vector3(0, 0, gun.kick))
	for l: String in SabotGait.LEGS: rig.set_foot(l, gait.feet[l])
	if arm_fitted: arm.pose()

func _physics_process(dt: float) -> void:
	if mode == Mode.FIRE:
		if gait.is_walking(): gait.update(dt, Vector2.ZERO, 0.0)   # finish the step first, then plant
		else:
			var t := turn
			if t == 0.0 and _mouse.x != 0.0:
				t = clampf(_mouse.x / (gait.max_turn * dt * 12.0), -1.0, 1.0)
			var y := gait.yaw
			gait.aim(dt, t, deg_to_rad(aim - clampf(aim, 0.0, 25.0)))
			if turn == 0.0: _mouse.x = move_toward(_mouse.x, 0.0, absf(gait.yaw - y))
			_aim_speed = move_toward(_aim_speed, tilt * 30.0, 160.0 * dt)
			aim += _aim_speed * dt
			if _mouse.y != 0.0:
				var d := clampf(_mouse.y * 10.0 * dt, -60.0 * dt, 60.0 * dt); aim += d; _mouse.y -= d
			aim = clampf(aim, AIM_LOW, AIM_HIGH)
	elif mode == Mode.ARM:
		if gait.is_walking(): gait.update(dt, Vector2.ZERO, 0.0)
		elif not gait.is_square(): gait.aim(dt, 0.0, 0.0, true)
		elif sit < 1.0 and _can_sink: _sink(dt)
		elif not arm.ready_to_work: arm.unfold(dt)
		else: arm.drive(Vector4(_fine(stick.x), _fine(stick.y), _fine(tilt), _fine(turn)), dt)
	elif sit > 0.0 or not arm.home:       # fold the arm, then stand up, then walk
		if not arm.home: arm.tuck(dt)
		else: sit = maxf(sit - dt / 0.9, 0.0)
	else:
		aim = move_toward(aim, 0.0, 60.0 * dt)
		if gait.is_walking() or gait.is_square(): gait.update(dt, stick * slow, turn * slow)
		else: gait.aim(dt, 0.0, 0.0, true)     # bring the feet back under the hull first
	rig.set_gun(aim)
	_pose_robot(); body.follow()
	if arm_fitted: arm.work_claw(squeeze if mode == Mode.ARM and arm.ready_to_work else 0.0, dt); arm.carry()
	gun.tick(dt, mode == Mode.FIRE and spin, mode == Mode.FIRE and fire and not gait.is_walking())
	noises.global_position = rig.body.global_position; noises.wheels(gun.wheels, dt); noises.legs(gait, rig, dt, arm.speed if arm_fitted else 0.0); Sound.tick(dt)

## Lowers the body over the standing feet. On rough ground he stops where a leg would run out of reach.
func _sink(dt: float) -> void:
	var was := sit; sit = minf(sit + dt / 0.9, 1.0); _pose_robot()
	for l: String in SabotGait.LEGS: if not rig.angles[l].ok: sit = was; _can_sink = false; return

static func _fine(v: float) -> float: return signf(v) * pow(absf(v), 1.5)

## For tests and for leaving: stops every sound he is making.
func quiet() -> void: _click.stop(); noises.silence(); gun.sound.silence()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and mode == Mode.FIRE and not free_cam and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse += Vector2(e.relative.x * 0.0016, -e.relative.y * 0.09 * aim_way()) * aim_speed()
		_mouse = _mouse.clamp(Vector2(-0.5, -25), Vector2(0.5, 25))
	if e.is_echo() or not e.is_pressed(): return
	var b: int = e.button_index if e is InputEventJoypadButton else -1
	var k: int = e.physical_keycode if e is InputEventKey else 0
	if b == JOY_BUTTON_LEFT_SHOULDER or k == KEY_SPACE: toggle_mode()
	elif b == JOY_BUTTON_Y or k == KEY_Q: swapped = not swapped
	elif b == JOY_BUTTON_RIGHT_STICK or k == KEY_V: free_cam = not free_cam
	elif b == JOY_BUTTON_X or k == KEY_F: feel = "arcade" if feel == "real" else "real"; gait.set_feel(feel)
	elif b == JOY_BUTTON_LEFT_STICK or k == KEY_H: gun.heavy = not gun.heavy
	elif b == JOY_BUTTON_B or k == KEY_T: gun.reload()
	elif k == KEY_C: set_skin("redwhite" if skin == "camo" else "camo")
	elif k == KEY_K: set_tool(not arm_fitted)
	elif k == KEY_L: show_arc = not show_arc

static func aim_speed() -> float: return 0.4 + 1.2 * float(Settings.value("aim_speed"))
static func aim_way() -> float: return -1.0 if Settings.on("invert") else 1.0

func _keys(neg: Key, plus: Key) -> float:
	return float(Input.is_physical_key_pressed(plus)) - float(Input.is_physical_key_pressed(neg))

func read_input() -> void:
	stick = SabotGait.shape(Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)))
	var keys := Vector2(_keys(KEY_A, KEY_D), _keys(KEY_S, KEY_W))
	if keys != Vector2.ZERO: stick = keys.normalized()
	var r := Vector2(SabotGait.shape(Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), 0)).x, -SabotGait.shape(Vector2(0, Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))).y)
	if mode == Mode.FIRE and not free_cam: r = Vector2(signf(r.x) * pow(absf(r.x), 1.7), signf(r.y) * pow(absf(r.y), 1.7))   # finer near the middle, for aiming
	r += Vector2(_keys(KEY_LEFT, KEY_RIGHT), _keys(KEY_DOWN, KEY_UP))
	r = r.clamp(-Vector2.ONE, Vector2.ONE)
	if mode == Mode.FIRE and not free_cam: r *= aim_speed() * Vector2(1, aim_way())
	turn = 0.0 if free_cam else clampf(r.x, -1.0, 1.0)
	tilt = 0.0 if free_cam else r.y
	var pull := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	fire = pull > 0.85 or (captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) or Input.is_physical_key_pressed(KEY_ENTER)
	spin = fire or pull > 0.15 or (captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	squeeze = clampf(maxf(pull, float(captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))) - maxf(Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT), float(captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))), -1.0, 1.0)
	if absf(squeeze) < 0.08: squeeze = 0.0
	_look = r

var _look := Vector2.ZERO
func _process(dt: float) -> void:
	read_input()
	update_views(dt)

func update_views(dt: float) -> void:
	var orbiting := free_cam or mode == Mode.WALK
	_orbit = _orbit.lerp(Vector2(_look.x * 2.4 if free_cam else 0.0, -_look.y * (1.5 if free_cam else 0.8) if orbiting else 0.0), 1.0 - exp(-dt * 10.0))
	cam_tilt = clampf(cam_tilt + _orbit.y * dt, 0.04, 1.5)
	var zoom := float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP)) + _keys(KEY_E, KEY_R)
	dist = clampf(dist * exp(zoom * dt * 1.2), 5.0, 40.0)
	if free_cam: cam_yaw = wrapf(cam_yaw - _orbit.x * dt, -PI, PI)
	else: cam_yaw = lerp_angle(cam_yaw, gait.yaw, 1.0 - exp(-dt * 4.0))

	var third := _third_person(dt); shake = maxf(shake - dt * 2.2, 0.0)
	if shake > 0.0: third = third.translated_local(Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.14 * shake * shake)
	var sense := arm.camera_view() if arm_fitted else rig.node("sense_cam").get_global_transform_interpolated().orthonormalized()
	_aim_camera(cam, sense if swapped else third, swapped)
	_aim_camera(inset_cam, third if swapped else sense, not swapped)
	if mode == Mode.FIRE: prediction = gun.predict(rig.node("muzzle").get_global_transform_interpolated())
	else: prediction = {}

## A point straight ahead of the barrel, as far away as the thing it is about to hit.
func barrel_point() -> Vector3:
	var m := rig.node("muzzle").get_global_transform_interpolated()
	return m.origin - m.basis.z.normalized() * (clampf(prediction.metres * 10.0, 15.0, 400.0) if prediction.get("hit", false) else 400.0)

func _aim_camera(c: Camera3D, at: Transform3D, is_sense: bool) -> void:
	c.keep_aspect = Camera3D.KEEP_WIDTH if is_sense else Camera3D.KEEP_HEIGHT
	c.fov = 62.0 if is_sense else 38.0
	c.near = 0.05
	c.global_transform = at

func _third_person(dt: float) -> Transform3D:
	var at := rig.body.get_global_transform_interpolated().origin
	var t := Vector3(gait.pos.x, at.y + 1.2 - gait.height, gait.pos.z) if gait.pitch != 0.0 else Vector3(at.x, at.y + 1.2 - gait.height, at.z)
	var back := Basis(Vector3.UP, cam_yaw) * Vector3(0, sin(cam_tilt), cos(cam_tilt))
	var walk := Transform3D(Basis.looking_at(-back), t + back * _room(t, back, dist))
	# behind and slightly above the gun, looking where it points
	var hull := gait.body_transform()
	var ahead := -(hull.basis * Basis(Vector3.RIGHT, deg_to_rad(clampf(aim, 0, 25)))).z
	var root := hull * Vector3(0, 1.9, 0)
	var ease := 1.0 - exp(-dt * 14.0)
	if _fire_view < 0.001: _fire_look = Basis.looking_at(ahead); _fire_at = root
	_fire_look = Basis(_fire_look.get_rotation_quaternion().slerp(Basis.looking_at(ahead).get_rotation_quaternion(), ease))
	_fire_at = _fire_at.lerp(root, ease)
	_fire_view = move_toward(_fire_view, 1.0 if mode == Mode.FIRE and not free_cam else 0.0, dt / 0.6)
	_arm_view = move_toward(_arm_view, 1.0 if mode == Mode.ARM and not free_cam else 0.0, dt / 0.8)
	if _arm_view > 0.0: return walk.interpolate_with(_over_the_arm(ease), smoothstep(0.0, 1.0, _arm_view))
	if _fire_view <= 0.0: return walk
	# the camera itself rises and sinks less than the barrel, and looks a little down, so Sabot stays in the picture
	var e := _fire_look.get_euler()
	var off := Basis.from_euler(Vector3(e.x * 0.3, e.y, 0)) * Vector3(0, 0.27, 1.0).normalized()
	var behind := Transform3D(_fire_look * Basis(Vector3.RIGHT, deg_to_rad(-9.0)), _fire_at + off * _room(_fire_at, off, 8.0 * dist / 11.0))
	return walk.interpolate_with(behind, smoothstep(0.0, 1.0, _fire_view))

## For arm work: close, from above and a little to the side, so depth is easy to judge.
var _arm_look := Vector3.INF
var _arm_yaw := 0.0
var _arm_wide := 0.0
var arm_side := 1.05 ## arm camera: how far round to his left, and how high (radians)
var arm_high := 1.0
func _over_the_arm(ease: float) -> Transform3D:
	var hand := rig.node("grip_point").get_global_transform_interpolated().origin
	var root := rig.body.get_global_transform_interpolated().origin
	# from the side, so the arm does not hide its own claw. On a lever: wide and from behind, to see what the crane does
	var wide := 1.0 if arm.handle else 0.0; _arm_wide = lerpf(_arm_wide, wide, ease * 0.15)
	var want := root.lerp(hand, 0.85).lerp(root + Basis(Vector3.UP, gait.yaw) * Vector3(0, 1.0, -4.5), _arm_wide) - Vector3(0, 0.25, 0)
	var yaw := gait.yaw + deg_to_rad(arm.angles.swivel) * 0.45 - lerpf(arm_side, 0.25, _arm_wide)
	if _arm_view < 0.05 or _arm_look == Vector3.INF: _arm_look = want; _arm_yaw = yaw
	_arm_look = _arm_look.lerp(want, ease * 0.35); _arm_yaw = lerp_angle(_arm_yaw, yaw, ease * 0.25)
	var back := Basis(Vector3.UP, _arm_yaw) * Vector3(0, sin(lerpf(arm_high, 0.5, _arm_wide)), cos(lerpf(arm_high, 0.5, _arm_wide)))
	return Transform3D(Basis.looking_at(-back), _arm_look + back * (1.6 + _room(_arm_look + back * 1.6, back, lerpf(6.0, 12.5, _arm_wide) * dist / 11.0 - 1.6))) # start above the bench, or a bin right by the claw pulls the camera in

func _room(from: Vector3, back: Vector3, want: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, from + back * (want + 0.4), Props.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return maxf(from.distance_to(hit.position) - 0.4, 0.5) if hit else want
