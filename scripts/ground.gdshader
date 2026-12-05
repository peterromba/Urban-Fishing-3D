shader_type spatial;
// The ground: vertex colour from the tile type, with a surface pattern in world space so it doesn't
// look tiled. UV2.x picks the surface: 0 grass, 1 fairway, 2 asphalt, 3 sidewalk pavers, 4 concrete
// slabs, 5 plaza pavers, 6 sand, 7 gravel path, 8 bank and walls, 9 runway, 10 lake bed, 11 dock planks.
uniform float wet = 0.0;    // after rain: darker, shinier pavement and puddles
varying flat float kind;
varying vec3 wpos;

void vertex() {
	kind = UV2.x;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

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
float fbm(vec2 p) { return vnoise(p) * 0.5 + vnoise(p * 2.03) * 0.25 + vnoise(p * 4.1) * 0.15 + vnoise(p * 8.3) * 0.1; }

// dark joints between slabs size s (metres), w wide
float joints(vec2 p, vec2 s, float w) {
	vec2 f = fract(p / s) * s;
	return max(step(f.x, w), step(f.y, w));
}

void fragment() {
	vec3 col = to_linear(COLOR.rgb);
	vec2 p = wpos.xz;
	float k = kind;
	float shade = 1.0;
	float rough = 0.95;
	vec3 tint = vec3(1.0);
	if (k < 0.5 || (k > 0.5 && k < 1.5)) {
		// grass: big soft patches of lighter and darker green, fine speckle, a little dry yellow
		float big = fbm(p * 0.08);
		float mid = fbm(p * 0.6);
		float fine = h21(floor(p * 18.0));
		shade = 0.82 + 0.3 * big + 0.12 * mid + 0.08 * (fine - 0.5);
		tint = mix(vec3(1.0), vec3(1.12, 1.05, 0.7), smoothstep(0.62, 0.8, fbm(p * 0.05 + 7.0)) * 0.6);
		if (k > 0.5) {
			// fairway: mowing stripes
			shade *= 0.94 + 0.08 * step(0.5, fract(p.x / 6.0));
		}
	} else if (k < 2.5) {
		// asphalt: speckled, with worn darker patches and cracks
		float speck = h21(floor(p * 30.0));
		shade = 0.9 + 0.1 * speck + 0.12 * (fbm(p * 0.15) - 0.5);
		shade *= 1.0 - 0.15 * smoothstep(0.7, 0.75, fbm(p * 0.9 + 3.0)) * step(0.5, fbm(p * 0.1));
		rough = 0.9;
	} else if (k < 3.5) {
		// sidewalk: 1 m pavers
		vec2 c = floor(p / 1.0);
		shade = 0.92 + 0.1 * h21(c) + 0.05 * (fbm(p * 2.0) - 0.5);
		shade *= 1.0 - 0.3 * joints(p, vec2(1.0), 0.03);
	} else if (k < 4.5) {
		// concrete: 3 m slabs with stains
		vec2 c = floor(p / 3.0);
		shade = 0.93 + 0.07 * h21(c) + 0.1 * (fbm(p * 0.7) - 0.5);
		shade *= 1.0 - 0.25 * joints(p, vec2(3.0), 0.04);
	} else if (k < 5.5) {
		// plaza: small staggered pavers
		vec2 q = p / vec2(0.6, 0.3);
		q.x += mod(floor(q.y), 2.0) * 0.5;
		shade = 0.9 + 0.12 * h21(floor(q));
		vec2 f = fract(q);
		shade *= 1.0 - 0.25 * max(step(f.x, 0.05), step(f.y, 0.1));
	} else if (k < 6.5) {
		// sand: wind ripples and grain
		shade = 0.93 + 0.06 * sin(p.x * 3.0 + fbm(p * 0.5) * 6.0) + 0.06 * (h21(floor(p * 40.0)) - 0.5) + 0.08 * (fbm(p * 0.2) - 0.5);
	} else if (k < 7.5) {
		// gravel path
		shade = 0.85 + 0.2 * h21(floor(p * 14.0)) + 0.08 * (fbm(p * 1.5) - 0.5);
	} else if (k < 8.5) {
		// banks and walls: muddy streaks
		shade = 0.85 + 0.2 * fbm(vec2(p.x + p.y, wpos.y * 3.0));
	} else if (k < 9.5) {
		shade = 0.92 + 0.08 * h21(floor(p * 25.0)) + 0.08 * (fbm(p * 0.1) - 0.5);
	} else if (k > 10.5) {
		// dock planks, 20 cm wide, running across the dock
		float pl = floor(p.y / 0.2);
		shade = 0.85 + 0.18 * h21(vec2(pl, floor(p.x / 2.4 + h21(vec2(pl, 1.0)))));
		shade *= 1.0 - 0.45 * step(fract(p.y / 0.2), 0.08);
		shade *= 0.9 + 0.12 * fbm(vec2(p.x * 3.0, pl));
	} else {
		// the lake bed: silt and weed
		shade = 0.75 + 0.35 * fbm(p * 0.4);
		tint = mix(vec3(1.0), vec3(0.7, 1.05, 0.7), smoothstep(0.55, 0.7, fbm(p * 0.25 + 4.0)));
	}
	vec3 alb = col * shade * tint;
	float spec = 0.3;
	if (wet > 0.01) {
		// roads, pavements, concrete, plazas, the runway and the docks hold water; grass and sand soak it up
		float hard = (k > 1.5 && k < 5.5) || (k > 8.5 && k < 9.5) || k > 10.5 ? 1.0 : 0.0;
		float pud = smoothstep(0.58, 0.66, fbm(p * 0.35 + 3.0)) * hard * smoothstep(0.3, 0.8, wet);
		alb *= 1.0 - wet * (0.12 + 0.2 * hard) - pud * 0.25;
		rough = mix(rough, mix(rough, 0.32, hard), wet);
		rough = mix(rough, 0.04, pud);
		spec = mix(spec, 0.55, max(pud, wet * hard * 0.5));
	}
	ALBEDO = alb;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
