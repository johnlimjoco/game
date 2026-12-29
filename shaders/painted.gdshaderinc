// Light laid on in flat washes, as in the concept art: each spot of paint has its own cool
// shadow and pale highlight, and brushy borders between them. Alpha of the paint says how much
// darker or lighter than plain the spot is: hollows, brush marks.
uniform float strength = 3.0;    // How bright a full wash is.
uniform float sun_color = 0.45;  // How much of the sun's own color reaches the paint.
varying float leaning;

// Shares of the middle color, measured from the concepts' palettes.
const vec3 SHADE = vec3(0.61, 0.62, 0.665);
const vec3 HIGH = vec3(1.50, 1.53, 1.46);

vec3 wash(float lit) {
	vec3 c = mix(SHADE * 0.84, SHADE, smoothstep(0.02, 0.06, lit));
	c = mix(c, mix(SHADE, vec3(1.0), 0.62), smoothstep(0.20, 0.235, lit));
	c = mix(c, vec3(1.0), smoothstep(0.36, 0.395, lit));
	c = mix(c, mix(vec3(1.0), HIGH, 0.55), smoothstep(0.62, 0.66, lit));
	c = mix(c, HIGH, smoothstep(0.80, 0.84, lit));
	return pow(c, vec3(2.2));  // The palettes are display colors; light adds up in linear.
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	vec3 color = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = min(facing * 0.62 + 0.38, mix(0.26, 1.0, ATTENUATION)) + leaning;
		float bright = max(color.r, max(color.g, color.b));
		DIFFUSE_LIGHT += wash(lit) * mix(vec3(bright), color, sun_color) * strength;
	} else {
		DIFFUSE_LIGHT += color * ATTENUATION * smoothstep(-0.05, 0.25, facing + leaning * 0.5);
	}
}
