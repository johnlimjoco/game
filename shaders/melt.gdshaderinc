// One of two greens for each whole tree, so the cover is a patchwork without busy crowns.
vec3 tree_green(vec3 color, vec3 stands, float mute) {
	float tree = fract(dot(floor(stands.xz), vec2(0.3719, 0.7393)));
	return mix(vec3(dot(color, vec3(0.299, 0.587, 0.114))), color, mute) * (tree < 0.5 ? vec3(0.82, 0.90, 0.98) : vec3(1.14, 1.08, 0.90));
}

// Fade away right in front of the camera, in a pattern of dots.
bool melts(float away, vec2 at) {
	const float BAYER[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };
	return smoothstep(1.5, 4.5, away) < (BAYER[(int(at.x) % 4) + (int(at.y) % 4) * 4] + 0.5) / 16.0;
}
