class_name MovingPart
extends RigidBody3D
## The moving part of a machine. Sounds like its material when hit.

var material := "steel"
signal struck
func hit_by_gel(at: Vector3, _impulse: Vector3) -> void:
	HitSounds.play(self, material, at, 40.0); struck.emit()
