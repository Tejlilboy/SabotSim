class_name WorldLook
extends RefCounted
## The world styles. One entry in STYLES is a complete style: sky, light, floor, how colors are changed, and the HUD colors.
## Add an entry and it shows up in the menu. Every world object gets its material from paint(), so a style can be swapped live.

const STYLES := {
	"grey": {"name": "Grey studio", "shader": "studio",
		"sky": Color(0.50, 0.52, 0.54), "horizon": Color(0.62, 0.635, 0.65), "floor": Color(0.60, 0.615, 0.635), "line": Color(0.30, 0.31, 0.33),
		"sun": Color(1.0, 0.985, 0.96), "sun_power": 0.72, "soft": 1.4, "ambient": Color(0.86, 0.90, 0.97), "ambient_power": 0.46, "lamps": 0.0, "ao": true,
		"plain": 1.0, "red": 1.0, "outline": false, "hud": "dark"},
	"pencil": {"name": "Pencil", "shader": "pencil",
		"sky": Color(0.60, 0.60, 0.585), "horizon": Color(0.645, 0.645, 0.63), "floor": Color(0.64, 0.64, 0.625), "line": Color(0.20, 0.20, 0.21),
		"sun": Color(1.0, 0.99, 0.97), "sun_power": 0.95, "soft": 0.6, "ambient": Color(0.95, 0.95, 0.95), "ambient_power": 0.55, "lamps": 0.0, "ao": false,
		"plain": 1.0, "red": 1.0, "outline": true, "hud": "light"},
	"dark": {"name": "Dark range", "shader": "studio",
		"sky": Color(0.075, 0.085, 0.10), "horizon": Color(0.16, 0.17, 0.185), "floor": Color(0.27, 0.275, 0.285), "line": Color(0.42, 0.43, 0.44),
		"sun": Color(1.0, 0.90, 0.78), "sun_power": 0.62, "soft": 1.0, "ambient": Color(0.72, 0.78, 0.90), "ambient_power": 0.50, "lamps": 2.6, "ao": true,
		"plain": 0.66, "red": 0.95, "outline": false, "hud": "dark"},
	"real": {"name": "Realistic", "shader": "real",
		"sky": Color(0.13, 0.44, 0.52), "horizon": Color(0.70, 0.76, 0.74), "floor": Color(0.55, 0.505, 0.435), "line": Color(0.45, 0.40, 0.33),
		"sun": Color(1.0, 0.90, 0.76), "sun_power": 1.75, "soft": 0.7, "warm": Color(1.05, 1.0, 0.92), "ambient": Color(0.82, 0.83, 0.82), "ambient_power": 0.52, "lamps": 0.0, "ao": true,
		"plain": 0.92, "red": 0.75, "outline": false, "hud": "dark", "sky_shader": "sky_real", "tone": Environment.TONE_MAPPER_FILMIC, "haze": [90.0, 1100.0], "sun_from": Vector3(-38, 52, 0), "dusty": true},
}
## Photographed surfaces for the realistic style: picture, its average color, how big it is, how much of it shows, bumps, sand on top, grime on walls.
const SURFACES := {
	"": ["dirty_concrete", Vector3(0.255, 0.234, 0.194), 5.0, 0.45, 0.6, 0.35, 0.0],
	"concrete": ["dirty_concrete", Vector3(0.255, 0.234, 0.194), 6.0, 0.8, 0.9, 0.6, 0.5],
	"wall": ["damaged_plaster", Vector3(0.301, 0.233, 0.176), 7.0, 0.85, 1.0, 0.5, 1.0],
	"road": ["asphalt_02", Vector3(0.112, 0.110, 0.098), 9.0, 0.85, 0.9, 0.62, 0.0],
	"pavement": ["asphalt_04", Vector3(0.240, 0.225, 0.213), 5.0, 0.9, 0.8, 0.7, 0.0],
	"sand": ["gravelly_sand", Vector3(0.291, 0.162, 0.076), 7.0, 0.6, 1.0, 0.5, 0.0],
	"rubble": ["concrete_debris", Vector3(0.291, 0.241, 0.191), 3.5, 0.9, 1.2, 0.4, 0.0],
}
static var now := "grey"
static var _paints := {}      # every world material: key -> {"mat", "color", "glass"}
static var _env: Environment
static var _sky: ProceduralSkyMaterial
static var _sun: DirectionalLight3D
static var _real_sky := ShaderMaterial.new()
static var _dust := ShaderMaterial.new()
static var _bots := []
static var _lamps := []
static var _inks := []

static func add_to(n: Node3D) -> void:
	_lamps = []; _inks = []
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)     # lower leaves grainy edges, ULTRA costs far too much
	_env = Environment.new(); _sky = ProceduralSkyMaterial.new(); _sky.sky_curve = 0.18; _sky.ground_curve = 0.05; _sky.sun_angle_max = 0.0
	_env.background_mode = Environment.BG_SKY; _env.sky = Sky.new(); _env.sky.sky_material = _sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; _env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# only melts the far floor into the horizon. He dislikes heavy fog
	_env.fog_enabled = true; _env.fog_mode = Environment.FOG_MODE_DEPTH; _env.fog_depth_begin = 250; _env.fog_depth_end = 1400; _env.fog_density = 1.0; _env.fog_sky_affect = 0.0; _env.fog_sun_scatter = 0.0
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; _env.ssao_radius = 1.2; _env.ssao_intensity = 1.6
	var we := WorldEnvironment.new(); we.environment = _env; n.add_child(we)
	_sun = DirectionalLight3D.new(); _sun.rotation_degrees = Vector3(-52, 35, 0); _sun.shadow_enabled = true; _sun.directional_shadow_max_distance = 130; n.add_child(_sun)
	var f := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(3000, 3000); f.mesh = pl
	f.material_override = paint(Color(0.6, 0.6, 0.6), 0.9, 0.0, false, true); n.add_child(f)
	use(now)

