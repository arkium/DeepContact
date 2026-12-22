shader_type canvas_item;

uniform float scanline_strength : hint_range(0.0, 0.5) = 0.09;
uniform float vignette_strength : hint_range(0.0, 0.6) = 0.16;

void fragment() {
	float scan = sin(FRAGCOORD.y * 1.65) * 0.5 + 0.5;
	float line_dark = (1.0 - scan) * scanline_strength;
	vec2 centered = UV - vec2(0.5);
	float vig = clamp(dot(centered, centered) * 2.2 * vignette_strength, 0.0, 0.5);
	float alpha = clamp(line_dark + vig, 0.0, 0.55);
	COLOR = vec4(0.0, 0.02, 0.01, alpha);
}
