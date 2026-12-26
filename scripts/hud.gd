class_name SabotHud
extends CanvasLayer
## The approved layout: mode panel, Sense view, twist or feet dial, compass, landing marker.
## Each part draws itself inside its own rectangle, so parts can be moved and resized later.

## The HUD styles. "colors" replaces the ones of the world style. Where the parts sit is in HudLayout.
const STYLES := {
	"standard": {"name": "Standard"},
	"minimal": {"name": "Minimal"},
	"military": {"name": "Military", "colors": {"ink": Color(0.90, 0.89, 0.76), "paper": Color(0.185, 0.215, 0.135, 0.94), "red": Color(0.84, 0.26, 0.15), "amber": Color(0.95, 0.66, 0.18)}},
	"engineer": {"name": "Engineer"},
}
## Colors for light and dark panels. The world style picks one.
const THEMES := {
	"light": {"ink": Color(0.09, 0.10, 0.12), "paper": Color(0.90, 0.90, 0.88, 0.92), "red": Color(0.72, 0.07, 0.10), "amber": Color(0.80, 0.42, 0.02)},
	"dark": {"ink": Color(0.95, 0.95, 0.94), "paper": Color(0.125, 0.13, 0.145, 0.90), "red": Color(0.86, 0.20, 0.17), "amber": Color(0.96, 0.62, 0.16)},
}
const LINE := Color(0.09, 0.10, 0.12)      ## the landing marker: the same in every style
const WARM := Color(0.98, 0.72, 0.22)      ## places on the compass
static var INK := Color(0.95, 0.95, 0.94)
static var RED := Color(0.86, 0.20, 0.17)
static var AMBER := Color(0.96, 0.62, 0.16)
static var PAPER := Color(0.125, 0.13, 0.145, 0.90)
static var SOFT := Color(0.95, 0.95, 0.94, 0.22)

static var look := "standard"      ## HUD style
static var _theme := "dark"
static func theme(id: String) -> void:
	_theme = id; var t: Dictionary = STYLES[look].get("colors", THEMES[id]); INK = t.ink; PAPER = t.paper; RED = t.red; AMBER = t.amber; SOFT = Color(t.ink, 0.22)
static func use(id: String) -> void: look = id if STYLES.has(id) else "standard"; theme(_theme)

var p: SabotPlayer
var font: Font = load("res://fonts/ChakraPetch.ttf")
var note := Label.new()
var status := ""       ## line under the compass
var prompt := ""       ## what the A button does
var places := []       ## compass markers: {"name", "at", "here"}
var _parts := []
var _top := SubViewport.new()
var _top_cam := Camera3D.new()

class Part extends Control:
	var hud: SabotHud
	var id := ""
	var base := Vector2.ZERO        # size it is drawn at, before scaling
	var paint: Callable
	func _draw() -> void: paint.call(self)

func setup(player: SabotPlayer) -> void:
	p = player; use(Settings.value("hud"))
	_setup_top_view()
	_part("", _draw_battle); _part("", _marker_main); _part("", _draw_fps); note.label_settings = LabelSettings.new(); note.hide(); add_child(note)     # only holds the text
	process_mode = Node.PROCESS_MODE_ALWAYS      # changes in the menu show at once behind it
	for q: Array in [["sense", _draw_inset], ["mode", _draw_mode], ["dial", _draw_dial], ["servo", _draw_servo], ["info", _draw_info], ["status", _draw_status], ["prompt", _draw_prompt], ["compass", _draw_compass], ["armor", _draw_armor]]: parts[q[0]] = _part(q[0], q[1])

var parts := {}                ## id -> Part
var battle: Battle             ## set by the sandbox
var editing := false           ## the layout editor is open: hidden parts show too, and sizes do not follow the mode
var holding := false           ## a part is being dragged: do not resize pictures yet
var _inset_w := 0.25

func _part(id: String, f: Callable) -> Part:
	var c := Part.new(); c.hud = self; c.id = id; c.paint = f; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(c); _parts.append(c)
	if not id: c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

func shown(id: String) -> bool: return HudLayout.of(look, id).on

## Size a part is drawn at before scaling.
func _base(id: String) -> Vector2:
	match id:
		"mode": return Vector2(190, 92) if look == "minimal" else Vector2(372 if p.mode == SabotPlayer.Mode.ARM else 292, 166)
		"dial": return Vector2(280, 294)
		"servo": return Vector2(280, 262)
		"compass": return Vector2(620, 64)
		"armor": return Vector2(292, 74)
		"info": return Vector2(maxf(_wide(note.text.get_slice("\n", 0), 18), 60), 26)
		"status": return Vector2(_wide(status if status else "Zone line", 20) + 36, 34)
		"prompt": return Vector2(_wide(prompt if prompt else "What A does here", 20) + 74, 38)
	return Vector2.ZERO

