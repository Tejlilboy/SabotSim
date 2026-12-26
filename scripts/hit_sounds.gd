class_name HitSounds
extends RefCounted
## Impact sounds by material. A small pool, so a falling stack does not turn into noise.

const VOICES := 14
static var _pool: Array = []
static var _next := 0
static var _last := 0
static var _streams := {}

## Sounds stay loaded once used, instead of being read from disk again for every hit.
static func stream(name: String) -> AudioStream:
	if not _streams.has(name): _streams[name] = load("res://sounds/%s.wav" % name)
	return _streams[name]

static func play(from: Node, material: String, at: Vector3, speed: float, breaking := false) -> void:
	var now := Time.get_ticks_msec()
	if not breaking and now - _last < 25: return
	_last = now
	var m: Dictionary = Props.MATERIALS[material]
	var root := from.get_tree().root
	_pool = _pool.filter(func(p: Variant) -> bool: return is_instance_valid(p))
	if _pool.size() < VOICES:
		var n := AudioStreamPlayer3D.new(); n.unit_size = 14.0; n.bus = "Impacts"; root.add_child(n); _pool.append(n)
	_next = (_next + 1) % _pool.size()
	var p: AudioStreamPlayer3D = _pool[_next]
	var name: String = m.break_sound if breaking and m.has("break_sound") else m.sound
	p.stream = stream("%s_%d" % [name, randi_range(1, 2)])
	p.volume_db = m.loud + clampf(linear_to_db(speed / 25.0), -22.0, 6.0) + (8.0 if breaking else 0.0)
	p.pitch_scale = randf_range(0.9, 1.1); p.global_position = at; p.play()

static func silence() -> void:
	for p: Variant in _pool: if is_instance_valid(p): p.queue_free()
	_pool.clear(); _streams.clear()
