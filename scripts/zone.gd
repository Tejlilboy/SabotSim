class_name Zone
extends Node3D
## Base for every zone: building blocks, loose objects, machines, reset, and things Sabot can do there.
## A new zone extends this, fills in build(), and gets one line in Sandbox.ZONES.

const STONE := Color(0.42, 0.43, 0.45)
const DARK := Color(0.30, 0.31, 0.33)
const RED := Color(0.70, 0.20, 0.18)
const PALE := Color(0.86, 0.86, 0.84)
var player: SabotPlayer
var _loose := []         # [body, where it started]
var _machines := []
var _to_rest := []       # just placed: put to sleep once all their neighbours are there too
var _rest_ticks := 0

func build() -> void: pass
## Line shown at the top of the screen while he is here.
func status() -> String: return ""
## What the A button does right now: {"text", "call"}, or empty.
func action() -> Dictionary: return {}
func zone_tick(_dt: float) -> void: pass
func reset_zone() -> void: reset_objects()

func reset_objects() -> void:
	Debris.clear()
	for o: Array in _loose: o[0].put_back(); _to_rest.append(o[0])
	_rest_ticks = 0
	for m: Machine in _machines: m.reset()

## Sabot's position inside this zone.
func here() -> Vector3: return to_local(player.gait.pos)

func _process(_dt: float) -> void: pass

func _physics_process(_dt: float) -> void:
	if _to_rest.is_empty(): return
	# the engine only accepts this once the objects have been through a step together, so ask a few ticks in a row
	for b: PropBody in _to_rest: PhysicsServer3D.body_set_state(b.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, true)
	_rest_ticks += 1
	if _rest_ticks >= 3: _to_rest.clear(); _rest_ticks = 0

func _solid(mesh: Mesh, shape: Shape3D, at: Transform3D, color: Color, seen := true) -> void:
	var b := StaticBody3D.new(); b.collision_layer = Props.WORLD; b.collision_mask = 0; b.transform = at
	var pm := PhysicsMaterial.new(); pm.friction = 0.7; b.physics_material_override = pm
	var c := CollisionShape3D.new(); c.shape = shape; b.add_child(c)
	if seen:
		var m := MeshInstance3D.new(); m.mesh = mesh
		var mat := StandardMaterial3D.new(); mat.albedo_color = color; mat.roughness = 0.95; m.material_override = mat; b.add_child(m)
	add_child(b)

func _box(size: Vector3, at: Vector3, color := STONE, seen := true, turned := Vector3.ZERO) -> void:
	var m := BoxMesh.new(); m.size = size
	var s := BoxShape3D.new(); s.size = size
	_solid(m, s, Transform3D(Basis.from_euler(turned), at), color, seen)

## Wedge that climbs toward -Z, or toward +Z when flipped.
func _ramp(w: float, h: float, length: float, at: Vector3, flip := false) -> void:
	var m := PrismMesh.new(); m.size = Vector3(length, h, w); m.left_to_right = 1.0
	_solid(m, m.create_convex_shape(), Transform3D(Basis(Vector3.UP, -PI / 2 if flip else PI / 2), at + Vector3(0, h / 2, 0)), STONE)

func _sign(text: String, at: Vector3, size := 1.0, turned := 0.0, color := PALE) -> Label3D:
	var l := Label3D.new(); l.text = text; l.font = load("res://fonts/ChakraPetch.ttf"); l.font_size = 96; l.pixel_size = 0.006 * size; l.outline_size = 14; l.outline_modulate = Color(0.1, 0.1, 0.12, 0.7); l.modulate = color
	l.double_sided = false; l.position = at; l.rotation.y = turned; add_child(l); return l

## Short text that floats up from a hit and fades.
func _pop(text: String, at: Vector3, color := PALE) -> void:
	var l := _sign(text, to_local(at), 0.9, 0.0, color); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true
	var t := create_tween().set_parallel(); t.tween_property(l, "position:y", l.position.y + 1.2, 1.1); t.tween_property(l, "modulate:a", 0.0, 1.1).set_delay(0.3); t.tween_property(l, "outline_modulate:a", 0.0, 1.1).set_delay(0.3)
	t.chain().tween_callback(l.queue_free)

## Placed objects rest until touched, so stacks do not shift by themselves. Pass false for one that should fall.
func _drop(kind: String, at: Vector3, resting := true) -> PropBody:
	var b := Props.make(kind)
	b.position = at + Vector3(0, Props.height(kind) / 2 + 0.003, 0)
	add_child(b); b.home = b.global_transform; _loose.append([b, b.transform])
	if resting: _to_rest.append(b); _rest_ticks = 0
	return b