func _process(dt: float) -> void:
	var s := get_viewport().get_visible_rect().size; var walk := p.mode == SabotPlayer.Mode.WALK or editing
	var sense := HudLayout.of(look, "sense"); var end := float(sense.size) * (1.0 if walk else 1.2); end = minf(end, HudLayout.SENSE_LARGE)
	_inset_w = end if editing else lerpf(_inset_w, end, 1.0 - exp(-dt * 8.0))
	for id: String in parts:
		var c: Part = parts[id]; var l := HudLayout.of(look, id)
		c.visible = l.on or editing; c.modulate.a = 1.0 if l.on else 0.35
		if id == "sense": c.size = Vector2(1, 9.0 / 16.0) * s.x * _inset_w; c.base = c.size; c.scale = Vector2.ONE
		else: c.base = _base(id); c.size = c.base; c.scale = Vector2.ONE * minf(l.size, minf(s.x / c.base.x, s.y / c.base.y))
		c.position = Vector2(l.x, l.y) * (s - c.size * c.scale)
	# until he moves it himself, the A button line stays just above the Sense view
	var a: Part = parts.prompt; var v: Part = parts.sense
	if v.visible and not HudLayout.changed(look, "prompt") and not HudLayout.changed(look, "sense"): a.position.y = v.position.y - 50
	p.inset_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible and v.visible else SubViewport.UPDATE_DISABLED
	var pixels := get_viewport().get_screen_transform().get_scale(); var dial: Part = parts.dial
	if not holding:
		var top := Vector2i((Vector2(264, 236) * dial.scale * pixels).round())
		if _top.size != top: _top.size = top
		# render the inset at the size it is really shown, so it stays sharp
		# only for the size it ends at: a new size means new picture memory, so never on every frame of the growing
		var real := Vector2i((Vector2(end, end * 9.0 / 16.0) * s.x * pixels).round()); real -= Vector2i(real.x % 8, 0)
		if (p.inset_view.size - real).length() > 6: p.inset_view.size = real
	_top.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible and dial.visible else SubViewport.UPDATE_DISABLED
	_aim_top_view()
	for c: Part in _parts: c.queue_redraw()

