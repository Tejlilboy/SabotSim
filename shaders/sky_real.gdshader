shader_type sky;
// Clear teal sky, paler toward the horizon, with a few thin clouds that stand still.
uniform vec3 top : source_color = vec3(0.16, 0.45, 0.52);
uniform vec3 low : source_color = vec3(0.70, 0.78, 0.77);
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float cloud(vec2 p) { float s = 0.0; float k = 0.5; for (int i = 0; i < 5; i++) { s += noise(p) * k; p = p * 2.07 + vec2(3.1, 1.7); k *= 0.5; } return s; }
void sky() {
	float h = max(EYEDIR.y, 0.0); vec3 c = mix(low, top, 1.0 - exp(-h * 4.2));
	if (h > 0.01) { vec2 p = EYEDIR.xz / (h + 0.18); float thin = smoothstep(0.50, 0.86, cloud(p * vec2(0.8, 2.1) + 5.0)) * smoothstep(0.02, 0.22, h); c = mix(c, vec3(0.93, 0.95, 0.94), thin * 0.5); }
	float sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0); c += vec3(1.0, 0.86, 0.66) * (pow(sun, 24.0) * 0.12 + pow(sun, 900.0) * 1.5);
	COLOR = c;
}
