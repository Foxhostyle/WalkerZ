extends RefCounted
## Les matières de la vitrine. Tout est calculé par de petits programmes (shaders) : aucun
## fichier d'image. Le relief vient d'une hauteur calculée, pas d'une texture.
## "regler" change un paramètre partout à la fois (l'humidité, par exemple).

const COMMUN := """
varying vec3 wp;
varying vec3 wn;
uniform float humidite = 0.5;
uniform float sol_y = 0.22;

float h13(vec3 p){ p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float h12(vec2 p){ vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vn(vec3 p){
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h13(i), h13(i + vec3(1,0,0)), f.x), mix(h13(i + vec3(0,1,0)), h13(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h13(i + vec3(0,0,1)), h13(i + vec3(1,0,1)), f.x), mix(h13(i + vec3(0,1,1)), h13(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p){ float a = 0.5; float s = 0.0; for (int i = 0; i < 4; i++){ s += a * vn(p); p = p * 2.03 + vec3(11.7); a *= 0.5; } return s; }
float fbm2(vec3 p){ return 0.65 * vn(p) + 0.35 * vn(p * 2.3 + vec3(5.1)); }
// Relief : penche la normale selon la pente de la hauteur h (en mètres) vue à l'écran.
vec3 bosse(vec3 n, vec3 p, float h){
	vec3 dpx = dFdx(p); vec3 dpy = dFdy(p);
	float dhx = dFdx(h); float dhy = dFdy(h);
	vec3 r1 = cross(dpy, n); vec3 r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	vec3 g = sign(det) * (dhx * r1 + dhy * r2);
	return normalize(abs(det) * n - g);
}
// Coordonnées à plat sur un mur ou un sol, selon son orientation.
vec2 plan(vec3 p, vec3 n){
	if (abs(n.y) > 0.7) { return p.xz; }
	return abs(n.x) > abs(n.z) ? vec2(p.z, p.y) : vec2(p.x, p.y);
}
// Maçonnerie de pierres irrégulières : x = hasard par pierre, y = relief (0 joint, 1 pierre).
vec2 pierres(vec2 q){
	q.y += (vn(vec3(q * 1.1, 4.0)) - 0.5) * 0.09;
	float rh = 0.17;
	float row = floor(q.y / rh);
	float w = 0.2 + 0.3 * h12(vec2(row, 9.0));
	float cx = q.x / w + h12(vec2(row, 3.0)) + (vn(vec3(q.x * 2.0, row, 1.0)) - 0.5) * 0.5;
	vec2 f = vec2(fract(cx), fract(q.y / rh));
	float rnd = h12(vec2(floor(cx), row));
	vec2 d = min(f, 1.0 - f) * vec2(w, rh);
	float edge = min(d.x, d.y) + (vn(vec3(q * 22.0, 1.0)) - 0.5) * 0.03;
	return vec2(rnd, smoothstep(0.004, 0.035, edge));
}
"""

const VERTEX_MONDE := """
void vertex(){
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
"""

