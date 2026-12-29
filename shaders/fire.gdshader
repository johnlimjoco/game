// A rolling ball of flame in a few flat tones, for a sphere of radius 1. `dissolve` eats
// holes in it, from 0 (whole) to 1 (gone).
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;

uniform float dissolve = 0.0;
varying vec3 at;

void vertex() {
	at = VERTEX;
	VERTEX += NORMAL * (sin(VERTEX.y * 6.0 + TIME * 14.0) + sin(VERTEX.x * 8.0 - TIME * 17.0) + sin(VERTEX.z * 7.0 + TIME * 11.0)) * 0.045;
}

void fragment() {
	vec3 p = at * 3.2 + vec3(0.0, -TIME * 3.0, TIME);
	float n = 0.5 + 0.25 * (sin(p.x * 1.9 + sin(p.y * 2.3)) + sin(p.y * 1.7 + sin(p.z * 2.1 + p.x)));
	if (n < dissolve) {
		discard;
	}
	float heat = abs(dot(normalize(NORMAL), VIEW)) + (n - 0.5) * 0.7 - dissolve * 0.6;
	vec3 c = vec3(0.62, 0.08, 0.02);
	if (heat > 0.25) c = vec3(1.0, 0.22, 0.03);
	if (heat > 0.52) c = vec3(1.0, 0.50, 0.08);
	if (heat > 0.80) c = vec3(1.0, 0.86, 0.42);
	ALBEDO = c * 1.35;
}