## Military labels are capitals. Anything with a number keeps its units readable.
static var _digit := RegEx.create_from_string("[0-9]")
func _say(t: String) -> String: return t.to_upper() if look == "military" and not _digit.search(t) else t
func _wide(t: String, size: int) -> float: return font.get_string_size(_say(t), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func _text(c: Control, at: Vector2, t: String, size: int, color := INK, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	c.draw_string(font, at, _say(t), align, width, size, color, 3, 0, 0, _sharp(c))

## Letters are made at the size they end up on screen, so an enlarged part stays sharp.
func _sharp(c: Control) -> float: return 0.0 if c.scale.x == 1.0 else c.scale.x * get_viewport().get_screen_transform().get_scale().x

## Big label. The military one has the gaps of a stencil.
func _head(c: Control, at: Vector2, t: String, size: int, color: Color) -> void:
	_text(c, at, t, size, color)
	if look == "military": c.draw_rect(Rect2(at.x, at.y - size * 0.40, _wide(t, size), size * 0.075), Color(PAPER, 1.0))

func _bright(c: Control, at: Vector2, t: String, size: int, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	c.draw_string_outline(font, at, _say(t), align, width, size, 5, Color(0.08, 0.09, 0.11, 0.8), 3, 0, 0, _sharp(c)); _text(c, at, t, size, Color(0.97, 0.97, 0.96), align, width)

func _card(c: Control, line: Color) -> void:
	var s := c.size
	match look:
		"military":
			var k := 14.0; var o := PackedVector2Array([Vector2(k, 0), Vector2(s.x, 0), Vector2(s.x, s.y - k), Vector2(s.x - k, s.y), Vector2(0, s.y), Vector2(0, k)])
			c.draw_colored_polygon(o, PAPER); o.append(o[0]); c.draw_polyline(o, Color(INK, 0.45), 2.0, true); c.draw_rect(Rect2(k + 4, 0, 54, 4), line)
			for q: Vector2 in [Vector2(s.x - 9, 9), Vector2(9, s.y - 9)]: c.draw_circle(q, 2.4, Color(INK, 0.45), true, -1.0, true)
		"engineer":
			c.draw_rect(Rect2(Vector2.ZERO, s), PAPER); c.draw_rect(Rect2(Vector2.ZERO, s), Color(INK, 0.30), false, 1.0); c.draw_rect(Rect2(0, 0, 3, s.y), line)
			for i in int(s.y / 12): c.draw_line(Vector2(s.x - (7 if i % 5 == 0 else 4), i * 12.0), Vector2(s.x, i * 12.0), Color(INK, 0.30), 1.0)
		_: c.draw_rect(Rect2(Vector2.ZERO, s), PAPER); c.draw_rect(Rect2(0, 0, s.x, 3), line)

func _key(c: Control, at: Vector2, t: String, filled: bool) -> float:
	var w := _wide(t, 18) + 24.0
	var b := StyleBoxFlat.new(); b.set_corner_radius_all(7); b.bg_color = RED if filled else Color(1, 1, 1, 0); b.set_border_width_all(0 if filled else 2); b.border_color = INK
	c.draw_style_box(b, Rect2(at, Vector2(w, 34)))
	_text(c, at + Vector2(0, 23), t, 18, Color.WHITE if filled else INK, HORIZONTAL_ALIGNMENT_CENTER, w)
	return at.x + w + 10.0

## Minimal: only what is left to shoot with.
func _draw_small(c: Control) -> void:
	var arm := p.mode == SabotPlayer.Mode.ARM; var gun := p.gun; var ready := gun.ready_to_fire()
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(PAPER, 0.62)); c.draw_rect(Rect2(0, 0, 4, c.size.y), RED if p.mode != SabotPlayer.Mode.WALK else SOFT)
	var big := "%.1f" % (ArmIK.gap(p.arm.claw) * 10.0) if arm else "%d" % gun.shots
	_text(c, Vector2(20, 54), big, 48); _text(c, Vector2(90, 54), "cm" if arm else ("reloading" if gun.reloading > 0 else ("heavy" if gun.heavy else "shots")), 18, Color(INK, 0.75), HORIZONTAL_ALIGNMENT_RIGHT, c.size.x - 106)
	c.draw_rect(Rect2(20, 72, c.size.x - 36, 6), SOFT); c.draw_rect(Rect2(20, 72, (c.size.x - 36) * (p.arm.claw / SabotArm.CLAW_OPEN if arm else gun.wheels), 6), RED if ready or arm else Color(INK, 0.6))

func _draw_mode(c: Control) -> void:
	if look == "minimal": _draw_small(c); return
	if p.mode == SabotPlayer.Mode.ARM or p.sit > 0.0: _draw_arm(c); return
	var fire := p.mode == SabotPlayer.Mode.FIRE
	_card(c, RED if fire else INK)
	_head(c, Vector2(20, 48), "Fire" if fire else "Walk", 36, RED if fire else INK)
	_text(c, Vector2(120, 48), "Gripper arm" if p.arm_fitted else ("Heavy  " if p.gun.heavy else "") + ("Reloading" if p.gun.reloading > 0 else "%d shots" % p.gun.shots), 19, INK, HORIZONTAL_ALIGNMENT_RIGHT, c.size.x - 140)
	var v := p.gun.wheels if fire else p.gait.vel.length() / p.gait.top_speed()
	_text(c, Vector2(20, 86), "Wheels" if fire else "Speed", 18)
	var right := "%.1f cm/s" % (p.gait.vel.length() * 10.0) if look == "engineer" else "%d%%" % roundi(v * 100)
	if fire: right = "Ready" if p.gun.ready_to_fire() else ("Spinning" if p.spin else "Off")
	_text(c, Vector2(200, 86), right, 18, INK, HORIZONTAL_ALIGNMENT_RIGHT, c.size.x - 220)
	c.draw_rect(Rect2(100, 76, 86, 8), SOFT); c.draw_rect(Rect2(100, 76, 86 * clampf(v, 0, 1), 8), RED if fire else INK)
	var x := 20.0
	if fire:
		x = _key(c, Vector2(x, 110), "RT", true); _text(c, Vector2(x, 133), "Fire", 18); x += 48
	x = _key(c, Vector2(x, 110), "LB", false); _text(c, Vector2(x, 133), "Walk" if fire else ("Arm mode" if p.arm_fitted else "Fire mode"), 18)

func _draw_arm(c: Control) -> void:
	_card(c, RED); var a := p.arm
	_head(c, Vector2(20, 48), "Arm", 36, RED)
	var doing := "Folding" if p.mode != SabotPlayer.Mode.ARM else ("Sitting down" if p.sit < 1.0 and not a.ready_to_work else ("Unfolding" if not a.ready_to_work else ""))
	if not doing: doing = "Blocked" if a.blocked else ("Holding" if a.held else ("On the lever" if a.handle else "%.0f cm up" % maxf((a.grip().origin.y - p.gait._y) * 10.0, 0.0)))
	_text(c, Vector2(110, 48), doing, 19, AMBER if a.blocked else INK, HORIZONTAL_ALIGNMENT_RIGHT, c.size.x - 130)
	var open := a.claw / SabotArm.CLAW_OPEN
	_text(c, Vector2(20, 86), "Claw", 18); _text(c, Vector2(200, 86), "%.1f cm" % (ArmIK.gap(a.claw) * 10.0), 18, INK, HORIZONTAL_ALIGNMENT_RIGHT, c.size.x - 220)
	c.draw_rect(Rect2(100, 76, 86, 8), SOFT); c.draw_rect(Rect2(100, 76, 86 * open, 8), RED)
	var x := _key(c, Vector2(20, 110), "RT", true); _text(c, Vector2(x, 133), "Close", 17); x = _key(c, Vector2(x + 58, 110), "LT", false); _text(c, Vector2(x, 133), "Open", 17)
	x = _key(c, Vector2(x + 55, 110), "LB", false); _text(c, Vector2(x, 133), "Walk", 17)

## Shows where the claw is over the ground: a line straight down and a ring where it lands.
func _claw_marker(c: Control, cam: Camera3D, view: Vector2) -> void:
	if p.mode != SabotPlayer.Mode.ARM or not p.arm.ready_to_work: return
	var from := p.rig.node("grip_point").get_global_transform_interpolated().origin
	var skip: Array[RID] = []; if p.arm.held: skip.append(p.arm.held.body.get_rid())
	var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, Props.WORLD | Props.LOOSE, skip))
	if not hit or cam.is_position_behind(hit.position) or cam.is_position_behind(from): return
	var k := c.size / view; if not Rect2(Vector2.ZERO, c.size).has_point(cam.unproject_position(hit.position) * k): return
	var ring := PackedVector2Array()
	for i in 25: ring.append(cam.unproject_position(hit.position + Vector3(cos(TAU * i / 24), 0.01, sin(TAU * i / 24)) * Vector3(0.14, 1, 0.14)) * k)
	c.draw_line(cam.unproject_position(from) * k, cam.unproject_position(hit.position) * k, Color(WARM, 0.55), 1.5, true); c.draw_polyline(ring, WARM, 2.0, true)

