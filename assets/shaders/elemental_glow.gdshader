shader_type canvas_item;

uniform vec4 glow_color : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform float pulse_speed : hint_range(0.0, 12.0) = 5.0;
uniform float glow_strength : hint_range(0.0, 1.0) = 0.45;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	if (tex.a <= 0.01) {
		discard;
	}
	float pulse = 0.65 + 0.35 * sin(TIME * pulse_speed);
	vec3 col = mix(tex.rgb, tex.rgb * glow_color.rgb * 1.4, glow_strength * pulse);
	COLOR = vec4(col, tex.a);
}