const MUR := """
shader_type spatial;
uniform int mode = 0; // 0 crépi extérieur, 1 pierre, 2 plâtre intérieur
uniform vec3 teinte : source_color = vec3(0.62, 0.58, 0.5);
uniform float sommet = 0.0; // 1 : la couleur de la pièce teinte le mur (façades des villes)
""" + COMMUN + VERTEX_MONDE + """
void fragment(){
	vec2 q = plan(wp, wn);
	float hy = wp.y - sol_y;
	vec3 col; float rough; float h;
	vec2 st = pierres(q);
	vec3 col_pierre = mix(vec3(0.15, 0.145, 0.135), vec3(0.3, 0.28, 0.25), st.x * st.x) * (0.7 + 0.6 * fbm2(wp * 7.0));
	col_pierre = mix(vec3(0.2, 0.185, 0.16), col_pierre, st.y);
	float h_pierre = st.y * 0.02 + fbm2(wp * 45.0) * 0.004 * st.y;
	if (mode == 1) {
		col = col_pierre; h = h_pierre; rough = 0.92;
	} else {
		float grain = fbm(wp * 42.0);
		float large = fbm(wp * 1.1 + 3.0);
		col = teinte * mix(vec3(1.0), COLOR.rgb, sommet) * (0.82 + 0.3 * large) * (0.94 + 0.12 * grain);
		h = grain * 0.004 + fbm2(wp * 6.0) * 0.003;
		rough = 0.96;
		if (mode == 0) {
			// Là où l'enduit est tombé, la pierre réapparaît.
			float trou = smoothstep(0.60, 0.63, fbm(wp * 0.8 + 21.0) + 0.10 * smoothstep(1.6, 0.0, hy));
			col = mix(col, col_pierre * 0.9, trou);
			h = mix(h + 0.012, h_pierre, trou);
			// Coulures sombres : sous le toit et sous les appuis, en filets verticaux.
			float filet = vn(vec3(q.x * 9.0, q.y * 0.5, 4.0)) * 0.6 + vn(vec3(q.x * 31.0, q.y * 0.8, 9.0)) * 0.4;
			float haut = smoothstep(1.3, 2.9, hy);
			col *= 1.0 - smoothstep(0.45, 0.8, filet) * haut * 0.38;
			// Fissures fines.
			float fis = abs(fbm(vec3(q * 1.6, 2.0)) - 0.5);
			col *= 1.0 - (1.0 - smoothstep(0.0, 0.006, fis)) * 0.35;
		} else {
			// Intérieur : papier jauni, traces d'humidité vers le plafond.
			float tache = smoothstep(0.55, 0.8, fbm(wp * 1.7 + 8.0)) * smoothstep(1.2, 2.6, hy);
			col = mix(col, col * vec3(0.62, 0.55, 0.42), tache * 0.7);
		}
	}
	if (mode != 2) {
		// Pied de mur : éclaboussures de terre, puis mousse dans les zones qui restent humides.
		float pied = smoothstep(0.75, 0.0, hy + (fbm2(wp * 2.4) - 0.5) * 0.5);
		col = mix(col, col * vec3(0.5, 0.45, 0.36), pied * 0.75);
		float mousse = smoothstep(0.5, 0.72, fbm(wp * 2.6 + 7.0)) * smoothstep(1.5, 0.1, hy) * (0.5 + 0.5 * step(wn.z, -0.5) + 0.3 * step(0.5, abs(wn.x)));
		col = mix(col, vec3(0.13, 0.16, 0.08) * (0.7 + 0.6 * vn(wp * 60.0)), clamp(mousse, 0.0, 1.0) * 0.8);
		float mouille = clamp(humidite * (0.35 + pied * 0.9), 0.0, 1.0);
		col *= 1.0 - 0.3 * mouille;
		rough = mix(rough, 0.5, mouille * 0.7);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	NORMAL = bosse(NORMAL, VERTEX, h);
}
"""

const BOIS := """
shader_type spatial;
uniform vec3 teinte : source_color = vec3(0.34, 0.27, 0.19);
uniform float usure = 0.6;     // 0 bois neuf, 1 bois gris de pluie
uniform float echelle = 1.0;
uniform float brillance = 0.0; // bois ciré (meubles)
""" + COMMUN + VERTEX_MONDE + """
void fragment(){
	float a = COLOR.a;
	vec2 uv = UV * echelle + vec2(a * 13.0, a * 5.0);
	float veine = fbm(vec3(uv.x * 1.6, uv.y * 34.0, a * 9.0));
	float fibre = vn(vec3(uv.x * 9.0, uv.y * 260.0, a * 3.0));
	float noeud = smoothstep(0.035, 0.0, abs(length(vec2(fract(uv.x * 0.7 + a) - 0.5, (fract(uv.y * 4.0 + a * 3.0) - 0.5) * 0.22)) - 0.03));
	vec3 col = teinte * COLOR.rgb * (0.62 + 0.75 * veine) * (0.9 + 0.2 * fibre);
	float gris = usure * (0.55 + 0.6 * fbm2(vec3(uv.x * 0.8, uv.y * 6.0, a * 4.0)));
	col = mix(col, vec3(0.33, 0.32, 0.30) * (0.6 + 0.7 * veine), clamp(gris, 0.0, 1.0));
	col *= 1.0 - noeud * 0.5;
	// Fentes le long du fil sur le bois vieux.
	float fente = smoothstep(0.71, 0.75, vn(vec3(uv.x * 0.9, uv.y * 55.0, a * 7.0))) * usure;
	col *= 1.0 - fente * 0.6;
	float hy = wp.y - sol_y;
	float pied = smoothstep(0.45, 0.0, hy + (fbm2(wp * 3.0) - 0.5) * 0.3) * usure;
	col = mix(col, col * vec3(0.5, 0.5, 0.38), pied * 0.7);
	float mouille = humidite * usure;
	ALBEDO = col * (1.0 - 0.28 * mouille);
	ROUGHNESS = mix(mix(0.88, 0.55, mouille * 0.6), 0.38, brillance);
	NORMAL = bosse(NORMAL, VERTEX, (veine * 0.003 + fibre * 0.0012 - fente * 0.004) * (0.4 + usure));
}
"""

