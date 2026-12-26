class_name Flap
extends AnimatableBody3D
## A hinged panel: a bridge, a trapdoor, a gate. Falls from one angle to the other with a small bounce, and can be put back.

var from := 0.0           ## angle at the start, radians around its own X
var till := 0.0           ## angle once it has dropped
var base := Basis.IDENTITY
var falling := false
var done := 0.0           ## 0 at the start, 1 all the way
var blocked := Callable() ## optional: returns true while something is in the way
var _speed := 0.0

func _init() -> void: collision_layer = Props.WORLD; collision_mask = 0; sync_to_physics = false

func set_off() -> void: falling = true
func put_back() -> void: falling = false; done = 0.0; _speed = 0.0; _turn(); reset_physics_interpolation()
func _turn() -> void: basis = base * Basis(Vector3.RIGHT, lerpf(from, till, done))

func _physics_process(dt: float) -> void:
	if not falling: return
	if blocked and blocked.call(): _speed = 0.0; return
	_speed += 3.2 * dt; done += _speed * dt
	if done >= 1.0:
		done = 1.0
		if _speed > 0.5: HitSounds.play(self, "wood", global_position, _speed * 25.0); _speed *= -0.25
		else: falling = false
	_turn()
