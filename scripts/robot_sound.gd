class_name RobotSound
extends Node3D
## The noises Sabot makes himself: cannon motors, footsteps and leg servos.

var _whine := _voice("motor_whine", "Motors")
var _hum := _voice("motor_hum", "Motors")
var _servo := _voice("servo_loop", "Servos")
var _feet := {}
var _was := 0.0
var _push := 0.0      # how hard the wheels are speeding up
var _dip := 0.0
var _angles := {}
var _busy := 0.0

func _voice(file: String, bus: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new(); p.stream = Sound.loop("res://sounds/%s.wav" % file); p.bus = bus; p.unit_size = 16.0; p.volume_db = -60.0; add_child(p); return p

func _ready() -> void:
	for l: String in SabotGait.LEGS:
		var p := AudioStreamPlayer3D.new(); p.bus = "Steps"; p.unit_size = 16.0; add_child(p); _feet[l] = {"p": p, "air": false}

func shot() -> void: _dip = 1.0

func silence() -> void:
	for p: Node in get_children(): p.stop()

## A clear whine while spinning up, then only a quiet hum. Each shot loads the motors for a moment.
func wheels(speed: float, dt: float) -> void:
	_push = lerpf(_push, clampf((speed - _was) / dt * 0.6, 0.0, 1.0), 1.0 - exp(-dt * (30.0 if speed > _was else 7.0))); _was = speed
	_dip = maxf(_dip - dt / 0.22, 0.0)
	var s := speed * (1.0 - 0.10 * _dip)
	_level(_whine, 0.30 * _push + 0.06 * speed * (1.0 - speed) + 0.03 * _dip * speed, 0.3 + 0.75 * s)
	_level(_hum, 0.06 * speed, 0.45 + 0.55 * s)

func _level(p: AudioStreamPlayer3D, loud: float, pitch: float) -> void:
	if loud < 0.003:
		if p.playing: p.stop()
		return
	if not p.playing: p.play(randf() * 1.5)
	p.volume_db = linear_to_db(loud); p.pitch_scale = maxf(pitch, 0.1)

func legs(gait: SabotGait, rig: SabotRig, dt: float, arm_speed := 0.0) -> void:
	var moved := 0.0
	for l: String in SabotGait.LEGS:
		var a: Dictionary = rig.angles[l]; var b: Dictionary = _angles.get(l, a)
		moved += absf(a.yaw - b.yaw) + absf(a.raise - b.raise) + absf(a.knee - b.knee); _angles[l] = a
		var f: Dictionary = _feet[l]; var air: bool = gait.air[l]
		if f.air and not air:
			var p: AudioStreamPlayer3D = f.p; p.global_position = gait.feet[l]
			p.stream = load("res://sounds/step_%d.wav" % randi_range(1, 4)); p.pitch_scale = randf_range(0.9, 1.1); p.volume_db = randf_range(-9.0, -6.0); p.play()
		f.air = air
	# degrees per second over all twelve joints
	_busy = lerpf(_busy, clampf(moved / dt / 1500.0 + arm_speed / 500.0, 0.0, 1.0), 1.0 - exp(-dt * 18.0))
	_level(_servo, 0.30 * _busy if _busy > 0.015 else 0.0, 0.7 + 0.5 * _busy)