const TOIT := """
shader_type spatial;
""" + COMMUN + VERTEX_MONDE + """
void fragment(){
	// UV en mètres : u le long du faîtage, v dans le sens de la pente.
	float lv = 0.13; float lu = 0.17;
	float row = floor(UV.y / lv);
	float cu = UV.x / lu + mod(row, 2.0) * 0.5;
	float tile = floor(cu);
	vec2 f = vec2(fract(cu), fract(UV.y / lv));
	float rnd = h12(vec2(tile, row));
	float rnd2 = h12(vec2(tile + 17.0, row + 5.0));
	float joint = smoothstep(0.0, 0.04, min(f.x, 1.0 - f.x));
	// Chaque tuile recouvre la suivante : épaisse en bas, avec un bord net.
	float h = f.y * 0.014 + (rnd - 0.5) * 0.006 * f.y + joint * 0.004;
	vec3 col = mix(vec3(0.19, 0.16, 0.14), vec3(0.33, 0.27, 0.22), rnd) * (0.8 + 0.4 * fbm2(wp * 9.0));
	col = mix(col, vec3(0.25, 0.25, 0.26), step(0.82, rnd2) * 0.7);
	col *= 0.72 + 0.28 * joint;
	col *= 0.8 + 0.2 * smoothstep(0.0, 0.25, 1.0 - f.y);
	// Mousse et lichen, surtout vers le bas du pan et dans les creux.
	float m = smoothstep(0.52, 0.7, fbm(wp * 1.9 + 4.0) + 0.12 * (1.0 - f.y));
	col = mix(col, vec3(0.16, 0.19, 0.09) * (0.6 + 0.8 * vn(wp * 50.0)), m * 0.75);
	float lichen = smoothstep(0.74, 0.78, vn(wp * 23.0)) * (1.0 - m);
	col = mix(col, vec3(0.42, 0.43, 0.36), lichen * 0.6);
	ALBEDO = col * (1.0 - 0.25 * humidite);
	ROUGHNESS = mix(0.85, 0.35, humidite * (1.0 - m) * 0.8);
	NORMAL = bosse(NORMAL, VERTEX, h + m * 0.004 * vn(wp * 40.0));
}
"""