## The material for a world object. The same settings give the same shared material.
static func paint(color: Color, rough := 0.95, metal := 0.0, glass := false, is_floor := false, what := "") -> ShaderMaterial:
	var key := "%s %.2f %.2f %s %s %s" % [color.to_html(), rough, metal, glass, is_floor, what]
	if not _paints.has(key):
		var m := ShaderMaterial.new(); _paints[key] = {"mat": m, "color": color, "glass": glass, "floor": is_floor, "what": what}
		m.set_shader_parameter("rough", rough); m.set_shader_parameter("metal", metal); m.set_shader_parameter("grid", is_floor); _dress(_paints[key])
	return _paints[key].mat

static func _dress(p: Dictionary) -> void:
	var s: Dictionary = STYLES[now]; var c: Color = p.color; var m: ShaderMaterial = p.mat
	m.shader = load("res://shaders/%s.gdshader" % ("glass" if p.glass and s.shader != "pencil" else s.shader))
	var k: float = s.red if c.r - maxf(c.g, c.b) > 0.25 else s.plain
	if s.shader == "real" and not p.glass:
		var q: Array = SURFACES["sand" if p.floor else p.what]; m.set_shader_parameter("look", load("res://textures/%s.jpg" % q[0])); m.set_shader_parameter("bumps", load("res://textures/%s_n.jpg" % q[0])); var names := ["mean", "size", "strong", "bumpy", "dust", "grime"]
		for i in names.size(): m.set_shader_parameter(names[i], q[i + 1])
	var warm: Color = s.get("warm", Color.WHITE); m.set_shader_parameter("tint", s.floor if p.floor else Color(c.r * k, c.g * k, c.b * k) * warm); m.set_shader_parameter("line", s.line)

## Warm lights over the zones, for the styles that want them.
static func add_lamp(n: Node3D, at: Vector3) -> void:
	var l := OmniLight3D.new(); l.omni_range = 34.0; l.omni_attenuation = 1.1; l.light_color = Color(1.0, 0.76, 0.50); l.light_specular = 0.3; l.position = at; n.add_child(l); _lamps.append(l)
	l.light_energy = STYLES[now].lamps; l.visible = l.light_energy > 0.0

## Gives a camera pencil outlines, shown only in styles that want them. Each camera needs its own picture layer (11 to 20).
static func add_ink(c: Camera3D, layer: int) -> void:
	var q := MeshInstance3D.new(); var m := QuadMesh.new(); m.size = Vector2(2, 2); q.mesh = m; q.layers = 1 << (layer - 1); q.extra_cull_margin = 16000.0; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/ink.gdshader"); mat.render_priority = 100; q.material_override = mat
	c.cull_mask = 0x3FF | q.layers; c.add_child(q); _inks.append(q); q.visible = STYLES[now].outline

## Sabot keeps his own paint in every style. Where a style is dusty he gets a thin layer on top.
static func add_bot(n: Node3D) -> void:
	if not _bots.has(n): _bots.append(n)
	_dusty()
static func _dusty() -> void:
	if not _dust.shader: _dust.shader = load("res://shaders/dust.gdshader")
	for b: Variant in _bots.duplicate():
		if not is_instance_valid(b): _bots.erase(b); continue
		for m: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false): m.material_overlay = _dust if STYLES[now].get("dusty", false) else null

static func use(id: String) -> void:
	if not STYLES.has(id): id = "grey"
	now = id; var s: Dictionary = STYLES[id]
	for p: Dictionary in _paints.values(): _dress(p)
	SabotHud.theme(s.hud)
	if not is_instance_valid(_sun): return
	_sky.sky_top_color = s.sky; _sky.sky_horizon_color = s.horizon; _sky.ground_horizon_color = s.horizon; _sky.ground_bottom_color = s.horizon
	var own: String = s.get("sky_shader", ""); _env.sky.sky_material = _sky
	if own: _real_sky.shader = load("res://shaders/%s.gdshader" % own); _real_sky.set_shader_parameter("top", s.sky); _real_sky.set_shader_parameter("low", s.horizon); _env.sky.sky_material = _real_sky
	_env.tonemap_mode = s.get("tone", Environment.TONE_MAPPER_LINEAR); var haze: Array = s.get("haze", [250.0, 1400.0]); _env.fog_depth_begin = haze[0]; _env.fog_depth_end = haze[1]
	_sun.rotation_degrees = s.get("sun_from", Vector3(-52, 35, 0)); _dusty()
	_env.fog_light_color = s.horizon; _env.ambient_light_color = s.ambient; _env.ambient_light_energy = s.ambient_power; _env.ssao_enabled = s.ao
	_sun.light_color = s.sun; _sun.light_energy = s.sun_power; _sun.light_angular_distance = s.soft
	for l: Variant in _lamps: if is_instance_valid(l): l.light_energy = s.lamps; l.visible = s.lamps > 0.0
	for q: Variant in _inks: if is_instance_valid(q): q.visible = s.outline
