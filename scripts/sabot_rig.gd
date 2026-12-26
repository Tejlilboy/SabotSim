class_name SabotRig
extends Node3D
## Loads a Sabot skin and moves its joints. No input, no walking: that sits on top of this.

const LEGS := ["FL", "FR", "RL", "RR"]
const SKINS := {"camo": "res://models/sabot_camo.glb", "redwhite": "res://models/sabot_redwhite.glb"}
const SELF_LAYER := 2     ## picture layer that only holds Sabot, for the top view in the HUD
var rig: Dictionary
var body: Node3D          ## move this for body height, twist and lean
var angles := {}          ## last solved leg angles, for the servo monitor
var _rest := {}
var _at := {}             # rest positions
var _n := {}

func _init() -> void:
	rig = JSON.parse_string(FileAccess.get_file_as_string("res://data/rig.json"))

func load_skin(skin: String) -> void:
	if body: body.free()
	var root: Node = load(SKINS[skin]).instantiate()
	add_child(root)
	body = root
	for m: Node in root.find_children("*", "VisualInstance3D", true, false): (m as VisualInstance3D).layers = 1 | SELF_LAYER
	WorldLook.add_bot(self)
	_n.clear(); _rest.clear()
	for c: Node in root.find_children("*", "Node3D", true, false):
		_n[String(c.name)] = c
		_rest[String(c.name)] = (c as Node3D).basis
		_at[String(c.name)] = (c as Node3D).position

func node(n: String) -> Node3D: return _n[n]

func _turn(n: String, axis: Vector3, deg: float) -> void:
	(_n[n] as Node3D).basis = (_rest[n] as Basis) * Basis(axis, deg_to_rad(deg))

## foot is a WORLD position. Returns false when the real servos could not reach it.
func set_foot(l: String, foot: Vector3) -> bool:
	var a := LegIK.solve(rig.legs[l], _n["Sabot"].to_local(foot), rig.leg_limits_deg)
	var d: Array = rig.legs[l].dir
	var side := Vector3(d[0], 0, d[2]).cross(Vector3.UP).normalized()
	_turn(l + "_coxa", Vector3.UP, a.yaw)
	_turn(l + "_femur", side, a.raise)
	_turn(l + "_tibia", side, a.knee)
	angles[l] = a
	return a.ok

func set_gun(deg: float) -> void:
	_turn("gun", Vector3.RIGHT, clampf(deg, 0, 25))

## Angles as Fusion shows them.
func set_arm(swivel: float, shoulder: float, elbow: float, wrist: float, claw: float) -> void:
	_turn("arm_swivel", Vector3.UP, swivel)
	_turn("arm_shoulder", Vector3.LEFT, shoulder + 50.0)
	_turn("arm_elbow", Vector3.LEFT, elbow - 50.0)
	_turn("arm_wrist", Vector3.LEFT, wrist)
	for s: Array in [["R", -1.0], ["L", 1.0]]:
		_turn("finger_" + s[0], Vector3.UP, s[1] * claw)
		_turn("flink_" + s[0], Vector3.UP, s[1] * claw)
		_turn("jaw_" + s[0], Vector3.UP, -s[1] * claw)
	_turn("claw_gear", Vector3.UP, claw)

func set_attachment(arm: bool) -> void:
	node("cannon").visible = not arm
	node("hook").visible = not arm
	node("arm_mount").visible = arm

## Piston, crank and link, 0 = forward, 1 = pulled all the way back. A real slider-crank, measured in the CAD.
func set_feed(c: float) -> void:
	const PIN := Vector3(0, 0, -0.0612); const ROD := 0.187
	var turn := deg_to_rad(rig.feed_crank_deg[0]) * c
	var pin := Basis(Vector3.UP, turn) * PIN
	var a := asin(clampf(pin.x / ROD, -1, 1))
	_turn("crank", Vector3.UP, rad_to_deg(turn))
	_turn("link", Vector3.UP, rad_to_deg(a))
	(_n["link"] as Node3D).position = _at["link"] + pin - PIN
	(_n["piston"] as Node3D).position = _at["piston"] + Vector3(0, 0, (pin.z - ROD * cos(a)) - (PIN.z - ROD))

var _wheel := 0.0
func spin_wheels(by: float) -> void:
	if by == 0.0: return
	_wheel = fposmod(_wheel + by, TAU)
	_turn("fwL", Vector3.UP, rad_to_deg(_wheel)); _turn("fwR", Vector3.UP, -rad_to_deg(_wheel))