const SOL := """
shader_type spatial;
""" + COMMUN + """
varying vec3 masque;
void vertex(){
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	masque = COLOR.rgb;
}
uniform float droite = 0.0; // 1 : la route suit l'axe x en ligne droite (le jeu)
float axe_route(float x){ return (2.6 * sin((x + 14.0) / 34.0) + 0.9 * sin(x / 13.0 + 1.0)) * (1.0 - droite); }
void fragment(){
	float pres = 1.0 - smoothstep(4.0, 14.0, length(VERTEX));
	float n1 = fbm(wp * 3.1);
	float n2 = fbm(vec3(wp.xz * 0.6, 3.0));
	float fin = vn(wp * 70.0);
	float route = smoothstep(0.42, 0.58, masque.r + (n1 - 0.5) * 0.35);
	float terre = smoothstep(0.35, 0.6, masque.g + (n1 - 0.5) * 0.5);
	// Herbe rase et terre sous les brins.
	vec3 col = mix(vec3(0.085, 0.075, 0.045), vec3(0.15, 0.14, 0.07), n2) * (0.8 + 0.4 * fin);
	float h = n1 * 0.012 + fin * 0.002;
	float rough = 0.95;
	// Terre battue et gravier.
	float caillou = smoothstep(0.6, 0.72, vn(wp * 31.0)) * smoothstep(0.3, 0.6, vn(wp * 7.0 + 3.0));
	vec3 col_terre = mix(vec3(0.17, 0.145, 0.115), vec3(0.27, 0.245, 0.21), n2) * (0.85 + 0.3 * fin);
	col_terre = mix(col_terre, vec3(0.25, 0.24, 0.22) * (0.7 + 0.6 * vn(wp * 13.0)), caillou * 0.45 * pres);
	col = mix(col, col_terre, terre);
	h = mix(h, n1 * 0.008 + caillou * 0.004, terre);
	// Chaussée : granulats, rapiéçages, fissures, bande axiale presque effacée.
	float grain = h13(floor(wp * 140.0));
	vec3 col_route = vec3(0.105, 0.105, 0.11) * (0.75 + 0.5 * n2) + vec3(0.05) * step(0.86, grain) * pres;
	float piece = smoothstep(0.58, 0.6, fbm(vec3(wp.xz * 0.23, 9.0)));
	col_route = mix(col_route, col_route * 0.62, piece);
	float fis = abs(fbm(vec3(wp.xz * 0.55, 5.0)) - 0.5);
	float fissure = (1.0 - smoothstep(0.0, 0.004, fis)) * smoothstep(0.5, 0.62, fbm(vec3(wp.xz * 0.21, 14.0)));
	col_route *= 1.0 - fissure * 0.65;
	float e = wp.z - axe_route(wp.x);
	float bande = (1.0 - smoothstep(0.045, 0.06, abs(e))) * step(0.45, fract(wp.x / 6.0)) * smoothstep(0.35, 0.6, fbm(vec3(wp.xz * 1.7, 2.0)));
	col_route = mix(col_route, vec3(0.36, 0.35, 0.33), bande * 0.55);
	// Feuilles et terre ramenées sur les bords de la chaussée.
	float bord = smoothstep(1.4, 2.5, abs(e)) * smoothstep(0.4, 0.62, n1);
	col_route = mix(col_route, vec3(0.16, 0.12, 0.07), bord * 0.7);
	col = mix(col, col_route, route);
	h = mix(h, grain * 0.0006 + n1 * 0.002 - fissure * 0.004, route);
	rough = mix(rough, 0.82, route);
	// Humidité générale, puis flaques dans les creux.
	float creux = fbm(vec3(wp.xz * 0.33, 31.0)) * 0.75 + fbm2(vec3(wp.xz * 1.1, 8.0)) * 0.25;
	float flaque = smoothstep(0.56, 0.6, creux + masque.b * 0.12 - 0.1 * (1.0 - humidite)) * max(route, terre) * smoothstep(0.15, 0.6, humidite);
	float mouille = clamp(humidite * (0.5 + 0.8 * masque.b) * max(route, terre * 0.8), 0.0, 1.0);
	col *= 1.0 - 0.45 * max(mouille, flaque);
	rough = mix(rough, 0.32, mouille);
	rough = mix(rough, 0.03, flaque);
	h *= 1.0 - flaque;
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.5, 0.7, flaque);
	NORMAL = bosse(NORMAL, VERTEX, h);
}
"""

const SIMPLE := """
shader_type spatial;
uniform vec3 teinte : source_color = vec3(0.5);
uniform float rugosite = 0.6;
uniform float metal = 0.0;
uniform float salissure = 0.5;  // terre et poussière, surtout vers le bas
uniform float rouille = 0.0;
uniform float grain = 0.0;      // relief fin
uniform float emission = 0.0;
""" + COMMUN + VERTEX_MONDE + """
void fragment(){
	float n = fbm(wp * 5.0 + 2.0);
	float fin = vn(wp * 90.0);
	vec3 col = teinte * COLOR.rgb;
	float hy = wp.y - sol_y;
	float bas = smoothstep(0.9, 0.0, hy + (n - 0.5) * 0.6);
	float sale = clamp(salissure * (0.25 + 0.9 * bas + 0.5 * smoothstep(0.5, 0.8, n) + 0.4 * max(wn.y, 0.0)), 0.0, 1.0);
	float r = smoothstep(0.62 - rouille * 0.3, 0.75 - rouille * 0.3, fbm(wp * 9.0 + 5.0)) * step(0.001, rouille);
	col = mix(col, vec3(0.2, 0.11, 0.06) * (0.7 + 0.6 * fin), r);
	col = mix(col, vec3(0.2, 0.18, 0.14) * (0.8 + 0.4 * fin), sale * 0.8);
	ALBEDO = col * (1.0 - 0.15 * humidite);
	ROUGHNESS = clamp(mix(rugosite, 0.95, max(sale * 0.8, r)) - humidite * 0.15 * (1.0 - sale), 0.03, 1.0);
	METALLIC = metal * (1.0 - max(r, sale * 0.7));
	EMISSION = teinte * emission;
	NORMAL = bosse(NORMAL, VERTEX, fin * grain * 0.004 + n * grain * 0.004 + r * 0.002 * fin);
}
"""

