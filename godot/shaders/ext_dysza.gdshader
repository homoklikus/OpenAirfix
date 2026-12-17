// Etap 311 [rozszerzenie]: płomień dopalacza odrzutowca — stożek wzdłuż osi Y siatki (UV.y: 0 przy dyszy, 1 na końcu),
// rdzeń jasny, dalej pomarańcz, „diamenty” fali uderzeniowej, migotanie; moc (0…1) z obrotów silnika.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float power = 1.0;
uniform vec3 core : source_color = vec3(1.0, 0.93, 0.75);
uniform vec3 outer : source_color = vec3(1.0, 0.45, 0.12);
uniform vec3 tipc : source_color = vec3(0.35, 0.45, 1.0);

varying float along;

void vertex() {
	along = 1.0 - UV.y;
}

void fragment() {
	float t = TIME;
	float a = clamp(along, 0.0, 1.0);
	float flick = 0.85 + 0.15 * sin(t * 47.0 + a * 9.0) * sin(t * 31.0);
	float diamonds = 0.55 + 0.45 * pow(abs(sin(a * 22.0 - t * 3.0)), 6.0) * (1.0 - a);
	float rim = 0.35 + 0.65 * pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.2);   // jaśniej w środku stożka
	vec3 c = mix(core, outer, smoothstep(0.0, 0.45, a));
	c = mix(c, tipc, smoothstep(0.55, 1.0, a) * 0.6);
	float fade = (1.0 - smoothstep(0.5, 1.0, a));
	// Etap 312: mieszanie z przezroczystością zamiast dodawania — na jasnym tle (podłoga, niebo) dodawanie dawało
	// prawie biały, niewidoczny płomień; teraz zachowuje barwę (rdzeń żółtobiały, dalej pomarańcz, koniec niebieskawy)
	float k = diamonds * flick * rim * fade * (0.45 + 0.75 * power);
	ALBEDO = c * (0.85 + 0.5 * power);
	ALPHA = clamp(k, 0.0, 0.95);
}
