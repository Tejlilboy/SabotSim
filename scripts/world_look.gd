class_name WorldLook
extends RefCounted
## Plain grey light, sky and floor for now. The three world styles replace this later.

static func add_to(n: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := ProceduralSkyMaterial.new(); sky.sky_top_color = Color(0.36, 0.41, 0.48); sky.sky_horizon_color = Color(0.66, 0.68, 0.70); sky.sky_curve = 0.18
	sky.ground_horizon_color = Color(0.66, 0.68, 0.70); sky.ground_bottom_color = Color(0.45, 0.46, 0.48); sky.sun_angle_max = 0.0
	env.sky = Sky.new(); env.sky.sky_material = sky; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.8, 0.85, 0.95); env.ambient_light_energy = 0.38
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_light_color = Color(0.66, 0.68, 0.70)
	env.fog_depth_begin = 250; env.fog_depth_end = 1400; env.fog_density = 1.0; env.fog_sky_affect = 0.0; env.fog_sun_scatter = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new(); we.environment = env; n.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, 35, 0); sun.light_energy = 0.85; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 130; n.add_child(sun)
	var floor_mesh := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(3000, 3000); floor_mesh.mesh = pl
	var sh := Shader.new(); sh.code = "shader_type spatial; varying vec3 w; void vertex(){ w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; } float g(float s, float t){ vec2 c=w.xz/s; vec2 d=fwidth(c); vec2 a=abs(fract(c-0.5)-0.5)/d; return (1.0-clamp(min(a.x,a.y)-t,0.0,1.0)); } void fragment(){ float l=max(g(1.0,0.0)*0.35,g(5.0,0.5)*0.7); l*=smoothstep(170.0,30.0,length(VERTEX)); ALBEDO=mix(vec3(0.27,0.28,0.29),vec3(0.13,0.135,0.14),l); ROUGHNESS=0.9; }"
	var m := ShaderMaterial.new(); m.shader = sh; floor_mesh.material_override = m; n.add_child(floor_mesh)