const ECORCE := """
shader_type spatial;
uniform vec3 teinte : source_color = vec3(0.16, 0.14, 0.12);
""" + COMMUN + VERTEX_MONDE + """
void fragment(){
	float a = COLOR.a;
	float sillon = fbm(vec3(UV.x * 2.2 + a * 20.0, UV.y * 26.0, a * 5.0));
	vec3 col = teinte * COLOR.rgb * (0.5 + 1.0 * sillon);
	// Mousse et lichen du côté humide (nord) et sur le dessus des branches.
	float m = smoothstep(0.42, 0.7, fbm2(wp * 3.0) + 0.3 * max(-wn.z, 0.0) + 0.3 * max(wn.y, 0.0) - 0.15);
	col = mix(col, vec3(0.15, 0.19, 0.09) * (0.6 + 0.8 * vn(wp * 55.0)), m * 0.7);
	float li = smoothstep(0.7, 0.76, vn(wp * 17.0 + 3.0));
	col = mix(col, vec3(0.38, 0.4, 0.34), li * 0.35);
	ALBEDO = col * (1.0 - 0.3 * humidite);
	ROUGHNESS = mix(0.95, 0.6, humidite * 0.7);
	NORMAL = bosse(NORMAL, VERTEX, sillon * 0.012);
}
"""

const HERBE := """
shader_type spatial;
render_mode cull_disabled;
uniform float vent = 1.0;
""" + COMMUN + """
varying float haut;
void vertex(){
	vec3 base = MODEL_MATRIX[3].xyz;
	haut = UV.y;
	float t = TIME * 1.3;
	float rafale = vn(vec3(base.xz * 0.12 + vec2(t * 0.35, t * 0.1), 1.0));
	vec2 pousse = vec2(sin(t + base.x * 0.6 + base.z * 0.4), cos(t * 0.8 + base.z * 0.7)) * 0.03 + vec2(1.0, 0.35) * rafale * 0.10;
	vec3 local = (inverse(mat3(MODEL_MATRIX)) * vec3(pousse.x, 0.0, pousse.y)) * vent * haut * haut;
	VERTEX += local;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(mix(NORMAL, inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0), 0.75));
}
void fragment(){
	vec3 col = COLOR.rgb * mix(0.35, 1.05, haut);
	ALBEDO = col * (1.0 - 0.2 * humidite);
	ROUGHNESS = mix(0.9, 0.55, humidite * haut);
	BACKLIGHT = col * 0.6;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
"""

const FEUILLE := """
shader_type spatial;
render_mode cull_disabled;
""" + COMMUN + VERTEX_MONDE + """
void fragment(){
	float nerv = smoothstep(0.02, 0.0, abs(UV.x - 0.5)) * 0.25;
	vec3 col = COLOR.rgb * (0.75 + 0.5 * vn(wp * 120.0)) * (1.0 - nerv);
	ALBEDO = col * (1.0 - 0.3 * humidite);
	ROUGHNESS = mix(0.85, 0.3, humidite * 0.8);
	BACKLIGHT = col * 0.3;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
"""

