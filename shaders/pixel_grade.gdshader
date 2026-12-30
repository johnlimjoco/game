// Final screen pass at pixel resolution: color grade toward the region
// palette, vignette, then quantize with ordered dithering.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float levels = 34.0;
uniform float dither = 0.4;
uniform float saturation = 0.85;
uniform float grade = 0.45;
uniform vec3 shadow_tint : source_color = vec3(0.30, 0.36, 0.62);
uniform vec3 mid_tint : source_color = vec3(0.58, 0.62, 0.70);
uniform vec3 high_tint : source_color = vec3(1.0, 0.88, 0.70);
uniform float vignette = 0.45;
uniform float pixel = 1.0;  // Screen pixels to each pixel of the picture.

const float BAYER[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

float lum(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = lum(c);
	c = mix(vec3(l), c, saturation);

	// Shift hue by brightness: cold shadows, warm highlights, luminance kept.
	vec3 tint = l < 0.5 ? mix(shadow_tint, mid_tint, l * 2.0) : mix(mid_tint, high_tint, l * 2.0 - 1.0);
	c *= mix(vec3(1.0), tint / max(lum(tint), 0.001), grade);

	vec2 v = SCREEN_UV - 0.5;
	c *= 1.0 - vignette * dot(v, v) * 2.0;

	ivec2 at = ivec2(FRAGCOORD.xy / pixel + 0.01);
	int idx = (at.x % 4) + (at.y % 4) * 4;
	float b = BAYER[idx] / 16.0 - 0.5;
	c = floor(c * levels + 0.5 + b * dither) / levels;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
