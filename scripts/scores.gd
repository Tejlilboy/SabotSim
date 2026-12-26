class_name Scores
extends RefCounted
## Best results, kept between sessions.

const FILE := "user://scores.json"
static var keep := true      # tests turn this off
static var _all := {}
static var _read := false

static func best(what: String) -> float:
	if not _read:
		_read = true
		if keep and FileAccess.file_exists(FILE):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
			if d is Dictionary: _all = d
	return _all.get(what, -1.0)

## Stores the result when it beats the old one. Returns true for a new best.
static func offer(what: String, value: float, lower_wins := false) -> bool:
	var old := best(what)
	if old >= 0.0 and (value >= old if lower_wins else value <= old): return false
	_all[what] = value
	if keep:
		var f := FileAccess.open(FILE, FileAccess.WRITE)
		if f: f.store_string(JSON.stringify(_all))
	return true
