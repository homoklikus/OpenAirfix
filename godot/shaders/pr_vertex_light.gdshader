// Oświetlenie podglądu pokoju malowania jak w Cc.dll (Etap 131) [kod]:
// - CcLight::LitPoint (0x10007760): d = światło − punkt, gdy d·N ≥ 0 i |d| < zasięg: k = (d·N)/|d|,
//   powyżej promienia wewnętrznego k ·= (zasięg − |d|)·+0x118 (= 1/(zasięg − wewn.), 0x100079a8), k ·= natężenie;
//   akumulator ·= (1 − k·kolor światła) — światła składają się „1 − Π(1 − k)”;
// - oświetlanie wierzchołka (0x10016800…, 0x10017e0a / 0x10018d07…0x10018cfe): c = (1 − kolor1 materiału)·
//   (1 − L·kolor2 materiału), jasność = clamp(1 − c, 0, 1)·fog_ambient (= 1); kolor1/kolor2 = chunk 0x2140
//   (+0x44 / +0x50 CcMaterial, zapis 0x100265a7…0x100265be); L = 1 − akumulator [kod: wzorzec CcLight 0x10008d0f…; zapis X nieodczytany — uproszczenie];
// - wynik mnoży teksturę w przestrzeni ekranu, wartość liczona w wierzchołkach (Gouraud).
// Warianty: OA_ALPHA (mieszanie alfy), OA_SCISSOR (przycinanie) — dopisywane przez paintroom.gd.
// Etap 139: renderer gl_compatibility liczy i wyświetla kolory bez konwersji sRGB (tekstura source_color, ALBEDO
// i COLOR trafiają na ekran wprost) [pomiar work/pomiary/etap139/godot_kolory.gd] — mnożenie wprost, jak D3D MODULATE.
shader_type spatial;
render_mode unshaded, cull_back;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_tex = false;
uniform vec3 base_color = vec3(1.0);
uniform vec3 c1 = vec3(0.25);
uniform vec3 c2 = vec3(1.0);
uniform vec3 light_pos[3];
uniform float light_inner = 1.0;
uniform float light_range = 2.0;
uniform float light_att = 1.0;
uniform float light_int = 1.0;
uniform float alpha_mul = 1.0;

varying vec3 bright;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 acc = vec3(1.0);
	for (int i = 0; i < 3; i++) {
		vec3 d = light_pos[i] - wp;
		float dn = dot(d, wn);
		float d2 = dot(d, d);
		if (dn >= 0.0 && d2 < light_range * light_range) {
			float dist = sqrt(d2);
			float k = dn / max(dist, 1e-6);
			if (dist > light_inner) {
				k *= (light_range - dist) * light_att;
			}
			k *= light_int;
			acc *= vec3(1.0) - vec3(k);
		}
	}
	vec3 L = vec3(1.0) - acc;
	vec3 c = (vec3(1.0) - c1) * (vec3(1.0) - L * c2);
	bright = clamp(vec3(1.0) - c, 0.0, 1.0);
}

void fragment() {
	vec4 t = has_tex ? texture(tex, UV) : vec4(base_color, 1.0);
	ALBEDO = t.rgb * bright;
#ifdef OA_ALPHA
	ALPHA = t.a * alpha_mul;
#endif
#ifdef OA_SCISSOR
	if (t.a < 0.5) {
		discard;
	}
#endif
}