## Réglages de chaque matière : [programme, {paramètres}].
## Les personnages et les animaux. Le maillage bouge avec ses os : le grain suit la position
## de repos de chaque sommet (CUSTOM0.xyz) et sa normale de repos (CUSTOM1.xyz), pour ne pas
## glisser sur le corps. CUSTOM0.w dit la matière (voir Matieres.REGIONS) ; l'alpha de la
## couleur est l'ombre des plis, calculée dans Blender. "salete" (par personnage) : de 0 propre
## à 1 couvert de terre et de sang séché.
const VIVANT := """
shader_type spatial;
render_mode cull_disabled;
instance uniform float salete = 0.25;
varying vec3 rp;
varying vec3 rn;
varying float reg;
""" + COMMUN + """
void vertex(){
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	rp = CUSTOM0.xyz;
	rn = normalize(CUSTOM1.xyz + vec3(0.0, 0.0001, 0.0));
	reg = CUSTOM0.w;
}
// Bruit vu à plat sur la surface de repos : trois projections mêlées selon la normale.
vec3 poids3(vec3 n){ vec3 w = pow(abs(n), vec3(4.0)); return w / (w.x + w.y + w.z); }
// Trame d'un tissu : fils croisés (toile), ou en diagonale (sergé du jean).
float trame(vec2 q, float pas, float serge){
	vec2 f = q / pas;
	float a = sin((f.x + serge * f.y) * 6.2832);
	float b = sin((f.y - serge * f.x * 0.0) * 6.2832);
	return 0.5 + 0.25 * a + 0.25 * b * (1.0 - serge);
}
float tri_trame(vec3 p, vec3 n, float pas, float serge){
	vec3 w = poids3(n);
	return trame(p.zy, pas, serge) * w.x + trame(p.xz, pas, serge) * w.y + trame(p.xy, pas, serge) * w.z;
}
// Mailles d'un tricot : des V en colonnes.
float maille(vec3 p, vec3 n){
	vec3 w = poids3(n);
	vec2 q = (w.x > w.z ? p.zy : p.xy) / vec2(0.006, 0.0045);
	float x = fract(q.x) - 0.5;
	float y = fract(q.y + abs(x) * 1.2);
	return smoothstep(0.0, 0.35, y) * smoothstep(1.0, 0.6, y) * (0.6 + 0.4 * smoothstep(0.5, 0.2, abs(x)));
}
void fragment(){
	int r = int(reg + 0.5);
	vec3 col = COLOR.rgb;
	float ao = mix(1.0, COLOR.a, r == 11 ? 0.35 : (r == 0 || r == 8 ? 0.55 : 0.8));
	float rough = 0.9;
	float spec = 0.35;
	float h = 0.0;
	// Le détail fin s'efface au loin (sinon il scintille).
	float loin = clamp(length(fwidth(rp)) * 260.0, 0.0, 1.0);
	float grand = fbm(rp * 4.0 + 1.7);       // nuances larges (délavé, plis)
	float moyen = fbm2(rp * 23.0);
	// Plis : des creux allongés qui suivent le membre (en hauteur).
	float pli = smoothstep(0.35, 0.75, fbm(vec3(rp.x * 9.0, rp.y * 3.2, rp.z * 9.0) + 4.0));
	if (r == 0 || r == 8) {
		// Peau : grain, rougeurs, reflets doux. Morte : marbrures bleuies, veines, cireuse.
		float pore = vn(rp * 900.0);
		col *= 0.92 + 0.16 * moyen;
		col = mix(col, col * vec3(1.08, 0.9, 0.88), smoothstep(0.5, 0.8, grand) * 0.5);
		h = pore * 0.00025 * (1.0 - loin) + moyen * 0.0006;
		rough = 0.58 - 0.08 * moyen;
		spec = 0.45;
		if (r == 8) {
			float marbre = smoothstep(0.45, 0.75, fbm(rp * 9.0 + 9.0));
			col = mix(col, col * vec3(0.72, 0.68, 0.86), marbre * 0.7);
			float veine = 1.0 - smoothstep(0.0, 0.025, abs(fbm(rp * 14.0 + 3.0) - 0.5));
			col = mix(col, vec3(0.16, 0.18, 0.24), veine * 0.45 * (1.0 - loin));
			col *= 0.95 - 0.12 * pli;
			rough = 0.42;
		}
	} else if (r == 1) {
		// Cheveux : mèches fines qui tombent, reflets.
		float meche = vn(vec3(rp.x * 420.0, rp.y * 28.0, rp.z * 420.0));
		col *= 0.78 + 0.4 * meche * (1.0 - loin * 0.6);
		h = meche * 0.0012;
		rough = 0.68;
		spec = 0.3;
	} else if (r == 9 || r == 10) {
		// Poil d'animal : couché vers l'arrière (+z) et vers le bas ; plus long au poitrail (10).
		float poil = fbm2(vec3(rp.x * 160.0, rp.y * 160.0 - rp.z * 60.0, rp.z * 18.0));
		float touffe = fbm(vec3(rp.x * 30.0, rp.y * 30.0, rp.z * 9.0));
		col *= (0.86 + 0.24 * poil * (1.0 - loin * 0.7)) * (0.88 + 0.24 * touffe);
		h = poil * 0.0012 + touffe * 0.0025;
		rough = 0.8;
		spec = 0.3;
	} else if (r == 11) {
		// Truffe, yeux, griffes : lisse et mouillé.
		rough = 0.18;
		spec = 0.6;
	} else if (r == 5) {
		// Cuir ou toile des chaussures : craquelé aux plis, éraflé.
		float crac = vn(rp * 160.0);
		col *= 0.85 + 0.3 * crac;
		col = mix(col, col * 1.6 + 0.05, smoothstep(0.7, 0.85, fbm(rp * 30.0)) * 0.35);
		h = crac * 0.0005;
		rough = 0.55 + 0.3 * grand;
	} else {
		// Tissus. 2 haut (toile épaisse), 3 dessous (chemise fine), 4 bas (jean sergé),
		// 6 gants, 7 cordons et fermetures, 12 tricot, 13 nylon de parka.
		float t;
		if (r == 4) { t = tri_trame(rp, rn, 0.0018, 1.0); }
		else if (r == 12) { t = maille(rp, rn); }
		else if (r == 3) { t = tri_trame(rp, rn, 0.0008, 0.0); }
		else { t = tri_trame(rp, rn, 0.0013, 0.0); }
		t = mix(t, 0.5, loin);
		col *= (r == 12 ? 0.92 : 0.88) + (r == 12 ? 0.14 : 0.22) * t;
		// Délavé par endroits, plus clair aux arêtes usées (genoux, coudes, poches).
		col = mix(col, col * 1.25 + 0.03, smoothstep(0.55, 0.85, grand) * (r == 4 ? 0.7 : 0.35));
		col *= 1.0 - pli * 0.18;
		h = t * (r == 12 ? 0.0007 : 0.0004) + pli * 0.004 + moyen * 0.001;
		rough = (r == 13) ? 0.55 : 0.92;
		spec = (r == 13) ? 0.45 : 0.25;
	}
	// Terre qui monte des pieds, poussière, sang séché çà et là (selon "salete").
	float pied = smoothstep(0.55, 0.0, rp.y + (moyen - 0.5) * 0.3);
	float taches = smoothstep(0.6, 0.8, fbm(rp * 6.0 + 13.0));
	bool peau = r == 0 || r == 8 || r == 11;
	float terre = clamp(salete * (0.25 + pied * 1.2 + taches * 0.6), 0.0, 1.0) * (peau ? 0.3 : 1.0);
	col = mix(col, vec3(0.2, 0.17, 0.12) * (0.8 + 0.4 * moyen), terre * 0.75);
	float sang = smoothstep(0.66, 0.74, fbm(rp * 3.5 + 31.0)) * smoothstep(0.35, 0.8, salete);
	col = mix(col, vec3(0.16, 0.035, 0.03), sang * (peau ? 0.5 : 0.8));
	rough = mix(rough, 0.95, terre * 0.6);
	// La pluie mouille les vêtements : plus sombres, un peu luisants.
	float mouille = humidite * (peau ? 0.15 : 0.8);
	col *= 1.0 - 0.3 * mouille;
	rough = mix(rough, 0.45, mouille * 0.5);
	ALBEDO = col * ao;
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	SPECULAR = spec;
	NORMAL = bosse(NORMAL, VERTEX, h);
}
"""

