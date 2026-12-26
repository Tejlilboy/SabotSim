shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Drawn surfaces: paper, white chalk where the light falls, graphite hatching in the shade.
// Strokes and grain stick to the object itself, so nothing swims when the camera or the object moves.
uniform vec3 tint : source_color = vec3(0.5);
uniform vec3 line : source_color = vec3(0.3);
uniform float rough = 0.9;
uniform float metal = 0.0;
uniform bool grid = false;
varying vec3 at;
varying vec3 facing;
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float strokes(vec2 p) {     // p: one stroke per unit
	float t = abs(fract(p.x + p.y + (noise(p * 0.23) - 0.5) * 1.3) - 0.5) * 2.0;
	return smoothstep(0.30, 0.85, t) * (0.55 + 0.6 * noise(p * vec2(1.7, 0.6)));
}
void vertex() { at = VERTEX; facing = NORMAL; }
void fragment() {
	vec3 a = abs(facing); vec2 uv = a.y > a.x && a.y > a.z ? at.xz : (a.x > a.z ? at.zy : at.xy);
	// strokes keep about the same size on screen: far away they are drawn bigger, one doubling at a time
	float px = max(length(dFdx(uv)), length(dFdy(uv)));
	float level = max(log2(px * 8.0 / 0.10), 0.0); float size = 0.10 * exp2(floor(level)); float f = fract(level);
	float hatch = mix(strokes(uv / size), strokes(uv / (size * 2.0)), f);
	float grain = mix(noise(uv / size * 5.0), noise(uv / size * 2.5), f) - 0.5;
	float bright = dot(tint, vec3(0.3, 0.6, 0.1));
	float red = smoothstep(0.10, 0.28, tint.r - max(tint.g, tint.b));
	vec3 paper = mix(vec3(mix(0.22, 0.60, smoothstep(0.02, 0.62, bright))), vec3(0.47, 0.085, 0.075), red);
	if (grid) paper = vec3(0.36, 0.36, 0.345);
	paper *= 1.0 + grain * 0.30;
	vec3 lit = mix(paper, vec3(0.74), (1.0 - hatch) * mix(0.10, 0.20, red) * (grid ? 0.0 : 1.0));
	vec3 shade = mix(paper * 0.86, vec3(0.055), hatch * 0.50);
	if (grid) {
		vec2 w = at.xz + (vec2(noise(at.xz * 0.7), noise(at.zx * 0.7 + 9.0)) - 0.5) * 0.10;
		vec2 c = w / 5.0; vec2 d = abs(fract(c - 0.5) - 0.5) / fwidth(at.xz / 5.0);
		float l = (1.0 - clamp(min(d.x, d.y) - 0.5, 0.0, 1.0)) * (0.5 + 0.5 * noise(at.xz * 3.0)) * smoothstep(170.0, 30.0, length(VERTEX));
		lit = mix(lit, line, l * 0.55); shade = mix(shade, line, l * 0.55);
	}
	EMISSION = shade; ALBEDO = max(lit - shade, vec3(0.0)); ROUGHNESS = 1.0;
}
void light() { DIFFUSE_LIGHT += vec3(smoothstep(0.02, 0.30, dot(NORMAL, LIGHT)) * ATTENUATION); }