func _draw_inset(c: Control) -> void:
	c.draw_texture_rect(p.inset_view.get_texture(), Rect2(Vector2.ZERO, c.size), false)
	_marker(c, p.inset_cam, Vector2(p.inset_view.size), 0.7)
	c.draw_rect(Rect2(Vector2.ZERO, c.size), RED if p.mode == SabotPlayer.Mode.FIRE else INK, false, 3.0)
	_claw_marker(c, p.inset_cam, Vector2(p.inset_view.size))
	var t := "Chase cam" if p.swapped else ("Claw cam (sim only)" if p.arm_fitted else "Sense cam")
	c.draw_rect(Rect2(2, 2, 62 + _wide(t, 18), 44), PAPER)
	c.draw_arc(Vector2(26, 24), 13, 0, TAU, 32, INK, 2.0, true)
	_text(c, Vector2(13, 30), "Y", 16, INK, HORIZONTAL_ALIGNMENT_CENTER, 26)
	_text(c, Vector2(48, 30), t, 18)

## The real Sabot seen from straight above. In fire mode the picture stays with the feet, so the hull visibly twists over them.
func _setup_top_view() -> void:
	_top.transparent_bg = true; _top.msaa_3d = Viewport.MSAA_4X; _top.size = Vector2i(448, 400); _top.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_top_cam.projection = Camera3D.PROJECTION_ORTHOGONAL; _top_cam.size = 5.2; _top_cam.cull_mask = SabotRig.SELF_LAYER; _top_cam.near = 0.1; _top_cam.far = 30.0
	_top_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var e := Environment.new(); e.background_mode = Environment.BG_CLEAR_COLOR; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.75; _top_cam.environment = e
	_top.add_child(_top_cam); add_child(_top); _top_cam.make_current()

func _aim_top_view() -> void:
	var at := p.rig.body.get_global_transform_interpolated().origin
	var up := Basis(Vector3.UP, p.gait.stance if p.mode == SabotPlayer.Mode.FIRE else p.gait.yaw)
	_top_cam.global_transform = Transform3D(up * Basis(Vector3.RIGHT, -PI / 2), Vector3(at.x, at.y + 12.0, at.z))

