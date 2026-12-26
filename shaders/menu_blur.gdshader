shader_type canvas_item;
// Soft, dimmed game picture behind the menu, darker toward the panel.
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float clear = 0.0;   // 1: only a little darker, nothing blurred
void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, 2.6 * (1.0 - clear)).rgb;
	float dim = mix(0.38, 0.62, smoothstep(0.0, 0.8, SCREEN_UV.x));
	COLOR = vec4(mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, mix(0.75, 1.0, clear)) * mix(dim, 0.92, clear), 1.0);
}
