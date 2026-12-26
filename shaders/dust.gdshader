shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
// A thin layer of dust over Sabot in the realistic style, most of it on top.
uniform vec3 sand : source_color = vec3(0.60, 0.53, 0.43);
uniform float much = 0.55;
varying vec3 at;
varying vec3 up_way;
float hash(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float noise(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y), mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { at = VERTEX; up_way = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	float spots = noise(at * 3.0) * 0.6 + noise(at * 11.0) * 0.4;
	ALBEDO = sand; ROUGHNESS = 1.0; SPECULAR = 0.1;
	ALPHA = much * smoothstep(0.35, 0.75, spots + 0.22 * smoothstep(0.2, 1.0, up_way.y)) * mix(0.45, 1.0, smoothstep(0.0, 1.0, up_way.y));
}