## Matières du maillage vivant (CUSTOM0.w), d'après le nom de la région dans Blender.
const REGIONS := {"peau": 0, "cheveux": 1, "haut": 2, "dessous": 3, "bas": 4, "chaussure": 5, "gants": 6,
	"detail": 7, "peau_morte": 8, "poil": 9, "poil_long": 10, "lisse": 11, "tricot": 12, "nylon": 13}

const TABLE := {
	"crepi": [MUR, {"mode": 0, "teinte": Color(0.56, 0.52, 0.44)}],
	"pierre": [MUR, {"mode": 1}],
	"platre": [MUR, {"mode": 2, "teinte": Color(0.5, 0.47, 0.4)}],
	"mur_ville": [MUR, {"mode": 0, "teinte": Color(1, 1, 1), "sommet": 1.0}],
	"platre_ville": [MUR, {"mode": 2, "teinte": Color(1, 1, 1), "sommet": 1.0}],
	"sol_ville": [SIMPLE, {"teinte": Color(1, 1, 1), "rugosite": 0.92, "salissure": 0.22, "grain": 1.0}],
	"feuillage": [SIMPLE, {"teinte": Color(1, 1, 1), "rugosite": 1.0, "salissure": 0.08, "grain": 1.0}],
	"tuiles": [TOIT, {}],
	"sol": [SOL, {}],
	"sol_jeu": [SOL, {"droite": 1.0}],
	"bois_gris": [BOIS, {"teinte": Color(0.3, 0.24, 0.17), "usure": 0.85}],
	"bois_volet": [BOIS, {"teinte": Color(0.2, 0.27, 0.25), "usure": 0.5}],
	"bois_charpente": [BOIS, {"teinte": Color(0.2, 0.15, 0.1), "usure": 0.35}],
	"bois_meuble": [BOIS, {"teinte": Color(0.3, 0.2, 0.12), "usure": 0.1, "brillance": 0.5}],
	"plancher": [BOIS, {"teinte": Color(0.33, 0.25, 0.16), "usure": 0.25, "brillance": 0.25}],
	"buche": [BOIS, {"teinte": Color(0.4, 0.31, 0.2), "usure": 0.3, "echelle": 3.0}],
	"zinc": [SIMPLE, {"teinte": Color(0.36, 0.38, 0.39), "rugosite": 0.45, "metal": 0.8, "salissure": 0.35, "rouille": 0.15}],
	"fer": [SIMPLE, {"teinte": Color(0.1, 0.1, 0.1), "rugosite": 0.6, "metal": 0.6, "salissure": 0.3, "rouille": 0.5}],
	"carrosserie": [SIMPLE, {"teinte": Color(0.23, 0.29, 0.31), "rugosite": 0.3, "metal": 0.25, "salissure": 0.75, "rouille": 0.12}],
	"plastique_noir": [SIMPLE, {"teinte": Color(0.035, 0.035, 0.04), "rugosite": 0.7, "salissure": 0.6}],
	"pneu": [SIMPLE, {"teinte": Color(0.03, 0.03, 0.03), "rugosite": 0.9, "salissure": 0.8, "grain": 1.0}],
	"peint": [SIMPLE, {"teinte": Color(1, 1, 1), "rugosite": 0.6, "salissure": 0.3}],
	"email": [SIMPLE, {"teinte": Color(1, 1, 1), "rugosite": 0.25, "salissure": 0.15}],
	"fer_blanc": [SIMPLE, {"teinte": Color(1, 1, 1), "rugosite": 0.3, "metal": 0.9, "salissure": 0.1, "rouille": 0.2}],
	"tissu": [SIMPLE, {"teinte": Color(1, 1, 1), "rugosite": 0.95, "salissure": 0.35, "grain": 0.6}],
	"beton": [SIMPLE, {"teinte": Color(0.4, 0.39, 0.37), "rugosite": 0.9, "salissure": 0.6, "grain": 1.0}],
	"fil": [SIMPLE, {"teinte": Color(0.02, 0.02, 0.02), "rugosite": 0.7, "salissure": 0.0}],
	"flamme": [SIMPLE, {"teinte": Color(1.0, 0.62, 0.22), "rugosite": 1.0, "salissure": 0.0, "emission": 6.0}],
	"sapin": [SIMPLE, {"teinte": Color(0.045, 0.07, 0.05), "rugosite": 0.9, "salissure": 0.0}],
	"verre_sale": [SIMPLE, {"teinte": Color(0.3, 0.32, 0.33), "rugosite": 0.12, "salissure": 0.45}],
	"ecorce": [ECORCE, {}],
	"ecorce_claire": [ECORCE, {"teinte": Color(0.24, 0.22, 0.19)}],
	"herbe": [HERBE, {}],
	"feuille": [FEUILLE, {}],
	"vivant": [VIVANT, {}],
}

static var _cache: Dictionary = {}
static var _shaders: Dictionary = {}


static func get_mat(nom: String) -> Material:
	if _cache.has(nom):
		return _cache[nom]
	var mat: Material
	if nom == "verre":
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.09, 0.11, 0.11, 0.22)
		m.roughness = 0.06
		m.metallic = 0.0
		m.metallic_specular = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat = m
	elif nom == "verre_auto":
		# Les vitres d'une voiture : teintées, mais on voit qui est assis dedans.
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.05, 0.07, 0.07, 0.42)
		m.roughness = 0.08
		m.metallic_specular = 0.8
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat = m
	else:
		var def: Array = TABLE[nom]
		var code: String = def[0]
		if not _shaders.has(code):
			var sh := Shader.new()
			sh.code = code
			_shaders[code] = sh
		var m := ShaderMaterial.new()
		m.shader = _shaders[code]
		var params: Dictionary = def[1]
		for key: String in params:
			m.set_shader_parameter(key, params[key])
		mat = m
	_cache[nom] = mat
	return mat


## Change un paramètre sur toutes les matières créées.
static func regler(param: String, valeur: Variant) -> void:
	for nom: String in TABLE:
		var m := get_mat(nom)
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter(param, valeur)