func _draw_dial(c: Control) -> void:
	var fire := p.mode == SabotPlayer.Mode.FIRE
	_card(c, RED if fire else INK)
	var up := 0
	for l: String in SabotGait.LEGS: if p.gait.air[l]: up += 1
	var tw := p.gait.twist_deg()
	_text(c, Vector2(20, 36), "Twist" if fire else ("Sitting, legs off" if p.sit >= 1.0 else "Feet"), 19)
	_text(c, Vector2(100, 36), ("%d° %s" % [roundi(absf(tw)), "left" if tw > 0 else "right"] if roundi(absf(tw)) > 0 else "0°") if fire else "%d down" % (4 - up), 19, INK, HORIZONTAL_ALIGNMENT_RIGHT, c.size.x - 120)
	var pic := Rect2(8, 50, c.size.x - 16, c.size.y - 58)
	var k := pic.size.y / 5.2; var o := pic.get_center()
	# contact pads under the feet: filled when standing, red ring while lifted
	var base := Basis(Vector3.UP, -(p.gait.stance if fire else p.gait.yaw))
	for l: String in SabotGait.LEGS:
		var d: Vector3 = base * ((p.gait.feet[l] as Vector3) - p.gait.pos)
		var f := o + Vector2(d.x, d.z) * k
		if p.gait.air[l]: c.draw_arc(f, 12, 0, TAU, 32, RED, 2.5, true)
		else: c.draw_circle(f, 12, Color(INK, 0.16), true, -1.0, true); c.draw_arc(f, 12, 0, TAU, 32, Color(INK, 0.75), 1.5, true)
	if INK.v > 0.5: c.draw_circle(o, 2.1 * k, Color(1, 1, 1, 0.10), true, -1.0, true)     # so his dark parts show on a dark panel
	c.draw_texture_rect(_top.get_texture(), pic, false)
	if fire:
		var room := p.gait.twist_room(p.gait.pitch); var r := 2.42 * k
		c.draw_arc(o, r, -PI / 2 - room, -PI / 2 + room, 40, Color(INK, 0.25), 8.0, true)
		for s: float in [-1.0, 1.0]: c.draw_arc(o, r, -PI / 2 + s * room * 0.8, -PI / 2 + s * room, 10, AMBER, 8.0, true)
		var a := -PI / 2 - deg_to_rad(tw)
		var close := absf(tw) > rad_to_deg(room) * 0.8
		c.draw_arc(o, r, -PI / 2, a, 24, AMBER if close else RED, 4.0, true)
		var tip := o + Vector2.from_angle(a) * (r - 6); var side := Vector2.from_angle(a + PI / 2) * 6.0
		c.draw_colored_polygon(PackedVector2Array([tip, tip - Vector2.from_angle(a) * 12 + side, tip - Vector2.from_angle(a) * 12 - side]), AMBER if close else RED)

func _draw_fps(c: Control) -> void:
	if Settings.on("fps"): _bright(c, Vector2(c.size.x - 148, 38), "%d fps" % Engine.get_frames_per_second(), 18, HORIZONTAL_ALIGNMENT_RIGHT, 120)
func _draw_info(c: Control) -> void: _bright(c, Vector2(0, 19), note.text.get_slice("\n", 0), 18)
func _draw_status(c: Control) -> void:
	var t := status if status else ("Zone line" if editing else ""); if not t: return
	c.draw_rect(Rect2(Vector2.ZERO, c.size), PAPER); _text(c, Vector2(0, 24), t, 20, INK, HORIZONTAL_ALIGNMENT_CENTER, c.size.x)
func _draw_prompt(c: Control) -> void:
	var t := prompt if prompt else ("What A does here" if editing else ""); if not t: return
	c.draw_rect(Rect2(Vector2.ZERO, c.size), PAPER); c.draw_circle(Vector2(24, 19), 13, Color(0.16, 0.50, 0.24), true, -1.0, true)
	_text(c, Vector2(11, 25), "A", 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 26); _text(c, Vector2(48, 26), t, 20)

## The 12 leg servos. The bar is the real range of the joint, the tick is where it stands. Red: at its limit.
func _draw_servo(c: Control) -> void:
	const SHORT := ["yaw", "raise", "knee"]
	var lim: Dictionary = p.rig.rig.leg_limits_deg; var bad := false
	for l: String in SabotGait.LEGS: if at_limit(l, "yaw") or at_limit(l, "raise") or at_limit(l, "knee"): bad = true
	_card(c, RED if bad else INK); _text(c, Vector2(20, 32), "Servos", 19); _text(c, Vector2(110, 32), "%.1f cm/s" % (p.gait.vel.length() * 10.0), 17, INK, HORIZONTAL_ALIGNMENT_RIGHT, c.size.x - 130)
	for i in 3: _text(c, Vector2(82 + i * 62, 56), ["Swing", "Lift", "Knee"][i], 13, Color(INK, 0.6), HORIZONTAL_ALIGNMENT_CENTER, 58)
	var row := 0
	for l: String in ["FR", "FL", "RR", "RL"]:       # the CAD names are seen from the front, so FR is his own left
		var y := 66.0 + row * 48.0; row += 1; var left: bool = p.rig.rig.legs[l].robot_side == "left"
		if row > 1: c.draw_line(Vector2(16, y), Vector2(c.size.x - 16, y), Color(INK, 0.12), 1.0)
		_text(c, Vector2(20, y + 20), "Front" if l[0] == "F" else "Rear", 14); _text(c, Vector2(20, y + 38), "left" if left else "right", 14, Color(INK, 0.65))
		if p.gait.air[l]: c.draw_arc(Vector2(68, y + 24), 5, 0, TAU, 20, RED, 2.0, true)
		else: c.draw_circle(Vector2(68, y + 24), 5, Color(INK, 0.8), true, -1.0, true)
		for i in 3:
			var v: float = p.rig.angles[l][SHORT[i]]; var r: Array = lim[["yaw", "femur_raise", "knee_out"][i]]; var x := 82.0 + i * 62.0; var red := at_limit(l, SHORT[i])
			_text(c, Vector2(x, y + 24), "%d\u00b0" % roundi(v), 17, RED if red else INK, HORIZONTAL_ALIGNMENT_CENTER, 58)
			c.draw_rect(Rect2(x + 4, y + 34, 50, 3), SOFT); c.draw_rect(Rect2(x + 3 + 50.0 * clampf(inverse_lerp(r[0], r[1], v), 0.0, 1.0), y + 30, 3, 11), RED if red else INK)

