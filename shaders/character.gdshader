// Characters with painted vertex colors: two clean tones of light with a narrow soft
// edge between them, cool shade, and a thin rim of light so they stand out from the ground.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float edge = 0.10;       // Softness of the line between light and shade.
uniform float rim = 0.35;
uniform float shade_lift = 0.40; // Light kept in the shade, so folds still read.
uniform vec3 lining : source_color = vec3(0.10, 0.13, 0.08);
uniform bool cape = false;       // UV runs across (x) and down (y) the cloth.
uniform vec3 trim : source_color = vec3(0.5, 0.56, 0.38);

void fragment() {
	vec3 c = COLOR.rgb;
	if (cape) {
		float side = min(UV.x, 1.0 - UV.x);
		if (UV.y > 0.925 && UV.y < 0.965) c = trim * 0.75;
		c *= mix(1.06, 0.72, UV.y * UV.y);
		c *= 1.0 - 0.10 * smoothstep(0.3, 1.0, sin(UV.x * 40.0)) * UV.y;
		if (side < 0.02) c *= 0.7;
	}
	ALBEDO = FRONT_FACING ? c : (cape ? lining : c * 0.28);
	ROUGHNESS = 1.0;
	// Less blue from the sky in the shade, so the same cloth keeps its color front and back.
	AO = 0.30;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float lit = smoothstep(-edge * 0.5, edge, facing) * ATTENUATION;
	// Only the sun keeps some light in its own shade; a lamp's fades out with distance.
	float lift = shade_lift * (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION);
	float back = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * (lit * (0.86 + 0.14 * facing + back * rim) + lift * (1.0 - lit));
}
