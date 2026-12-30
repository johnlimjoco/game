shader_type canvas_item;
// Last pass: evens out the big pixels when they don't fit the screen a whole number of times. It
// leaves the colors alone. With `inked` it also draws the outlines vivid_edges found, one screen
// pixel thin, the thinnest a line can be, in the darkest shade of whatever each one goes around.
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec2 rows = vec2(427.0, 240.0);
uniform bool inked = false;
uniform vec3 shades[30];  // Dark, middle and light of each kind of thing.

vec3 cell(vec2 at) {
	return texture(screen_tex, (at + 0.5) / rows).rgb;
}

// Whether there is an edge, and whether it belongs to the pixel that says so.
bvec2 told(float c) {
	int bits = int(c * 255.0 + 0.5);
	return bvec2((bits & 1) == 1, (bits & 2) == 2);
}

// The darkest shade of whatever has this color, with the same haze over it.
vec3 darkest(vec3 c) {
	int best = 0;
	float least = 9.0;
	for (int i = 0; i < 30; i++) {
		float off = distance(c, shades[i]);
		if (off < least) {
			least = off;
			best = i;
		}
	}
	return clamp(shades[best - best % 3] + c - shades[best], 0.0, 1.0);
}

void fragment() {
	vec2 p = SCREEN_UV * rows;
	vec2 id = floor(p);
	vec2 one = rows * SCREEN_PIXEL_SIZE;  // One screen pixel, in big pixels.
	vec2 next = smoothstep(vec2(0.0), vec2(1.0), clamp((p - id - 1.0) / one + 0.5, 0.0, 1.0));
	vec2 last = smoothstep(vec2(0.0), vec2(1.0), clamp(0.5 - (p - id) / one, 0.0, 1.0));
	vec2 to = next - last;
	vec3 c = mix(cell(id), cell(id + vec2(sign(to.x), 0.0)), abs(to.x));
	c = mix(c, cell(id + vec2(0.0, sign(to.y))), abs(to.y));
	if (inked) {
		// The line runs along the seam between two big pixels, in the one screen pixel that holds it.
		vec2 pixel = floor(SCREEN_UV / SCREEN_PIXEL_SIZE);
		vec2 size = 1.0 / one;
		vec2 seam = round((pixel + 0.5) / size);
		vec2 mine = floor((pixel + 0.5) / size + 0.001);
		bvec2 on = equal(floor(seam * size + 0.01), pixel);
		vec2 beside = vec2(seam.x, mine.y);
		vec2 below = vec2(mine.x, seam.y);
		bvec2 x = told(cell(beside).r);
		bvec2 y = told(cell(below).g);
		if (on.x && x.x) {
			c = darkest(cell(x.y ? beside : beside - vec2(1.0, 0.0)));
		} else if (on.y && y.x) {
			c = darkest(cell(y.y ? below : below - vec2(0.0, 1.0)));
		}
	}
	COLOR = vec4(c, 1.0);
}
