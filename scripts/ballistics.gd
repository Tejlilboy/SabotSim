class_name Ballistics
extends RefCounted
## One flight step, used by both the real shot and the predicted landing marker. Scene-free. Units: 1 = 10 cm.

## Air drag per unit travelled, for a sphere.
static func drag(diameter_mm: float, mass_g: float, cd: float) -> float:
	var r := diameter_mm * 0.0005
	return 0.5 * 1.2 * cd * PI * r * r / (mass_g * 0.001) * 0.1

## Returns [movement this step, new velocity].
static func step(v: Vector3, dt: float, gravity: float, k: float) -> Array:
	var v2 := v + (Vector3.DOWN * gravity - v * v.length() * k) * dt
	return [(v + v2) * 0.5 * dt, v2]