## A joint within half a degree of the end of its range.
func at_limit(leg: String, joint: String) -> bool:
	var r: Array = p.rig.rig.leg_limits_deg[{"yaw": "yaw", "raise": "femur_raise", "knee": "knee_out"}[joint]]; var v: float = p.rig.angles[leg][joint]
	return v <= r[0] + 0.5 or v >= r[1] - 0.5

## A slim strip: compass letters, fine ticks, the heading in the middle, and a marker for every place on the map.
func _draw_compass(c: Control) -> void:
	const STRIP := 32.0; const SEEN := 62.0      # degrees to each side
	var mid := c.size.x / 2; var k := (mid - 14) / SEEN
	var deg := fposmod(-rad_to_deg(p.gait.yaw), 360.0)
	# the strip fades out toward its ends
	var clear := Color(PAPER, 0.0); var fade := 90.0
	c.draw_rect(Rect2(fade, 0, c.size.x - fade * 2, STRIP), PAPER)
	for e: Array in [[0.0, fade], [c.size.x, c.size.x - fade]]:
		c.draw_polygon(PackedVector2Array([Vector2(e[0], 0), Vector2(e[1], 0), Vector2(e[1], STRIP), Vector2(e[0], STRIP)]), PackedColorArray([clear, PAPER, PAPER, clear]))
	for a in range(ceili((deg - SEEN) / 5.0) * 5, int(deg + SEEN) + 1, 5):
		var off := a - deg; var x := mid + off * k; var see := clampf((SEEN - absf(off)) / 16.0, 0.0, 1.0)
		if absf(off) < 9.0: continue        # room for the heading
		var d := posmod(a, 360)
		if d % 45 == 0:
			var main := d % 90 == 0
			_text(c, Vector2(x - 25, 23), ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][d / 45], 21 if main else 15, Color(RED if d == 0 else INK, see), HORIZONTAL_ALIGNMENT_CENTER, 50)
		elif d % 15 == 0: c.draw_line(Vector2(x, 9), Vector2(x, 23), Color(INK, 0.75 * see), 2.0)
		elif posmod(d + 5, 45) != 0 and posmod(d - 5, 45) != 0: c.draw_line(Vector2(x, 13), Vector2(x, 19), Color(INK, 0.4 * see), 1.5)
	c.draw_rect(Rect2(mid - 31, 0, 62, STRIP), RED)
	_text(c, Vector2(mid - 31, 23), "%03d" % (roundi(deg) % 360), 21, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 62)
	c.draw_colored_polygon(PackedVector2Array([Vector2(mid - 7, STRIP), Vector2(mid + 7, STRIP), Vector2(mid, STRIP + 7)]), RED)
	if battle and battle.running:      # red: tanks
		for t: Tank in battle.alive():
			var e := t.global_position - p.gait.pos; var o := wrapf(rad_to_deg(atan2(e.x, -e.z)) - deg, -180.0, 180.0); var ex := mid + clampf(o, -SEEN + 3.0, SEEN - 3.0) * k
			c.draw_colored_polygon(PackedVector2Array([Vector2(ex - 7, 1), Vector2(ex + 7, 1), Vector2(ex, 13)]), Color(0.93, 0.24, 0.18))
	# places: a diamond on the strip's lower edge with the name under it. Outside the view: an arrow at that end
	var taken := [Vector2(mid - 12, mid + 12)]
	for m: Dictionary in places_near():
		var off := wrapf(m.bearing - deg, -180.0, 180.0); var out := absf(off) > SEEN - 9.0
		var x := mid + clampf(off, -SEEN + 9.0, SEEN - 9.0) * k
		var t := "%s  %.1f m" % [m.name, m.far * 0.1]; var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var from := clampf(x - w / 2, 0.0, c.size.x - w); var y := STRIP + 7.0
		if out:
			var s := signf(off); c.draw_colored_polygon(PackedVector2Array([Vector2(x + s * 8, y - 2), Vector2(x - s * 5, y - 8), Vector2(x - s * 5, y + 4)]), WARM)
		else: c.draw_colored_polygon(PackedVector2Array([Vector2(x, y - 9), Vector2(x + 7, y - 2), Vector2(x, y + 5), Vector2(x - 7, y - 2)]), WARM)
		# two places in the same direction: only the nearest keeps its name
		if taken.any(func(q: Vector2) -> bool: return from < q.y + 10 and from + w > q.x - 10): continue
		taken.append(Vector2(from, from + w))
		c.draw_string_outline(font, Vector2(from, STRIP + 27), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color(0.08, 0.09, 0.11, 0.8)); _text(c, Vector2(from, STRIP + 27), t, 14, Color(0.97, 0.97, 0.96))

