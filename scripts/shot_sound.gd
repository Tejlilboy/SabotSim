class_name ShotSound
extends Node
## One cannon shot = crack + boom + clunk + rumble, each with its own volume and a random take.

## Choices: add a line here and shot_<key>_<layer>_<take>.wav files, and it shows up in the menu.
const STYLES := {"howitzer": "Field howitzer", "tank": "Tank gun", "scaled": "Scaled-down howitzer"}
## How many takes of crack, boom, clunk and tail there are. Same numbers as in make_cannon.py.
const TAKES := {"howitzer": {"crack": 12, "boom": 12, "clunk": 6, "tail": 10}, "tank": {"crack": 4, "boom": 4, "clunk": 3, "tail": 3}, "scaled": {"crack": 4, "boom": 4, "clunk": 3, "tail": 3}}
const LAYERS := {"crack": -1.0, "boom": 2.0, "clunk": -9.0}   # loudness
const TAIL := -4.0
var _players := {}
var _tails := []
var _turn := 0
var _bags := {}      # takes still to come, shuffled like a deck of cards
var _last := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # so the menu can play a test shot
	for l: String in LAYERS:
		var p := AudioStreamPlayer.new(); p.bus = "Cannon"; p.max_polyphony = 4; add_child(p); _players[l] = p
	for i in 2:
		var p := AudioStreamPlayer.new(); p.bus = "Cannon"; add_child(p); _tails.append(p)

## Every take is heard once before any comes back, and never the same one twice in a row.
func pick(layer: String) -> int:
	var key := Sound.style + layer; var bag: Array = _bags.get(key, [])
	if bag.is_empty():
		bag = range(1, int(TAKES[Sound.style][layer]) + 1); bag.shuffle()
		if bag[-1] == _last.get(key, 0): bag.push_front(bag.pop_back())
		_bags[key] = bag
	_last[key] = bag.pop_back(); return _last[key]

func _take(layer: String) -> AudioStream: return HitSounds.stream("shot_%s_%s_%d" % [Sound.style, layer, pick(layer)])

## Loads every take of the chosen shot, so firing never waits for the disk.
func warm() -> void: for l: String in TAKES[Sound.style]: for n: int in TAKES[Sound.style][l]: HitSounds.stream("shot_%s_%s_%d" % [Sound.style, l, n + 1])

func fire(heavy := false) -> void:
	var pitch := randf_range(0.96, 1.04) * (0.84 if heavy else 1.0)
	for l: String in LAYERS:
		var p: AudioStreamPlayer = _players[l]
		p.stream = _take(l); p.volume_db = LAYERS[l] + Sound.db(l) + randf_range(-1.0, 0.5); p.pitch_scale = pitch * randf_range(0.98, 1.02)
		if Sound.value(l) > 0.0: p.play()
	# rapid fire shares one rumble: the old one makes room for the new one
	var old: AudioStreamPlayer = _tails[_turn]; _turn = 1 - _turn
	if old.playing: create_tween().tween_property(old, "volume_db", -60.0, 0.25).finished.connect(old.stop)
	var t: AudioStreamPlayer = _tails[_turn]
	t.stream = _take("tail"); t.volume_db = TAIL + Sound.db("tail"); t.pitch_scale = pitch
	if Sound.value("tail") > 0.0: t.play()
	Sound.duck()

func silence() -> void:
	for p: AudioStreamPlayer in _players.values() + _tails: p.stop()
