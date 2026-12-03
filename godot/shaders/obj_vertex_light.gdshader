// Oświetlenie obiektów dynamicznych w misjach jak w Cc.dll (Etap 132) [kod]:
// - światła = CcLight pokoju obiektu (CcObject::AddAffectingLights 0x10021150: lista pokoju +0x30 i pokoju +0x2c;
//   tylko włączone +0x155, natężenie > 0; światła z teksturą mapy idą do rzutowania — w poziomach takich nie ma);
// - CcLight::LitPoint (0x10007760): d = światło − punkt, gdy d·N ≥ 0 i |d| < zasięg: k = (d·N)/|d|, przy |d| > promień
//   wewnętrzny k ·= (zasięg − |d|)·1/(zasięg − wewn.) (0x100079a8), k ·= natężenie; akumulator ·= (1 − k·kolor);
// - jasność wierzchołka: clamp(1 − (1 − kolor1)·(1 − kolor2·L)), L = 1 − akumulator [kod: wzorzec CcLight 0x10008d0f…; zapis X wierzchołka obiektu nieodczytany — uproszczenie] (Cc 0x10016800…);
// - tekstura mnożona w przestrzeni ekranu, wartość w wierzchołkach (Gouraud).
// Warianty: OA_ALPHA, OA_SCISSOR, bez odrzucania tylnych ścian — dopisywane przez mission_game.gd.
// OA_VCBASE (Etap 137): podstawą zamiast kolor1 jest kolor wierzchołka (farba z pliku) — obiekty domu niepomalowane
// przy wczytaniu; render Cc 0x10017d63: farba wielokąta (+0x18), gdy istnieje, inaczej kolor1 materiału [kod].
// Etap 139: renderer gl_compatibility liczy i wyświetla kolory bez konwersji sRGB (tekstura source_color, ALBEDO
// i COLOR trafiają na ekran wprost) [pomiar work/pomiary/etap139/godot_kolory.gd] — mnożenie wprost, jak D3D MODULATE.
shader_type spatial;
render_mode unshaded, cull_back;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_tex = false;
uniform vec3 base_color = vec3(1.0);
uniform vec3 c1 = vec3(0.25);
uniform vec3 c2 = vec3(1.0);
uniform float alpha_mul = 1.0;
uniform int light_count = 0;
uniform vec3 light_pos[8];
uniform vec3 light_col[8];
uniform vec4 light_par[8];   // promień wewnętrzny, zasięg, 1/(zasięg − wewn.), natężenie
// Etap 164 (R58): maska zasłonięcia świateł przy malowaniu obiektów statycznych (UV2.x, bit i = światło i zasłonięte
// odcinkiem światło → wierzchołek w statycznym BSP pokoju; PaintObject z cieniami, Cc 0x10007cb0) [kod; liczona w porcie]
uniform bool use_mask = false;

// Etap 282 (E5) [rozszerzenie]: OA_PIXEL — ten sam wzór LitPoint liczony w każdym pikselu (położenie i normalna
// interpolowane) zamiast w wierzchołkach (Gouraud oryginału); maska zasłonięcia zostaje wierzchołkowa.
varying vec3 bright;
varying vec3 v_wp;
varying vec3 v_wn;
varying vec3 v_base;
varying flat float v_mask;

vec3 lit(vec3 wp, vec3 wn, int mask, vec3 base1) {
	vec3 acc = vec3(1.0);
	for (int i = 0; i < 8; i++) {
		if (i >= light_count) {
			break;
		}
		if (use_mask && ((mask >> i) & 1) == 1) {
			continue;
		}
		vec4 lp = light_par[i];
		vec3 d = light_pos[i] - wp;
		float dn = dot(d, wn);
		float d2 = dot(d, d);
		if (dn >= 0.0 && d2 < lp.y * lp.y) {
			float dist = sqrt(d2);
			float k = dn / max(dist, 1e-6);
			if (dist > lp.x) {
				k *= (lp.y - dist) * lp.z;
			}
			k *= lp.w;
			acc *= vec3(1.0) - k * light_col[i];
		}
	}
	vec3 L = vec3(1.0) - acc;
	vec3 c = (vec3(1.0) - base1) * (vec3(1.0) - L * c2);
	return clamp(vec3(1.0) - c, 0.0, 1.0);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
#ifdef OA_VCBASE
	vec3 base1 = COLOR.rgb;   // ccf2gltf ≥ 0.6.4: wartości silnika
#else
	vec3 base1 = c1;
#endif
#ifdef OA_PIXEL
	v_wp = wp;
	v_wn = wn;
	v_base = base1;
	v_mask = UV2.x;
	bright = vec3(1.0);
#else
	bright = lit(wp, wn, int(UV2.x + 0.5), base1);
#endif
}

void fragment() {
	vec4 t = has_tex ? texture(tex, UV) : vec4(base_color, 1.0);
#ifdef OA_PIXEL
	vec3 br = lit(v_wp, normalize(v_wn), int(v_mask + 0.5), v_base);
#else
	vec3 br = bright;
#endif
	ALBEDO = t.rgb * br;
#ifdef OA_ALPHA
	ALPHA = t.a * alpha_mul;
#endif
#ifdef OA_SCISSOR
	if (t.a < 0.5) {
		discard;
	}
#endif
}