func _draw_armor(c: Control) -> void:
	if not editing and not (battle and battle.running): return
	var a := battle.armor if battle and battle.running else 100.0; var low := a < 30.0
	_card(c, RED if low else INK); _text(c, Vector2(20, 32), "Armor", 19); _text(c, Vector2(110, 32), "%d%%" % ceili(a), 22, RED if low else INK, HORIZONTAL_ALIGNMENT_RIGHT, c.size.x - 130)
	for i in 20: c.draw_rect(Rect2(20 + i * 12.7, 46, 10.5, 12), (RED if low else INK) if a > i * 5.0 else SOFT)

## Over the whole screen during a mission: big messages, health over the tanks, who is taking aim, where a hit came from, and the result.
## The panel with the result of a mission: a few seconds, and only in the city.
func result_shows() -> bool: return battle.result and battle.here and battle.zone.news > 0.0 and battle.said_for <= 0.0 and p.mode == SabotPlayer.Mode.WALK

func _draw_battle(c: Control) -> void:
	if not battle: return
	var mid := c.size / 2; const HOT := Color(0.96, 0.26, 0.18)
	if battle.said_for > 0.0 and (battle.here or battle.running):
		var t := _say(battle.said); var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x; var fade := clampf(battle.said_for * 2.0, 0.0, 1.0); var y := c.size.y * 0.22
		c.draw_rect(Rect2(mid.x - w / 2 - 40, y - 42, w + 80, 58), Color(PAPER, 0.82 * fade)); c.draw_rect(Rect2(mid.x - w / 2 - 40, y - 42, w + 80, 3), Color(RED, fade)); _text(c, Vector2(mid.x - w / 2, y), t, 38, Color(INK, fade))
	if result_shows():
		var b := Rect2(mid.x - 230, c.size.y * 0.17, 460, 40 + battle.result.size() * 30); c.draw_rect(b, Color(PAPER, 0.9)); c.draw_rect(Rect2(b.position, Vector2(b.size.x, 3)), RED)
		for i in battle.result.size(): _text(c, b.position + Vector2(24, 40 + i * 30), battle.result[i], 24 if i == 0 else 19, RED if i == 0 else INK)
	if not battle.running: return
	for h: Array in battle.hits_from:
		var v := Basis(Vector3.UP, -p.cam.global_rotation.y) * (h[0] as Vector3); var a := atan2(v.z, v.x); c.draw_arc(mid, c.size.y * 0.27, a - 0.32, a + 0.32, 24, Color(HOT, clampf(h[1], 0.0, 1.0) * 0.85), 12.0, true)
	for t: Tank in battle.alive():
		var at := t.global_position + Vector3(0, 3.0 * t.data.size, 0); var far := t.global_position.distance_to(p.gait.pos)
		if not t.sees and t._last_hit <= 0.0: continue
		if p.cam.is_position_behind(at) or not Rect2(Vector2.ZERO, c.size).grow(-30).has_point(p.cam.unproject_position(at)):
			if t.warned <= 0.0: continue      # out of the picture and taking aim: an arrow at the rim
			var v := Basis(Vector3.UP, -p.cam.global_rotation.y) * (t.global_position - p.gait.pos); var d := Vector2(v.x, v.z).normalized(); var e := mid + d * Vector2(c.size.x * 0.40, c.size.y * 0.33); var n := d.orthogonal()
			c.draw_colored_polygon(PackedVector2Array([e + d * 24, e - d * 8 + n * 18, e - d * 8 - n * 18]), HOT); continue
		var s := p.cam.unproject_position(at); var full: float = t.hp / t.data.hp
		c.draw_rect(Rect2(s.x - 37, s.y - 4, 74, 9), Color(0, 0, 0, 0.6)); c.draw_rect(Rect2(s.x - 35, s.y - 2, 70 * full, 5), HOT if full < 0.35 else Color(0.97, 0.97, 0.96)); _bright(c, s + Vector2(-60, -10), "%.1f m" % (far * 0.1), 14, HORIZONTAL_ALIGNMENT_CENTER, 120)
		if t.warned > 0.0: c.draw_arc(s + Vector2(52, 0), 9, -PI / 2, -PI / 2 + TAU * clampf(t.warned / t.aim_time, 0.0, 1.0), 24, HOT, 5.0, true)

## Every place except the one he is in, nearest first: {"name", "bearing" in degrees from north, "far" in units}.
func places_near() -> Array:
	var out := []
	for m: Dictionary in places:
		var d: Vector3 = m.at - p.gait.pos
		if not m.get("here", false): out.append({"name": m.name, "bearing": rad_to_deg(atan2(d.x, -d.z)), "far": Vector2(d.x, d.z).length()})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.far < b.far)
	return out

func _marker_main(c: Control) -> void:
	_marker(c, p.cam, get_viewport().get_visible_rect().size, 1.0); _claw_marker(c, p.cam, get_viewport().get_visible_rect().size)

