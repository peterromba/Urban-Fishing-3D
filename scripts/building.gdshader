shader_type spatial;
// Buildings: vertex colours plus surface detail worked out from UV (metres along the wall, metres up).
// UV2.x picks the surface: 0 plain trim, 1 house walls, 2 office walls, 3 glass curtain wall,
// 4 roof shingles, 5 flat gravel roof. UV2.y is a whole-number seed per building, for which windows
// are lit at night. Both are passed flat (one value per triangle), so nothing shimmers.
uniform float night = 0.0;
varying flat vec2 kind;
varying vec3 wpos;

void vertex() {
	kind = UV2;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// small, stable hashes: inputs stay small so there's no precision noise on any GPU
// vertex colours are written as sRGB hex colours in the scripts; light needs them linear
vec3 to_linear(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
float h21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return vnoise(p) * 0.55 + vnoise(p * 2.1) * 0.3 + vnoise(p * 4.3) * 0.15; }

// a window: frame, sill and glass. f is the position inside the cell (0..1), w the window's
// share of the cell. Returns x: glass, y: frame.
vec2 window(vec2 f, vec2 lo, vec2 hi, float frame) {
	float outer = step(lo.x - frame, f.x) * step(f.x, hi.x + frame) * step(lo.y - frame, f.y) * step(f.y, hi.y + frame);
	float inner = step(lo.x, f.x) * step(f.x, hi.x) * step(lo.y, f.y) * step(f.y, hi.y);
	return vec2(inner, outer - inner);
}

void fragment() {
	vec3 col = to_linear(COLOR.rgb);
	float k = kind.x;
	float seed = kind.y;
	float glass = 0.0;
	float frame = 0.0;
	vec2 cell = vec2(0.0);
	float rough = 0.85;
	float shade = 1.0;
	float glass_v = 0.0;      // height up the pane, for the sky reflection gradient
	vec3 frame_col = vec3(0.95, 0.94, 0.9);
	float room_mask = 1.0;    // which part of the glass a lit room shows through (towers: a smaller window)
	if (k > 0.5 && k < 1.5) {
		// house: stucco, a darker foundation band, framed windows with sills
		shade = 0.93 + 0.1 * fbm(wpos.xz * 1.7 + wpos.y * 2.3);
		if (UV.y < 0.35) shade *= 0.72;
		vec2 g = vec2(UV.x / 2.7, 1.0);
		cell = vec2(floor(g.x), 0.0);
		vec2 f = vec2(fract(g.x), UV.y);
		vec2 wn = window(f, vec2(0.3, 1.0), vec2(0.7, 2.25), 0.035);
		// skip windows too close to the corners
		float edge = step(0.9, UV.x) * step(UV.x, 99.0);
		glass = wn.x * edge; frame = wn.y * edge;
		// the sill sticks out a little lower down
		frame = max(frame, step(0.27, f.x) * step(f.x, 0.73) * step(0.88, f.y) * step(f.y, 0.98) * edge);
		glass_v = (f.y - 1.0) / 1.25;
	} else if (k > 1.5 && k < 2.5) {
		// office: rows of windows between concrete bands
		shade = 0.95 + 0.07 * fbm(wpos.xz * 0.9 + wpos.y * 1.3);
		vec2 g = vec2(UV.x / 1.9, UV.y / 3.4);
		cell = floor(g);
		vec2 f = fract(g);
		vec2 wn = window(f, vec2(0.24, 0.4), vec2(0.76, 0.8), 0.025);
		float above = step(1.0, cell.y);
		glass = wn.x * above; frame = wn.y * above;
		frame_col = col * 0.55;
		if (f.y < 0.12) shade *= 0.88;              // the floor band
		glass_v = (f.y - 0.4) / 0.4;
		if (cell.y < 0.5) shade *= 0.85;              // a darker ground floor
	} else if (k > 2.5 && k < 3.5) {
		// glass tower: a curtain wall of panes with thin mullions and a slab line at each floor
		vec2 g = vec2(UV.x / 1.6, UV.y / 3.4);
		cell = floor(g);
		vec2 f = fract(g);
		float mull = step(f.x, 0.04) + step(0.96, f.x) + step(f.y, 0.08);
		glass = (1.0 - clamp(mull, 0.0, 1.0)) * step(0.4, UV.y);
		frame = 1.0 - glass;
		frame_col = col * 0.6;
		glass_v = UV.y / 60.0 + f.y * 0.08;
		// at night a lit room shows as a smaller window in the middle of the pane, not the whole pane
		room_mask = step(0.25, f.x) * step(f.x, 0.75) * step(0.3, f.y) * step(f.y, 0.75);
	} else if (k > 3.5 && k < 4.5) {
		// shingles: overlapping rows, each tile a little different
		float row = floor(UV.y / 0.32);
		float x = UV.x / 0.45 + mod(row, 2.0) * 0.5;
		float t = h21(vec2(floor(x), row));
		float fy = fract(UV.y / 0.32);
		shade = 0.82 + 0.2 * t - 0.18 * (1.0 - smoothstep(0.0, 0.25, fy)) - 0.08 * step(fract(x), 0.05);
		rough = 0.9;
	} else if (k > 4.5) {
		// flat roof: gravel and a few stains
		shade = 0.8 + 0.25 * fbm(wpos.xz * 4.0) - 0.1 * smoothstep(0.6, 0.8, fbm(wpos.xz * 0.3));
		rough = 1.0;
	}
	vec3 base = col * shade;
	// glass: dark, reflecting a little sky toward the top; at night some windows are lit
	float lit = step(0.66, h21(cell + vec2(seed * 3.0 + 1.0, seed + 7.0))) * night * room_mask;
	float tint = h21(cell + vec2(seed + 11.0, 3.0));
	vec3 sky = mix(vec3(0.16, 0.24, 0.32), vec3(0.55, 0.7, 0.82), clamp(glass_v, 0.0, 1.0)) * mix(1.0, 0.25, night);
	if (k > 2.5 && k < 3.5) sky = mix(col * 0.6, vec3(0.6, 0.76, 0.88), clamp(glass_v * 1.5, 0.0, 1.0) * 0.6) * mix(1.0, 0.3, night);
	// a lit room: a dim, warm lamp glow, brighter at the top
	vec3 room = mix(vec3(0.95, 0.58, 0.28), vec3(1.0, 0.74, 0.45), tint) * (0.7 + 0.3 * clamp(glass_v, 0.0, 1.0));
	vec3 gcol = mix(sky, room * 0.35, lit);
	vec3 albedo = mix(base, frame_col, frame);
	albedo = mix(albedo, gcol, glass);
	ALBEDO = albedo;
	ROUGHNESS = mix(rough, 0.08, glass * (1.0 - lit));
	METALLIC = 0.0;
	SPECULAR = mix(0.35, 0.8, glass);
	EMISSION = room * lit * glass * 0.38;
}
