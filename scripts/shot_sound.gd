class_name ShotSound
extends Node
## One cannon shot = crack + boom + clunk + rumble, each with its own volume and a random take.

## Folder of choices: add a line here and shot_<key>_<layer>_<take>.wav files, and it shows up in the menu.
const STYLES := {"howitzer": "Field howitzer", "tank": "Tank gun", "scaled": "Scaled-down howitzer"}
const LAYERS := {"crack": [4, -1.0], "boom": [4, 2.0], "clunk": [3, -9.0]}   # takes, loudness
const TAIL := [3, -4.0]
var _players := {}
var _tails := []
var _turn := 0
var _last := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # so the menu can play a test shot
	for l: String in LAYERS:
		var p := AudioStreamPlayer.new(); p.bus = "Cannon"; p.max_polyphony = 4; add_child(p); _players[l] = p
	for i in 2:
		var p := AudioStreamPlayer.new(); p.bus = "Cannon"; add_child(p); _tails.append(p)

func _take(layer: String, takes: int) -> AudioStream:
	var n := randi_range(1, takes)
	if n == _last.get(layer, 0): n = n % takes + 1      # never the same one twice in a row
	_last[layer] = n
	return load("res://sounds/shot_%s_%s_%d.wav" % [Sound.style, layer, n])

func fire(heavy := false) -> void:
	var pitch := randf_range(0.96, 1.04) * (0.84 if heavy else 1.0)
	for l: String in LAYERS:
		var p: AudioStreamPlayer = _players[l]
		p.stream = _take(l, LAYERS[l][0]); p.volume_db = LAYERS[l][1] + Sound.db(l) + randf_range(-1.0, 0.5); p.pitch_scale = pitch * randf_range(0.98, 1.02)
		if Sound.value(l) > 0.0: p.play()
	# rapid fire shares one rumble: the old one makes room for the new one
	var old: AudioStreamPlayer = _tails[_turn]; _turn = 1 - _turn
	if old.playing: create_tween().tween_property(old, "volume_db", -60.0, 0.25).finished.connect(old.stop)
	var t: AudioStreamPlayer = _tails[_turn]
	t.stream = _take("tail", TAIL[0]); t.volume_db = TAIL[1] + Sound.db("tail"); t.pitch_scale = pitch
	if Sound.value("tail") > 0.0: t.play()
	Sound.duck()

func silence() -> void:
	for p: AudioStreamPlayer in _players.values() + _tails: p.stop()
