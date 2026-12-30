// A shaft of daylight through a gap in the canopy: a cone, thickest where most of it is seen through,
// and streaked where leaves cut into it.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.80, 0.88, 0.76);
uniform float strength = 0.085;
instance uniform float bright = 1.0;
instance uniform float own = 0.0;  // Tells one shaft's leaves from another's.

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float through = abs(dot(NORMAL, VIEW));
	// Fades into the leaves above, and thins out toward the ground it lights. UV.y is 0 at the top.
	float tall = smoothstep(0.0, 0.30, UV.y) * mix(1.0, 0.45, UV.y);
	// Rays side by side, slowly shifting as the leaves stir.
	vec2 round_it = vec2(cos(UV.x * TAU), sin(UV.x * TAU));
	float rays = noise(round_it * 2.6 + own + TIME * 0.05) * 0.65 + noise(round_it * 6.0 - own + TIME * 0.03) * 0.35;
	rays = mix(0.25, 1.75, smoothstep(0.22, 0.78, rays));
	// Not a wall of light in the face of a camera standing in it.
	float near = smoothstep(4.0, 16.0, -VERTEX.z);
	// The dark in between swallows it, or shafts far off would pile up brighter than the nearest.
	near *= exp(-max(-VERTEX.z - 16.0, 0.0) * 0.010);
	ALBEDO = color;
	// In a few flat steps, like paint laid over paint.
	float thick = bright * rays * pow(through, 1.6) * tall;
	ALPHA = strength * near * (thick > 0.62 ? 0.80 : (thick > 0.30 ? 0.45 : (thick > 0.12 ? 0.18 : 0.0)));
}
