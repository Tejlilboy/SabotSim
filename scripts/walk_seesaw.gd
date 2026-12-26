class_name WalkSeesaw
extends AnimatableBody3D
## A seesaw strong enough to walk on. It tips toward the side Sabot stands on.

const LENGTH := 10.0
const WIDTH := 5.0
const PIVOT := 0.6
var zone: Zone
var angle := 0.115
var _speed := 0.0

func _init() -> void:
	collision_layer = Props.WORLD; collision_mask = 0; sync_to_physics = false
	Machines.box(self, Vector3(WIDTH, 0.12, LENGTH), Vector3.ZERO, Color(0.70, 0.54, 0.35))
	rotation.x = angle

func _physics_process(dt: float) -> void:
	var p := to_local(zone.player.gait.pos)
	var on := absf(p.x) < WIDTH / 2 + 0.5 and absf(p.z) < LENGTH / 2 + 0.5
	if on: _speed += clampf(p.z, -3.0, 3.0) * 0.16 * dt
	_speed = clampf(_speed * exp(-1.2 * dt), -0.16, 0.16)
	var a := clampf(angle + _speed * dt, -0.115, 0.115)
	if a == angle: _speed = 0.0; return
	angle = a; rotation.x = a
