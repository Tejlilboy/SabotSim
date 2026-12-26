shader_type spatial;
// Realistic surfaces: photographed color and bumps, wrapped from three sides so nothing needs its own texture layout.
// The pictures stick to the object itself. `tint` stays the main color, the picture only adds its variation.
uniform vec3 tint : source_color = vec3(0.5);
uniform vec3 line : source_color = vec3(0.3);
uniform float rough = 0.9;
uniform float metal = 0.0;
uniform bool grid = false;
uniform sampler2D look : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 mean = vec3(0.25);      // average color of the picture, linear
uniform float size = 5.0;            // how big one picture is, in units
uniform float strong = 0.7;          // how much of the picture shows
uniform float bumpy = 0.8;
uniform float dust = 0.35;           // sand on what faces up
uniform float grime = 0.0;           // dirty streaks and a dark foot, for walls
uniform vec3 sand : source_color = vec3(0.56, 0.52, 0.45);
varying vec3 at;
varying vec3 facing;
varying vec3 place;
varying vec3 up_way;
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float cloud(vec2 p) { return noise(p) * 0.55 + noise(p * 2.3 + 7.0) * 0.3 + noise(p * 5.1 + 3.0) * 0.15; }
void vertex() { at = VERTEX; facing = NORMAL; place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; up_way = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	vec3 n = normalize(facing); vec3 a = abs(n);
	// one side is enough on flat faces; a soft step between them on round ones
	vec3 w = pow(a, vec3(8.0)); w /= w.x + w.y + w.z;
	vec2 ux = at.zy / size; vec2 uy = at.xz / size; vec2 uz = at.xy / size;
	vec2 uv = w.y > w.x && w.y > w.z ? uy : (w.x > w.z ? ux : uz);
	vec2 dx = dFdx(at.xz) / size; vec2 dy = dFdy(at.xz) / size;
	vec3 c = vec3(0.0); vec3 b = vec3(0.0);
	if (w.x > 0.02) { c += w.x * texture(look, ux).rgb; vec2 t = texture(bumps, ux).xy * 2.0 - 1.0; b += w.x * vec3(0.0, t.y, t.x); }
	if (w.y > 0.02) { c += w.y * textureGrad(look, uy, dx, dy).rgb; vec2 t = textureGrad(bumps, uy, dx, dy).xy * 2.0 - 1.0; b += w.y * vec3(t.x, 0.0, -t.y); }
	if (w.z > 0.02) { c += w.z * texture(look, uz).rgb; vec2 t = texture(bumps, uz).xy * 2.0 - 1.0; b += w.z * vec3(t.x, t.y, 0.0); }
	// the same picture again, much bigger and turned, hides that it repeats
	vec3 wide = texture(look, uv.yx * 0.19 + 0.37).rgb;
	vec3 vary = mix(vec3(1.0), (c / mean) * mix(vec3(1.0), wide / mean, 0.45), strong);
	vary = mix(vec3(dot(vary, vec3(0.333))), vary, 0.62);      // the pictures are more colorful than a dusty city
	vec3 color = tint * clamp(vary, 0.12, 2.6);
	float r = rough;
	if (grime > 0.0) {
		vec2 s = abs(n.x) > abs(n.z) ? at.zy : at.xy;
		float streak = smoothstep(0.45, 0.85, noise(vec2(s.x * 2.2, s.y * 0.16)) * 0.7 + noise(s * 0.45) * 0.4);
		float foot = smoothstep(2.6, 0.0, at.y + noise(s) * 1.4);
		color *= 1.0 - grime * (1.0 - a.y) * (0.42 * streak + 0.40 * foot);
	}
	float up = smoothstep(0.55, 0.95, up_way.y); float drift = cloud(place.xz * 0.11);
	float lies = dust * up * smoothstep(0.36, 0.80, drift + (cloud(place.xz * 0.9) - 0.5) * 0.35);
	color = mix(color, sand * mix(1.0, dot(c / mean, vec3(0.333)), 0.4), lies);
	ALBEDO = color; ROUGHNESS = mix(r, 0.97, lies); METALLIC = metal * (1.0 - lies);
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(n + b * bumpy), 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
}
