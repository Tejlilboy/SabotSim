class_name RailMachine
extends Machine
## Carries its plate from side to side. It keeps moving while the plate is down.

var reach := 3.0
var speed := 1.0
var _t := 0.0

func _physics_process(dt: float) -> void:
	_t += dt * speed / reach
	plate.position.x = sin(_t) * reach
