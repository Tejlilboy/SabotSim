shader_type spatial;
uniform vec3 tint : source_color = vec3(0.5);
uniform float rough = 0.08;
uniform float metal = 0.0;
void fragment() { ALBEDO = tint; ROUGHNESS = rough; SPECULAR = 0.8; ALPHA = 0.72; }