## Where the barrel points, whatever the shot will hit. The landing marker alone is not enough: a shot over everything lands far away on the floor, so it stays at the horizon.
func _crosshair(c: Control, cam: Camera3D, k: Vector2, size: float) -> void:
	var to := p.barrel_point()
	if cam.is_position_behind(to): return
	var at := cam.unproject_position(to) * k; var r := 25.0 * size
	for a in 4:
		var d := Vector2.from_angle(a * PI / 2)
		for w: Array in [[Color(0, 0, 0, 0.55), 5.0], [Color(1, 1, 1, 0.95), 2.4]]: c.draw_line(at + d * r * 0.62, at + d * r * 1.25, w[0], w[1] * size, true)
	c.draw_circle(at, 3.4 * size, Color(0, 0, 0, 0.55)); c.draw_circle(at, 2.2 * size, Color.WHITE)
	if look == "military": _range_ticks(c, cam, k, at, size)
	if size < 1.0 or not p.prediction.hit: return
	var land := cam.unproject_position(p.prediction.pos) * k
	if cam.is_position_behind(p.prediction.pos) or not Rect2(Vector2.ZERO, c.size).has_point(land):
		c.draw_string_outline(font, at + Vector2(-90, 56), "lands at %.0f m" % p.prediction.metres, HORIZONTAL_ALIGNMENT_CENTER, 180, 18, 5, Color(0.08, 0.09, 0.11, 0.8)); _text(c, at + Vector2(-90, 56), "lands at %.0f m" % p.prediction.metres, 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 180)

## Military: fine marks to both sides, and a line where the shot will be after 5, 10, 20 and 30 m.
func _range_ticks(c: Control, cam: Camera3D, k: Vector2, at: Vector2, size: float) -> void:
	for i in range(2, 7):
		for s: float in [-1.0, 1.0]: var x := at.x + s * i * 22.0 * size; var h := (9.0 if i % 2 == 0 else 5.0) * size; c.draw_line(Vector2(x, at.y - h), Vector2(x, at.y + h), Color(1, 1, 1, 0.85), 2.0 * size, true)
	var from: Vector3 = p.prediction.points[0]; var next := 0; const FAR := [50.0, 100.0, 200.0, 300.0]
	for q: Vector3 in p.prediction.points:
		if next >= FAR.size(): break
		if q.distance_to(from) < FAR[next]: continue
		if not cam.is_position_behind(q):
			var s := cam.unproject_position(q) * k; var w := (34.0 - next * 6.0) * size; c.draw_line(s - Vector2(w, 0), s + Vector2(w, 0), Color(0, 0, 0, 0.5), 4.0 * size, true); c.draw_line(s - Vector2(w, 0), s + Vector2(w, 0), Color(1, 1, 1, 0.95), 2.0 * size, true)
			if size == 1.0: _bright(c, s + Vector2(w + 7, 5), "%d" % (FAR[next] / 10), 14)
		next += 1

## Landing marker: hollow while the wheels are not ready, solid when a shot would leave.
func _marker(c: Control, cam: Camera3D, view: Vector2, size: float) -> void:
	if p.prediction.is_empty(): return
	var k := c.size / view
	_crosshair(c, cam, k, size)
	if p.show_arc:
		var pts: Array = p.prediction.points
		var last := Vector2.INF; var n := 0
		for q: Vector3 in pts:
			n += 1
			if n < 2 or cam.is_position_behind(q): last = Vector2.INF; continue
			var s := cam.unproject_position(q) * k
			if last != Vector2.INF and n % 2 == 0: c.draw_line(last, s, Color(0.05, 0.45, 0.68, 0.55), 3.0 * size, true)
			last = s
	if not p.prediction.hit or cam.is_position_behind(p.prediction.pos): return
	var at := cam.unproject_position(p.prediction.pos) * k
	if not Rect2(Vector2.ZERO, c.size).has_point(at): return
	var ok := p.gun.ready_to_fire()
	var r := 17.0 * size
	c.draw_arc(at, r, 0, TAU, 40, Color(1, 1, 1, 0.75), 6.0 * size, true)
	c.draw_arc(at, r, 0, TAU, 40, Color(0.76, 0.08, 0.10) if ok else LINE, 3.0 * size, true)
	for a in 4:
		var d := Vector2.from_angle(a * PI / 2)
		c.draw_line(at + d * r * 0.75, at + d * r * 1.5, LINE, 2.5 * size, true)
	if ok: c.draw_circle(at, 7.0 * size, Color(0.76, 0.08, 0.10), true, -1.0, true)
	else: c.draw_arc(at, 5.0 * size, 0, TAU, 20, LINE, 2.0 * size, true)
	if size == 1.0:
		c.draw_rect(Rect2(at + Vector2(32, -17), Vector2(74, 34)), LINE)
		_text(c, at + Vector2(32, 7), "%.1f m" % p.prediction.metres, 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 74)
