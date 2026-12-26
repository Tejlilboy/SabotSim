class_name Plate
extends AnimatableBody3D
## Falls back when hit, dings, waits, stands up again.

const DOWN_FOR := 3.0
var angle := 0.0        # radians, 0 = upright
var knocked := false
signal struck
var _speed := 0.0
var _wait := 0.0

func _ready() -> void: sync_to_physics = false

func hit_by_gel(at: Vector3, impulse: Vector3) -> void:
	HitSounds.play(self, "steel", at, 60.0)
	struck.emit()
	if not knocked: knocked = true; _wait = DOWN_FOR; _speed = clampf(impulse.length() * 30.0, 2.0, 9.0)

func stand() -> void: knocked = false; angle = 0.0; _speed = 0.0; rotation.x = 0.0

func _physics_process(dt: float) -> void:
	if knocked:
		if angle < 1.45:
			_speed += sin(angle + 0.1) * 14.0 * dt; angle = minf(angle + _speed * dt, 1.45)
		else:
			_wait -= dt
			if _wait <= 0.0: knocked = false
	elif angle > 0.0: angle = maxf(angle - 1.6 * dt, 0.0)
	else: return
	rotation.x = -angle
