// Etap 310 [rozszerzenie, zasób własny]: ruchome kaustyki na dnie i ścianach niecki — dodatkowy przebieg (next_pass)
// na materiale kafli; świeci tylko poniżej lustra wody (water_y w układzie siatki), słabnie z głębokością.
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, shadows_disabled, specular_disabled, fog_disabled;

uniform float water_y = -0.6;
uniform float strength = 0.38;
uniform float cell = 1.15;
uniform vec3 tint : source_color = vec3(0.85, 0.97, 1.0);

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// F2 − F1 komórek Woronoja z ruchomymi punktami — jasne „żyłki” na granicach komórek
float ridges(vec2 p, float t) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0, d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash2(i + g);
			o = 0.5 + 0.42 * sin(t + 6.2831 * o);
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return 1.0 - smoothstep(0.0, 0.16, d2 - d1);
}

void fragment() {
	float depth = water_y - lpos.y;
	if (depth < 0.02) { discard; }
	vec2 p = (lpos.xz + vec2(lpos.y * 0.3)) / cell;
	if (abs(NORMAL.y) < 0.5) { p = vec2(lpos.x + lpos.z, lpos.y * 1.6) / cell; }   // ściany niecki
	float t = TIME * 0.9;
	float c = ridges(p, t) * 0.65 + ridges(p * 1.9 + vec2(3.7, 1.3), t * 1.3) * 0.45;
	c = c * c;
	float fade = clamp(depth * 4.0, 0.0, 1.0) * mix(1.0, 0.55, clamp(depth / 5.0, 0.0, 1.0));
	ALBEDO = tint * c * strength * fade;
}
