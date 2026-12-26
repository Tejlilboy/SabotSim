shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Pencil outlines over the whole picture, found where depth or surface direction jumps. Sits in front of one camera.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
float hash(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float noise(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y), mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z); }
vec3 place(vec2 uv, mat4 inv) { vec4 p = inv * vec4(uv * 2.0 - 1.0, max(texture(depth_tex, uv).r, 0.00002), 1.0); return p.xyz / p.w; }
vec3 dir(vec2 uv) { return normalize(texture(normal_tex, uv).xyz * 2.0 - 1.0); }
void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE; float k = clamp(VIEWPORT_SIZE.y / 900.0, 0.6, 2.5);
	vec3 c = place(SCREEN_UV, INV_PROJECTION_MATRIX); float far = -c.z;
	vec3 w = (INV_VIEW_MATRIX * vec4(c, 1.0)).xyz;
	// the hand is not perfectly steady. The wobble belongs to the place in the world, not to the screen
	float s = 3.0 / max(far * 0.12, 0.6);
	vec2 off = (vec2(noise(w * s), noise(w * s + 17.0)) - 0.5) * 2.2 * k * px;
	vec2 uv = SCREEN_UV + off; c = place(uv, INV_PROJECTION_MATRIX); vec3 n = dir(uv); float z = -c.z;
	float edge = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 o = (i == 0 ? vec2(1, 0) : i == 1 ? vec2(-1, 0) : i == 2 ? vec2(0, 1) : vec2(0, -1)) * px * 1.1 * k;
		vec3 q = place(uv + o, INV_PROJECTION_MATRIX);
		edge = max(edge, smoothstep(0.006, 0.014, abs(dot(n, q - c)) / min(z, -q.z)));
		edge = max(edge, smoothstep(0.25, 0.7, 1.0 - dot(n, dir(uv + o))) * 0.85);
	}
	float press = 0.62 + 0.5 * noise(w * s * 1.7 + 5.0);
	ALBEDO = vec3(0.022, 0.022, 0.026);
	ALPHA = clamp(edge * press, 0.0, 0.92) * mix(1.0, 0.35, smoothstep(60.0, 260.0, min(far, z)));
}
