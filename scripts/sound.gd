class_name Sound
extends RefCounted
## Every sound setting in one table. A line here makes the slider, the saved value and, for a volume, its own channel.

const FILE := "user://sound.json"
## [key, name in the menu, default 0..1]. The first group are channels: "Master" is everything together.
const VOLUMES := [
	["Master", "Everything", 0.8], ["Cannon", "Cannon", 0.9], ["Motors", "Cannon motors", 0.6], ["Impacts", "Impacts", 0.8], ["Tanks", "Enemy tanks", 0.7],
	["Steps", "Footsteps", 0.6], ["Servos", "Leg servos", 0.35], ["Interface", "Menu and clicks", 0.6],
]
const SHOT := [["crack", "Crack", 0.8], ["boom", "Boom", 0.8], ["clunk", "Breech clunk", 0.8], ["tail", "Rumble", 0.8]]
static var keep := true       # tests turn this off
static var style := "howitzer"
static var _v := {}
static var _duck := 0.0

static func setup() -> void:
	if not _v.is_empty(): return
	reset()
	if keep and FileAccess.file_exists(FILE):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if d is Dictionary:
			for k: String in _v: if d.get(k) is float: _v[k] = clampf(d[k], 0.0, 1.0)
			if ShotSound.STYLES.has(d.get("style", "")): style = d.style
	for c: Array in VOLUMES:
		if AudioServer.get_bus_index(c[0]) < 0:
			AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, c[0])
	var limit := AudioEffectHardLimiter.new(); limit.ceiling_db = -0.5; AudioServer.add_bus_effect(0, limit)   # loud moments never crackle
	_apply()

static func reset() -> void:
	style = "howitzer"
	for c: Array in VOLUMES + SHOT: _v[c[0]] = c[2]

static func value(k: String) -> float: return _v[k]
static func change(k: String, to: float) -> void: _v[k] = clampf(snappedf(to, 0.01), 0.0, 1.0); _apply()

static func save() -> void:
	if not keep: return
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f: var d := _v.duplicate(); d.style = style; f.store_string(JSON.stringify(d))

## Slider position to decibels. Squared, so the middle of the slider also sounds like about half.
static func db(k: String) -> float: return linear_to_db(maxf(_v[k] * _v[k], 0.00001))

## Everything else dips for a moment when the cannon fires, which makes the shot feel bigger.
static func duck() -> void: _duck = 1.0
static func tick(dt: float) -> void:
	if _duck > 0.0: _duck = maxf(_duck - dt / 0.45, 0.0); _apply()

static func _apply() -> void:
	for c: Array in VOLUMES:
		var i := AudioServer.get_bus_index(c[0])
		if i < 0: continue
		AudioServer.set_bus_mute(i, _v[c[0]] <= 0.0)
		AudioServer.set_bus_volume_db(i, db(c[0]) - (9.0 * _duck if c[0] in ["Motors", "Steps", "Servos", "Impacts"] else 0.0))

## A looping copy of a sound.
static func loop(path: String) -> AudioStreamWAV:
	var w: AudioStreamWAV = load(path).duplicate()
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = int(w.get_length() * w.mix_rate); return w
