shader_type spatial;
// Plain lit surfaces, for Grey studio and Dark range.
uniform vec3 tint : source_color = vec3(0.5);
uniform vec3 line : source_color = vec3(0.2);
uniform float rough = 0.9;
uniform float metal = 0.0;
uniform bool grid = false;
varying vec3 at;
float lines(float size, float wide) { vec2 c = at.xz / size; vec2 a = abs(fract(c - 0.5) - 0.5) / fwidth(c); return 1.0 - clamp(min(a.x, a.y) - wide, 0.0, 1.0); }
void vertex() { at = VERTEX; }
void fragment() {
	ALBEDO = tint; ROUGHNESS = rough; METALLIC = metal;
	if (grid) ALBEDO = mix(tint, line, max(lines(1.0, 0.0) * 0.22, lines(5.0, 0.4) * 0.6) * smoothstep(170.0, 30.0, length(VERTEX)));
}
