class_name Settings
extends RefCounted
## Choices kept between sessions (sound has its own file). A new setting is one line here plus a row in the menu.

const DEFAULTS := {"style": "grey", "skin": "camo", "arc": true, "fullscreen": false, "vsync": true, "limit": 120, "smooth": 2, "fps": false,
	"tool": "cannon", "feel": "real", "pull": 0, "own_pull": 0.5, "hud": "standard", "battle_level": "normal", "rumble": true, "invert": false, "aim_speed": 0.5}
static var file := "user://settings.json"
static var keep := true      # tests turn this off
static var _v := {}

static func value(k: String) -> Variant:
	if _v.is_empty():
		_v = DEFAULTS.duplicate()
		if keep and FileAccess.file_exists(file):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
			if d is Dictionary:
				for n: String in _v:
					if not d.has(n): continue
					if _v[n] is int and d[n] is float: _v[n] = int(d[n])
					elif typeof(_v[n]) == typeof(d[n]): _v[n] = d[n]
	return _v[k]

static func on(k: String) -> bool: return value(k)
static func change(k: String, to: Variant) -> void: value(k); _v[k] = to

static func save() -> void:
	if not keep or _v.is_empty(): return
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(_v))
