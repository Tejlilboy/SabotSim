class_name HudLayout
extends RefCounted
## Where every HUD part sits, how big it is and whether it shows. One set per HUD style.
## x and y run from 0 (against the left or top edge) to 1 (right or bottom), so a part can never leave the screen, whatever its size or the resolution.
## size is a scale, except for the Sense view: there it is the share of the screen width.

const FILE_NAME := "user://hud_layout.json"
const PARTS := {"sense": "Sense view", "mode": "Mode panel", "dial": "Feet and twist", "compass": "Compass", "status": "Zone line", "prompt": "A button", "info": "Settings line", "servo": "Servo monitor", "armor": "Armor in a battle"}
const SMALL := 0.5
const LARGE := 2.0
const SENSE_SMALL := 0.15
const SENSE_LARGE := 0.60
const BASE := {
	"sense": {"x": 0.5, "y": 0.9645, "size": 0.25, "on": true}, "mode": {"x": 0.0214, "y": 0.9673, "size": 1.0, "on": true}, "dial": {"x": 0.9788, "y": 0.9604, "size": 1.0, "on": true},
	"compass": {"x": 0.5, "y": 0.012, "size": 1.0, "on": true}, "status": {"x": 0.5, "y": 0.0924, "size": 1.0, "on": true}, "prompt": {"x": 0.5, "y": 0.70, "size": 1.0, "on": true},
	"info": {"x": 0.02, "y": 0.02, "size": 1.0, "on": true}, "servo": {"x": 0.9788, "y": 0.45, "size": 1.0, "on": false}, "armor": {"x": 0.0214, "y": 0.75, "size": 1.0, "on": true}}
## What a style changes about BASE.
const STYLES := {
	"standard": {}, "military": {},
	"minimal": {"dial": {"on": false}, "compass": {"on": false}, "status": {"on": false}, "prompt": {"on": false}, "info": {"on": false}},
	"engineer": {"servo": {"on": true}},
}
static var file := FILE_NAME
static var keep := true         # tests turn this off
static var _own := {}           # style -> part -> values he changed
static var _read := false

static func normal(style: String, part: String) -> Dictionary: return (BASE[part] as Dictionary).merged(STYLES[style].get(part, {}), true)
static func of(style: String, part: String) -> Dictionary:
	_load(); return normal(style, part).merged(_own.get(style, {}).get(part, {}), true)
static func changed(style: String, part: String) -> bool: _load(); return _own.get(style, {}).get(part, {}).has("x")

static func put(style: String, part: String, v: Dictionary) -> void:
	_load()
	if not _own.has(style): _own[style] = {}
	_own[style][part] = _own[style].get(part, {}).merged(v, true)

static func reset(style: String, part := "") -> void:
	_load()
	if part: _own.get(style, {}).erase(part)
	else: _own.erase(style)

static func limits(part: String) -> Vector2: return Vector2(SENSE_SMALL, SENSE_LARGE) if part == "sense" else Vector2(SMALL, LARGE)

static func save() -> void:
	if not keep: return
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(_own))

## Takes over only what makes sense, so a damaged file cannot hide or lose a part.
static func _load() -> void:
	if _read: return
	_read = true
	if not keep or not FileAccess.file_exists(file): return
	var j := JSON.new(); if j.parse(FileAccess.get_file_as_string(file)) != OK or not j.data is Dictionary: return
	for s: String in STYLES:
		if not j.data.get(s) is Dictionary: continue
		for p: String in PARTS:
			var d: Variant = j.data[s].get(p)
			if not d is Dictionary: continue
			var v := {}
			for k: String in ["x", "y"]: if d.get(k) is float: v[k] = clampf(d[k], 0.0, 1.0)
			if d.get("size") is float: v.size = clampf(d.size, limits(p).x, limits(p).y)
			if d.get("on") is bool: v.on = d.on
			if v.has("x") != v.has("y"): v.erase("x"); v.erase("y")
			if v: put(s, p, v)
