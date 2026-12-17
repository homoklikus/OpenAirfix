// Etap 310 (E9/E10) [rozszerzenie, zasób własny]: woda basenów Rozszerzonego — falująca, przejrzysta z góry,
// lustrzana pod kątem (Fresnel), odblaski świetlików. Zastępuje płaską teksturę woda.png (wyglądała jak lód).
// Działa w rendererze Compatibility (bez tekstury ekranu i głębi).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, specular_disabled;

uniform vec3 shallow : source_color = vec3(0.10, 0.62, 0.78);   // kolor patrząc z góry (płytko, jasne dno)
uniform vec3 deep : source_color = vec3(0.02, 0.33, 0.52);      // kolor pod kątem
uniform vec3 sky : source_color = vec3(0.86, 0.94, 1.0);        // odbicie świetlików / nieba
uniform vec3 roof : source_color = vec3(0.62, 0.52, 0.40);      // odbicie stropu
uniform float alpha_top = 0.36;   // przezroczystość z góry (widać dno i kaustyki)
uniform float wave_scale = 1.0;
uniform float speed = 1.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// wysokość fali: kilka kierunkowych sinusoid + drobna „zmarszczka”
float wave(vec2 p, float t) {
	float h = 0.0;
	h += sin(dot(p, vec2(0.82, 0.57)) * 0.9 + t * 1.1) * 0.50;
	h += sin(dot(p, vec2(-0.45, 0.89)) * 1.6 + t * 1.5) * 0.30;
	h += sin(dot(p, vec2(0.97, -0.24)) * 2.7 + t * 2.1) * 0.16;
	h += sin(dot(p, vec2(-0.71, -0.70)) * 4.3 + t * 2.9) * 0.08;
	h += sin(dot(p, vec2(0.31, 0.95)) * 7.1 + t * 3.7) * 0.04;
	return h;
}

void fragment() {
	float t = TIME * speed;
	vec2 p = wpos.xz * wave_scale;
	float e = 0.06;
	float h0 = wave(p, t);
	float hx = wave(p + vec2(e, 0.0), t) - h0;
	float hz = wave(p + vec2(0.0, e), t) - h0;
	vec3 n = normalize(vec3(-hx / e * 0.22, 1.0, -hz / e * 0.22));
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 v = normalize(cam - wpos);
	if (v.y < 0.0) { n.y = -n.y; }   // spod wody (kamera pod lustrem)
	float cosv = clamp(abs(dot(n, v)), 0.0, 1.0);
	float fres = 0.03 + 0.97 * pow(1.0 - cosv, 5.0);
	vec3 r = reflect(-v, n);
	// odbicie: strop z pasami świetlików (wzdłuż osi x co ~8 j.)
	float strip = smoothstep(0.35, 0.65, sin(wpos.x * 0.39 + r.x * 6.0) * 0.5 + 0.5);
	vec3 refl = mix(roof, sky, clamp(strip * smoothstep(0.15, 0.7, r.y) + 0.25, 0.0, 1.0));
	vec3 base = mix(shallow, deep, smoothstep(0.15, 1.0, 1.0 - cosv));
	// odblaski: ostre błyski od świetlików nad basenem
	float spec = pow(max(dot(r, normalize(vec3(0.25, 1.0, 0.15))), 0.0), 220.0) * 1.6
	           + pow(max(dot(r, normalize(vec3(-0.4, 1.0, -0.3))), 0.0), 400.0) * 1.2;
	ALBEDO = mix(base, refl, fres) + vec3(spec);
	ALPHA = clamp(mix(alpha_top, 0.92, fres) + spec * 0.6, 0.0, 1.0);
}
