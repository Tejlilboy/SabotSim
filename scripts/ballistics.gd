class_name Ballistics
extends RefCounted
## One flight step, used by both the real shot and the predicted landing marker. Scene-free. Units: 1 = 10 cm.

## Air drag per unit travelled, for a sphere.
static func drag(diameter_mm: float, mass_g: float, cd: float) -> float:
	var r := diameter_mm * 0.0005
	return 0.5 * 1.2 * cd * PI * r * r / (mass_g * 0.001) * 0.1

## Returns [movement this step, new velocity].
static func step(v: Vector3, dt: float, gravity: float, k: float, wind := Vector3.ZERO) -> Array:
	var air := v - wind
	var v2 := wind + air / (1.0 + k * air.length() * dt) + Vector3.DOWN * gravity * dt      # exact for drag, so slow motion lands in the same place
	return [(v + v2) * 0.5 * dt, v2]
