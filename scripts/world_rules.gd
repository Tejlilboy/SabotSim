class_name WorldRules
extends RefCounted
## What the physics panel can change about the world. Read by loose objects, gels, fans and blasts.

static var wind := Vector3.ZERO      ## world units per second, already slowed for soft gravity

## Soft gravity is slow motion, so knocks, blasts and air have to be slowed by the same share. Never quite zero, or nothing would move without gravity.
static func pace(pull: float) -> float: return sqrt(clampf(pull / 98.1, 0.1, 2.0))
