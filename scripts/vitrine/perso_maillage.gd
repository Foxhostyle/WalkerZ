extends RefCounted
## Fabrique d'un personnage : un squelette et un maillage unique, tous deux générés par le code.
## Le corps est fait de « manches » (des anneaux reliés entre eux) et de « globes » (des
## surfaces fermées sculptées par une fonction : tête, cheveux, yeux). Chaque sommet porte sa
## matière (tissu, peau, cuir...) : le relief, la trame, la crasse et le sang sont calculés à
## l'affichage, sans aucun fichier d'image.
##
## La graine choisit la taille, la corpulence, les vêtements, la coiffure et les blessures.
## La graine 0 est le gabarit de référence.
##
## Repère : le personnage regarde vers -Z, sa droite est +X, le haut est +Y, en mètres.
## Les os n'ont pas de parent : chacun reçoit directement sa pose dans le repère du squelette.

enum { BASSIN, VENTRE, POITRINE, COU, TETE, BRAS_G, BRAS_D, AVANT_G, AVANT_D, MAIN_G, MAIN_D,
		CUISSE_G, CUISSE_D, TIBIA_G, TIBIA_D, PIED_G, PIED_D, BATTE, MACHOIRE }
const NOMS := ["bassin", "ventre", "poitrine", "cou", "tete", "bras_g", "bras_d", "avant_g", "avant_d",
		"main_g", "main_d", "cuisse_g", "cuisse_d", "tibia_g", "tibia_d", "pied_g", "pied_d", "batte", "machoire"]
const COTES := 14

## Matières (lues par le programme d'affichage plus bas).
enum { TISSU, PEAU, CUIR, CHEVEUX, BOIS, JEAN, LAINE, OEIL, VISAGE }

const Tenue := preload("res://scripts/tenue.gd")
const Ref := preload("res://scripts/vitrine/tete_ref.gd")

const AVANT := -PI / 2.0   # angle du milieu du devant sur un anneau du tronc

const PROGRAMME := """
shader_type spatial;
render_mode cull_disabled;
// 0 : vivant ; 1 : mort (peau marbrée, veines sombres, vêtements usés).
uniform float mort = 0.0;
// Le visage qui bouge, propre à chaque personnage : x = paupières fermées (0 à 1), z et w = direction du regard.
instance uniform vec4 visage = vec4(0.0);
varying vec3 rp;              // position du point sur le corps au repos : le motif suit le corps
varying flat float matiere;
varying vec2 oc;              // x : lumière qui arrive (1 = dégagé) ; y : salissure
varying vec3 teinte;
varying float sang;
varying vec4 fq;               // visage : position sur le visage type (x, y), part de face, barbe. Cheveux : z = distance au bord
varying vec2 par;              // clarté des poils, âge

float h13(vec3 p){ p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float vn(vec3 p){
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h13(i), h13(i + vec3(1,0,0)), f.x), mix(h13(i + vec3(0,1,0)), h13(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h13(i + vec3(0,0,1)), h13(i + vec3(1,0,1)), f.x), mix(h13(i + vec3(0,1,1)), h13(i + vec3(1,1,1)), f.x), f.y), f.z);
}
// Relief : penche la normale selon la pente de la hauteur h (en mètres) vue à l'écran.
vec3 bosse(vec3 n, vec3 p, float h){
	vec3 dpx = dFdx(p); vec3 dpy = dFdy(p);
	float dhx = dFdx(h); float dhy = dFdy(h);
	vec3 r1 = cross(dpy, n); vec3 r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	vec3 g = sign(det) * (dhx * r1 + dhy * r2);
	return normalize(abs(det) * n - g);
}

void vertex(){
	rp = CUSTOM0.xyz;
	matiere = CUSTOM0.w;
	oc = UV;
	vec3 c = COLOR.rgb;
	teinte = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
	sang = COLOR.a;
	fq = CUSTOM1;
	par = UV2;
}

void fragment(){
	int m = int(matiere + 0.5);
	// Le détail fin s'efface quand il devient plus petit qu'un point de l'écran.
	float pres = smoothstep(0.005, 0.001, length(fwidth(rp)));
	float large = vn(rp * 7.0);
	float moyen = vn(rp * 31.0 + 7.0);
	vec3 col = teinte;
	float rough = 0.95;
	float spec = 0.3;
	float h = 0.0;
	float duvet = 0.0;
	if (m == 0 || m == 5 || m == 6) {
		// Tissus : plis qui tombent, trame, décoloration aux endroits qui frottent.
		float plis = vn(rp * vec3(19.0, 6.5, 19.0) + 3.0) + 0.5 * vn(rp * vec3(43.0, 16.0, 43.0));
		float trame = vn(rp * (m == 6 ? 240.0 : 520.0));
		col *= 0.82 + 0.22 * large + 0.14 * moyen;
		float use = smoothstep(0.5, 0.85, moyen * 0.55 + large * 0.55);
		col = mix(col, col * 1.22 + 0.012, (0.25 + 0.45 * mort) * use);
		h = plis * 0.0065 + trame * pres * (m == 6 ? 0.0014 : 0.0005);
		col *= 1.0 - (m == 0 ? 0.1 : 0.2) * pres * (trame - 0.5);
		if (m == 5) {
			// Toile épaisse : fines côtes en biais.
			float biais = sin(dot(rp, vec3(1.0, 1.0, 1.0)) * 1500.0);
			col *= 1.0 + 0.1 * pres * biais;
			h += 0.0003 * pres * biais;
		}
		if (m == 6) {
			// Laine : mailles en rangs.
			float rang = sin(rp.y * 900.0);
			col *= 1.0 + 0.14 * pres * rang;
			h += 0.0006 * pres * rang;
		}
		rough = 0.96;
		spec = 0.2;
		duvet = m == 6 ? 0.55 : 0.3;
	} else if (m == 1 || m == 8) {
		// Peau : jamais unie. Morte, elle se marbre et les veines ressortent.
		float marbre = vn(rp * 17.0 + 11.0);
		col *= 0.88 + 0.22 * moyen;
		col = mix(col, col * vec3(0.74, 0.66, 0.68), mort * smoothstep(0.48, 0.74, marbre));
		float veine = smoothstep(0.045, 0.0, abs(vn(rp * 38.0 + 5.0) - 0.5)) * smoothstep(0.5, 0.75, vn(rp * 8.0 + 2.0));
		col = mix(col, col * vec3(0.42, 0.46, 0.56), mort * 0.3 * veine * smoothstep(0.012, 0.003, length(fwidth(rp))));
		h = moyen * 0.0012 + vn(rp * 300.0) * 0.00025 * pres;
		rough = mix(0.6, 0.72, mort);
		spec = 0.35;
		if (m == 8) {
			// Le visage est dessiné point par point sur un visage type : il suit ensuite la forme de chacun.
			vec2 q = fq.xy;
			float f = fq.z;
			float ax = abs(q.x);
			float net = smoothstep(0.004, 0.0012, length(fwidth(q)));
			vec3 c_poil = vec3(par.x) * vec3(1.0, 0.86, 0.72);
			// Oeil : une fente en amande, le globe derrière.
			vec2 e = vec2(ax - 0.031, q.y - 0.013);
			float ex = e.x / 0.0135;
			float amande = max(1.0 - ex * ex, 0.0);
			float bas = -0.0036 * amande;
			float haut0 = mix(0.0052, 0.0044, mort) * amande;
			float haut = mix(haut0, bas, visage.x);   // la paupière descend
			float dedans = min(haut - e.y, e.y - bas);
			float oeil = smoothstep(0.0, 0.0006, dedans) * f;
			float cerne = exp(-pow(e.x / 0.02, 2.0) - pow((e.y + 0.003) / 0.012, 2.0)) * f;
			col = mix(col, col * mix(vec3(0.82, 0.7, 0.7), vec3(0.42, 0.3, 0.34), mort), cerne * 0.85);
			h -= 0.0007 * exp(-pow((e.y - haut0 - 0.0045) / 0.0013, 2.0)) * smoothstep(1.35, 1.0, abs(ex)) * f;
			h -= 0.0005 * exp(-pow((e.y - bas + 0.0065) / 0.0022, 2.0)) * smoothstep(1.3, 0.9, abs(ex)) * f;
			float cils = smoothstep(0.0013, 0.0, abs(dedans)) * smoothstep(1.05, 0.95, abs(ex)) * (e.y > bas + 0.001 ? 1.0 : 0.45);
			col *= 1.0 - 0.7 * cils * f * (1.0 - oeil);
			float r = length(e - vec2(-0.0004 + 0.0034 * visage.z * sign(q.x), 0.0007 + 0.002 * visage.w));
			vec3 blanc = mix(vec3(0.4, 0.36, 0.33), vec3(0.17, 0.165, 0.125), mort);
			blanc = mix(blanc, blanc * vec3(1.0, 0.55, 0.5), 0.5 * smoothstep(0.45, 0.7, vn(vec3(q * 900.0, 2.0))) * mort);
			blanc *= 1.0 - 0.55 * smoothstep(0.004, 0.0135, abs(e.x));
			vec3 iris = mix(vec3(0.075, 0.05, 0.03), vec3(0.2, 0.22, 0.21), mort);
			iris *= 0.6 + 0.8 * vn(vec3(atan(e.y, e.x) * 7.0, r * 700.0, 3.0));
			iris *= 1.0 - 0.5 * smoothstep(0.0042, 0.0056, r);
			vec3 globe = mix(blanc, iris, smoothstep(0.0058, 0.0051, r));
			globe = mix(globe, vec3(0.006), smoothstep(0.0024, 0.0018, r) * mix(1.0, 0.5, mort));
			globe *= mix(0.3, 1.0, smoothstep(0.0, 0.0034, haut - e.y));
			col = mix(col, globe, oeil);
			h *= 1.0 - oeil;
			rough = mix(rough, mix(0.1, 0.35, mort), oeil);
			spec = mix(spec, mix(0.7, 0.4, mort), oeil);
			// Sourcils : des poils couchés vers la tempe.
			float sy = 0.0318 + 0.0035 * sin(clamp((ax - 0.008) / 0.045, 0.0, 1.0) * 3.1416) - 0.006 * smoothstep(0.036, 0.056, ax);
			float sep = 0.0042 * (1.0 - 0.6 * smoothstep(0.028, 0.056, ax));
			float sourcil = smoothstep(sep, sep * 0.3, abs(q.y - sy)) * smoothstep(0.006, 0.012, ax) * smoothstep(0.057, 0.05, ax) * f;
			sourcil *= mix(0.75, 0.45 + 0.7 * vn(vec3(q.x * 1300.0 + q.y * 500.0, q.y * 500.0, 1.0)), net);
			col = mix(col, c_poil * 0.6, clamp(sourcil, 0.0, 1.0) * mix(0.9, 0.6, mort));
			// Narines.
			float narine = exp(-pow((ax - 0.0082) / 0.0038, 2.0) - pow((q.y + 0.0352) / 0.0021, 2.0)) * f;
			col *= 1.0 - 0.85 * narine;
			// Lèvres, et entre elles la bouche : fermée chez le vivant, entrouverte sur les dents chez le mort.
			float xm = q.x / 0.024;
			float lv = clamp(1.0 - xm * xm, 0.0, 1.0);
			float my = q.y + 0.0588;
			float l_haut = 0.0052 * lv * (1.0 - 0.3 * exp(-pow(q.x / 0.004, 2.0)));
			float l_bas = -0.0068 * lv;
			float levre = smoothstep(0.0, 0.0012, min(l_haut - my, my - l_bas)) * step(abs(xm), 1.0) * f;
			vec3 c_levre = mix(col * vec3(0.92, 0.62, 0.6), col * vec3(0.55, 0.44, 0.48), mort);
			c_levre *= 1.0 - 0.25 * net * smoothstep(0.55, 0.8, vn(vec3(q.x * 1500.0, q.y * 150.0, 5.0)));
			col = mix(col, c_levre, levre * 0.9);
			h += 0.0005 * levre;
			// Au-dessus de la ligne de la bouche : rien chez le vivant, les dents du haut chez le mort.
			// Dessous : une bande de sommets que la mâchoire étire en s'ouvrant. Presque invisible bouche fermée.
			float cm = my + 0.0008 * mort;
			float e_bas = mix(0.0012, 0.0036, mort);
			float fente = mix(0.0005 * lv, 0.0036 * clamp(1.0 - pow(q.x / 0.016, 2.0), 0.0, 1.0), mort);
			float o_haut = (1.0 - smoothstep(fente * 0.6, fente, cm)) * step(0.00005, fente) * step(0.0, cm);
			float o_bas = step(cm, 0.0) * smoothstep(-e_bas, -e_bas * 0.9, cm) * smoothstep(0.031, 0.023, ax);
			float ouvert = max(o_haut, o_bas) * f;
			vec3 c_bouche = vec3(0.012, 0.006, 0.006);
			float dent = max(smoothstep(-0.0002, 0.0008, cm) * mort, smoothstep(-e_bas * 0.66, -e_bas * 0.8, cm) * smoothstep(0.022, 0.016, ax));
			float entre = smoothstep(0.08, 0.2, abs(fract(q.x / 0.0042 + 0.5) - 0.5));
			vec3 c_dent = mix(vec3(0.45, 0.42, 0.34), vec3(0.3, 0.27, 0.19), mort);
			c_bouche = mix(c_bouche, c_dent * (0.5 + 0.5 * entre) * (0.6 + 0.6 * vn(vec3(q * 600.0, 9.0))), dent * 0.9);
			col = mix(col, c_bouche, ouvert);
			h -= 0.0012 * ouvert;
			rough = mix(rough, 0.4, ouvert * dent);
			// Pli du nez à la bouche, rides du front : ils se creusent avec l'âge.
			float age = par.y + 0.5 * mort;
			vec2 pa = vec2(0.0135, -0.034); vec2 pb = vec2(0.027, -0.062);
			vec2 ab = pb - pa; vec2 aq = vec2(ax, q.y) - pa;
			float dpli = length(aq - ab * clamp(dot(aq, ab) / dot(ab, ab), 0.0, 1.0));
			float pli = smoothstep(0.0028, 0.0, dpli) * f;
			h -= 0.0007 * (0.3 + age) * pli;
			col *= 1.0 - 0.22 * (0.2 + age) * pli;
			float front = smoothstep(0.042, 0.05, q.y) * smoothstep(0.082, 0.07, q.y) * smoothstep(0.05, 0.035, ax) * f;
			float ride = smoothstep(0.8, 1.0, sin(q.y * 700.0 + 5.0 * vn(vec3(q.x * 55.0, q.y * 30.0, 7.0)))) * smoothstep(0.35, 0.6, vn(vec3(q * 90.0, 4.0))) * front * age * net;
			h -= 0.0004 * ride;
			col *= 1.0 - 0.07 * ride;
			// Barbe naissante : la mâchoire, le menton, le dessus de la lèvre.
			float zone = smoothstep(-0.03, -0.047, q.y) * (1.0 - levre) * (1.0 - ouvert) * smoothstep(0.3, 0.75, f + 0.4);
			float grain = mix(0.5, vn(rp * 1300.0), pres);
			col = mix(col, c_poil * 0.5, fq.w * zone * (0.3 + 0.5 * grain));
			// Le mort : plaies sèches qui ne se sont jamais refermées.
			float plaie = smoothstep(0.8, 0.86, vn(rp * 75.0 + 19.0)) * smoothstep(0.45, 0.6, vn(rp * 13.0 + 3.0)) * mort * (1.0 - oeil);
			col = mix(col, vec3(0.03, 0.014, 0.013), plaie * 0.7);
			h -= 0.0008 * plaie;
			rough = mix(rough, 0.5, plaie);
		}
	} else if (m == 2) {
		// Cuir et caoutchouc : lisses, rayés, ternis par endroits.
		float rayure = vn(rp * vec3(90.0, 260.0, 90.0));
		col *= 0.8 + 0.3 * moyen;
		col = mix(col, col * 1.6 + 0.01, 0.35 * smoothstep(0.62, 0.8, rayure) * pres);
		h = moyen * 0.0012 + rayure * 0.0004 * pres;
		rough = mix(0.5, 0.85, smoothstep(0.3, 0.7, large));
		spec = 0.4;
	} else if (m == 3) {
		// Cheveux : des mèches, pas une calotte.
		float meche = vn(rp * vec3(210.0, 16.0, 210.0));
		float touffe = vn(rp * vec3(48.0, 9.0, 48.0) + 4.0);
		// La chevelure s'effiloche à sa lisière au lieu de finir en dents de scie.
		if (fq.z + (meche - 0.5) * 0.13 + (touffe - 0.5) * 0.05 < 0.0) { discard; }
		col *= 0.75 + 0.3 * meche + 0.2 * touffe;
		h = touffe * 0.004 + meche * 0.0012 * pres;
		rough = 0.72;
		spec = 0.2;
		duvet = 0.1;
	} else if (m == 4) {
		// Bois : fil dans la longueur.
		float fil = vn(rp * vec3(140.0, 5.0, 140.0));
		col *= 0.75 + 0.4 * fil;
		h = fil * 0.0005 * pres;
		rough = 0.7;
	} else {
		// Oeil : la seule surface qui brille.
		rough = 0.3;
		spec = 0.5;
	}
	// Crasse : la boue remonte par le bas et s'accroche par plaques.
	float terre = smoothstep(0.4, 0.72, oc.y + (vn(rp * 23.0 + 5.0) - 0.5) * 0.7 + (large - 0.5) * 0.4);
	col = mix(col, vec3(0.05, 0.042, 0.033) * (0.6 + 0.8 * moyen), terre * 0.8);
	rough = mix(rough, 0.98, terre);
	h += terre * 0.0008;
	// Sang séché : bords déchiquetés, coeur presque noir.
	float bord = sang + (vn(rp * 37.0 + 2.0) - 0.5) * 0.5 + (moyen - 0.5) * 0.3;
	float tache = smoothstep(0.32, 0.5, bord) * step(0.03, sang);
	vec3 rouge = mix(vec3(0.03, 0.007, 0.005), vec3(0.01, 0.004, 0.003), smoothstep(0.5, 0.95, bord));
	col = mix(col, rouge, tache * 0.93);
	rough = mix(rough, m == 1 ? 0.45 : 0.82, tache);
	// Les fibres accrochent la lumière rasante.
	float rasant = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	col += col * duvet * rasant;
	ALBEDO = col * mix(0.5, 1.0, oc.x);
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = oc.x;
	AO_LIGHT_AFFECT = 0.5;
	NORMAL = bosse(NORMAL, VERTEX, h);
}
"""

var m: Dictionary = {}            # mesures du corps
var st: Dictionary = {}           # apparence : vêtements, teintes, coiffure
var repos: Array[Transform3D] = []  # pose de repos de chaque os
var squelette: Skeleton3D
var corps: MeshInstance3D

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _b := PackedInt32Array()
var _w := PackedFloat32Array()
var _i := PackedInt32Array()
var _x := PackedFloat32Array()    # position au repos + matière
var _uv := PackedVector2Array()   # lumière reçue, salissure
var _x1 := PackedFloat32Array()   # visage : (x, y, face, barbe) ; cheveux : distance au bord
var _uv2 := PackedVector2Array()  # clarté des poils, âge
var _q1 := [0.0, 0.0, 1.0, 0.0]   # valeurs du prochain sommet
var _q2 := Vector2.ZERO
var _fq := Vector3.ZERO           # dernier point calculé par _forme_tete, sur le visage type
var _vis := {}                    # traits du visage
var _type := ""
var _rng := RandomNumberGenerator.new()
var _mat := TISSU
var _cotes := COTES
var _tr: Array = []               # sections du tronc, pour poser des choses dessus
var _mort := false
var _ts := 1.0                    # échelle de la tête
var _coiffure := ""
var _c_peau := Color.WHITE
var _c_cheveux := Color.BLACK

static var _programme: Shader
static var _matieres := {}


## Repère d'un os : son axe Y suit "y", son axe Z s'approche de "vers".
static func base(y: Vector3, vers: Vector3) -> Basis:
	y = y.normalized()
	var x := y.cross(vers)
	if x.length() < 0.0001:
		x = y.cross(Vector3.RIGHT)
		if x.length() < 0.0001:
			x = y.cross(Vector3.UP)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


static func mesures(type: String, graine: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([type, graine])
	var s := 1.0 if graine == 0 else rng.randf_range(0.92, 1.06)   # taille
	var c := 1.0 if graine == 0 else rng.randf_range(0.88, 1.2)    # corpulence
	if type == "zombie":
		c *= 0.96
	var out := {
		"s": s, "c": c,
		"cheville": 0.085 * s, "tibia": 0.425 * s, "cuisse": 0.43 * s,
		"hanche_x": 0.092 * s * c, "hanche_bas": 0.06 * s,
		"ventre": 0.12 * s, "poitrine": 0.16 * s, "cou": 0.25 * s, "tete": 0.07 * s,
		"epaule": Vector3(0.185 * s * c, 0.19 * s, 0.0),
		"bras": 0.29 * s, "avant": 0.255 * s, "main": 0.08 * s,
		"talon": 0.065 * s, "avant_pied": 0.165 * s, "pointe": 0.2 * s,
		"batte": 0.8,
	}
	out["bassin_y"] = out["cheville"] + out["tibia"] + out["cuisse"] + out["hanche_bas"]
	out["jambe"] = out["tibia"] + out["cuisse"]
	return out


## L'apparence d'un personnage. Toutes les teintes sont ternes : gris, beige sale,
## vert-de-gris, brun, bleu délavé. Le rouge est réservé au sang.
static func apparence(type: String, graine: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([type, graine, 11])
	var cheveux := [Color(0.085, 0.078, 0.07), Color(0.15, 0.115, 0.085), Color(0.31, 0.3, 0.28),
			Color(0.25, 0.2, 0.14), Color(0.05, 0.048, 0.045), Color(0.2, 0.15, 0.11)]
	var bas := [Color(0.2, 0.185, 0.165), Color(0.125, 0.135, 0.16), Color(0.17, 0.2, 0.25),
			Color(0.23, 0.23, 0.19), Color(0.1, 0.1, 0.105), Color(0.27, 0.25, 0.21)]
	if type == "zombie":
		var peaux := [Color(0.45, 0.48, 0.41), Color(0.48, 0.47, 0.43), Color(0.5, 0.46, 0.39),
				Color(0.34, 0.32, 0.28), Color(0.44, 0.44, 0.42), Color(0.4, 0.42, 0.36)]
		var hauts := [Color(0.37, 0.38, 0.39), Color(0.43, 0.4, 0.34), Color(0.27, 0.31, 0.29),
				Color(0.27, 0.23, 0.195), Color(0.25, 0.29, 0.34), Color(0.47, 0.46, 0.43),
				Color(0.16, 0.16, 0.17), Color(0.33, 0.3, 0.26)]
		if graine == 0:
			return {"peau": peaux[0], "haut": "chemise", "c_haut": hauts[0], "c_bas": bas[0], "jean": false,
					"coiffure": "court", "c_cheveux": cheveux[0], "pied_nu": [true, false],
					"arrachee": 0, "plaies": [0, 1, 4, 5], "ventre": 1.0}
		var haut: String = ["chemise", "chemise", "tshirt", "tshirt", "pull", "veste"][r.randi() % 6]
		var i_bas := r.randi() % bas.size()
		var plaies := []
		for k in 8:
			if r.randf() < 0.42:
				plaies.append(k)
		if plaies.is_empty():
			plaies.append(r.randi() % 8)
		var nu := r.randf()
		return {"peau": peaux[r.randi() % peaux.size()], "haut": haut,
				"c_haut": hauts[r.randi() % hauts.size()], "c_bas": bas[i_bas], "jean": i_bas == 2 or i_bas == 1,
				"coiffure": ["ras", "court", "court", "long", "degarni"][r.randi() % 5],
				"c_cheveux": cheveux[r.randi() % cheveux.size()],
				"pied_nu": [nu < 0.3, nu > 0.85],
				"arrachee": r.randi() % 3 - 1,   # manche arrachée : aucune, gauche ou droite
				"plaies": plaies, "ventre": r.randf_range(0.9, 1.12)}
	var peaux_v := [Color(0.3, 0.235, 0.2), Color(0.36, 0.28, 0.23), Color(0.24, 0.18, 0.15),
			Color(0.2, 0.145, 0.115), Color(0.33, 0.25, 0.2)]
	var vestes := [Color(0.2, 0.205, 0.155), Color(0.17, 0.175, 0.18), Color(0.22, 0.18, 0.14),
			Color(0.14, 0.165, 0.2), Color(0.25, 0.24, 0.21), Color(0.15, 0.18, 0.16)]
	var sacs := [Color(0.29, 0.25, 0.18), Color(0.16, 0.17, 0.15), Color(0.2, 0.19, 0.2), Color(0.24, 0.2, 0.17)]
	var bonnets := [Color(0.17, 0.17, 0.18), Color(0.25, 0.2, 0.17), Color(0.2, 0.23, 0.21), Color(0.3, 0.29, 0.26)]
	if graine == 0:
		return {"peau": peaux_v[0], "c_haut": vestes[0], "c_bas": bas[1], "jean": true, "coiffe": "capuche",
				"coiffure": "court", "c_cheveux": cheveux[1], "c_sac": sacs[0], "c_bonnet": bonnets[0]}
	var i_bas2 := r.randi() % 5
	return {"peau": peaux_v[r.randi() % peaux_v.size()], "c_haut": vestes[r.randi() % vestes.size()],
			"c_bas": bas[i_bas2], "jean": i_bas2 == 1 or i_bas2 == 2,
			"coiffe": ["capuche", "bonnet", "bonnet", "nu"][r.randi() % 4],
			"coiffure": ["court", "court", "long", "ras"][r.randi() % 4],
			"c_cheveux": cheveux[r.randi() % cheveux.size()], "c_sac": sacs[r.randi() % sacs.size()],
			"c_bonnet": bonnets[r.randi() % bonnets.size()]}


## Les traits du visage, entre -1 et 1 autour du visage type. La graine 0 est le visage type.
static func traits(type: String, graine: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([type, graine, 23])
	var out := {}
	for nom: String in ["machoire", "menton", "nez", "nez_large", "arcade", "joues", "crane", "levres"]:
		out[nom] = 0.0 if graine == 0 else r.randf_range(-1.0, 1.0)
	out["barbe"] = 0.35 if graine == 0 else maxf(0.0, r.randf_range(-0.4, 0.9))
	out["age"] = 0.3 if graine == 0 else r.randf_range(0.0, 1.0)
	# Tirés après les autres : les visages d'avant gardent leurs anciens traits.
	# carrure : visage fin (-1) ou massif (+1). long : visage court ou long. front : droit ou fuyant.
	# pommettes, bosse (du nez), prognathe (menton en retrait ou en avant), oreilles (petites ou grandes).
	for nom: String in ["carrure", "long", "front", "pommettes", "bosse", "prognathe", "oreilles"]:
		out[nom] = 0.0 if graine == 0 else r.randf_range(-1.0, 1.0)
	out["gras"] = 0.0    # suit la corpulence du corps (voir construire)
	return out


## "tenue" (voir scripts/tenue.gd) remplace les vêtements tirés de la graine par ceux qu'un joueur a choisis.
func construire(type: String, graine: int, tenue := {}) -> void:
	_type = type
	_mort = type == "zombie"
	_rng.seed = hash([type, graine, 7])
	m = mesures(type, graine)
	st = apparence(type, graine)
	_vis = traits(type, graine)
	# Un corps large a le visage plein, un corps maigre le visage sec.
	_vis["gras"] = clampf((float(mesures(type, graine)["c"]) - 1.03) / 0.15, -1.0, 1.0)
	if not tenue.is_empty() and not _mort:
		st["c_haut"] = Tenue.TEINTES[int(tenue["veste"])]
		st["c_bas"] = Tenue.TEINTES[int(tenue["pantalon"])]
		st["c_sac"] = Tenue.TEINTES[int(tenue["sac"])]
		st["c_bonnet"] = Tenue.TEINTES[int(tenue["bonnet"])]
		st["coiffe"] = Tenue.COIFFES[int(tenue["coiffe"])]
	_ts = m["s"]
	_poses_de_repos()
	if _mort:
		_corps_zombie()
	else:
		_corps_survivant()
	_finitions()
	_normales()

	squelette = Skeleton3D.new()
	for k in NOMS.size():
		squelette.add_bone(NOMS[k])
		squelette.set_bone_rest(k, repos[k])
		squelette.set_bone_pose_position(k, repos[k].origin)
		squelette.set_bone_pose_rotation(k, repos[k].basis.get_rotation_quaternion())

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_COLOR] = _c
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_CUSTOM0] = _x
	arrays[Mesh.ARRAY_CUSTOM1] = _x1
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2
	arrays[Mesh.ARRAY_BONES] = _b
	arrays[Mesh.ARRAY_WEIGHTS] = _w
	arrays[Mesh.ARRAY_INDEX] = _i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	mesh.surface_set_material(0, _matiere(_mort))
	# Le maillage suit des os qui s'éloignent de leur pose de repos (chute, coups) :
	# une boîte englobante large évite qu'il disparaisse au bord de l'écran.
	mesh.custom_aabb = AABB(Vector3(-2.2, -0.6, -2.2), Vector3(4.4, 3.2, 4.4))
	corps = MeshInstance3D.new()
	corps.mesh = mesh
	squelette.add_child(corps)
	corps.skin = squelette.create_skin_from_rest_transforms()
	corps.skeleton = NodePath("..")


## Une seule matière par sorte de personnage, partagée par tous.
static func _matiere(mort: bool) -> ShaderMaterial:
	if _matieres.has(mort):
		return _matieres[mort]
	if _programme == null:
		_programme = Shader.new()
		_programme.code = PROGRAMME
	var mat := ShaderMaterial.new()
	mat.shader = _programme
	mat.set_shader_parameter("mort", 1.0 if mort else 0.0)
	_matieres[mort] = mat
	return mat


# --- Squelette ---

func _poses_de_repos() -> void:
	repos.resize(NOMS.size())
	var by: float = m["bassin_y"]
	var y := by
	repos[BASSIN] = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	y += m["ventre"]
	repos[VENTRE] = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	y += m["poitrine"]
	repos[POITRINE] = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	var py := y
	y += m["cou"]
	repos[COU] = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	y += m["tete"]
	repos[TETE] = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	for k in 2:
		var cote := -1.0 if k == 0 else 1.0
		var ep: Vector3 = m["epaule"]
		var epaule := Vector3(cote * ep.x, py + ep.y, 0)
		var d := dir_bras(cote)
		var bb := base(d, Vector3.BACK)
		repos[BRAS_G + k] = Transform3D(bb, epaule)
		repos[AVANT_G + k] = Transform3D(bb, epaule + d * m["bras"])
		repos[MAIN_G + k] = Transform3D(bb, epaule + d * (m["bras"] + m["avant"]))
		var hanche := Vector3(cote * m["hanche_x"], by - m["hanche_bas"], 0)
		var bj := base(Vector3.DOWN, Vector3.FORWARD)
		repos[CUISSE_G + k] = Transform3D(bj, hanche)
		repos[TIBIA_G + k] = Transform3D(bj, hanche + Vector3.DOWN * m["cuisse"])
		repos[PIED_G + k] = Transform3D(Basis.IDENTITY, Vector3(hanche.x, m["cheville"], 0))
	repos[BATTE] = Transform3D(Basis.IDENTITY, Vector3(0.5, 0.6, -0.5))
	# La mâchoire pivote juste devant l'oreille.
	repos[MACHOIRE] = Transform3D(Basis.IDENTITY, repos[TETE].origin + Vector3(0, 0.07, 0.002) * float(m["s"]))


static func dir_bras(cote: float) -> Vector3:
	return Vector3(cote * 0.1, -1.0, 0.0).normalized()


# --- Corps ---

func _corps_survivant() -> void:
	var veste: Color = st["c_haut"]
	var pantalon: Color = st["c_bas"]
	var cuir := Color(0.085, 0.07, 0.058)
	var gant := Color(0.11, 0.105, 0.1)
	_c_peau = st["peau"]
	_c_cheveux = st["c_cheveux"]
	var coiffe: String = st["coiffe"]
	_mat = JEAN if st["jean"] else TISSU
	_jambes(pantalon, 1.12, 0.0)
	_chaussure(0, cuir, false)
	_chaussure(1, cuir, false)
	_mat = JEAN
	_tronc(veste, "veste", 1.0, 0.0)
	for k in 2:
		_mat = JEAN
		_bras(k, veste, 1.0, 1.08, 0.0)
		_mat = CUIR
		_main(k, gant, "poing")
	_coiffure = "" if coiffe != "nu" else String(st["coiffure"])
	var debut := _v.size()
	_tete()
	if coiffe == "capuche":
		# Le visage reste dans l'ombre de la capuche.
		_ombre(repos[TETE].origin + Vector3(0, 0.075, 0.0), 0.2, 0.4, debut)
		_mat = JEAN
		_capuche(veste.darkened(0.12))
	elif coiffe == "bonnet":
		_mat = LAINE
		_bonnet(st["c_bonnet"])
		_mat = JEAN
		_capuche_basse(veste.darkened(0.1))
	else:
		_mat = JEAN
		_capuche_basse(veste.darkened(0.1))
	_sac(st["c_sac"])
	_batte()
	# Les creux où la lumière n'entre pas.
	var py: float = repos[POITRINE].origin.y
	_ombre(Vector3(0, py + 0.08, 0.17), 0.13, 0.5)        # entre le sac et le dos
	_creux_du_corps()


func _corps_zombie() -> void:
	var peau: Color = st["peau"]
	var haut: Color = st["c_haut"]
	var pantalon: Color = st["c_bas"]
	var genre: String = st["haut"]
	var cuir := Color(0.1, 0.085, 0.075)
	var nus: Array = st["pied_nu"]
	_c_peau = peau
	_c_cheveux = st["c_cheveux"]
	_mat = JEAN if st["jean"] else TISSU
	_jambes(pantalon, 1.0, 0.035)
	for k in 2:
		_chaussure(k, peau.darkened(0.2) if nus[k] else cuir, nus[k])
	_mat = LAINE if genre == "pull" else (JEAN if genre == "veste" else TISSU)
	var mat_haut := _mat
	_tronc(haut, genre, 0.94 * float(st["ventre"]), 0.05 if genre == "chemise" else 0.02)
	var arrachee: int = st["arrachee"]
	for k in 2:
		var fin := 1.0
		var frange := 0.0
		if genre == "tshirt":
			fin = 0.27
		elif arrachee == k:
			fin = 0.5       # manche arrachée au coude
			frange = 0.03
		_mat = mat_haut
		_bras(k, haut, fin, 0.95, frange)
		_mat = PEAU
		_main(k, peau.darkened(0.12), "ouverte" if k == 0 else "griffe")
	_coiffure = st["coiffure"]
	_tete()
	if genre == "pull":
		_mat = LAINE
		_capuche_basse(haut.darkened(0.08))

	# Sang séché : la seule teinte rouge du personnage. Chaque mort a les siennes.
	var py: float = repos[POITRINE].origin.y
	var by: float = repos[BASSIN].origin.y
	var ty: float = repos[TETE].origin.y
	var c: float = m["c"]
	var plaies: Array = st["plaies"]
	if 0 in plaies:   # poitrine
		_sang(Vector3(0.07 * c, py + 0.17, -0.12), 0.1, 0.9)
		_sang(Vector3(0.02, py + 0.06, -0.14), 0.08, 0.7)
		_sang(Vector3(0.1 * c, py - 0.03, -0.13), 0.06, 0.5)
	if 1 in plaies:   # la bouche et le menton
		_sang(Vector3(0.012, ty - 0.02, -0.085), 0.034, 0.5)
		_sang(Vector3(0.02, repos[COU].origin.y - 0.03, -0.09), 0.065, 0.62)
	if 2 in plaies:   # une morsure au cou
		_sang(Vector3(-0.05, ty - 0.03, 0.0), 0.06, 1.0)
		_sang(Vector3(-0.1 * c, py + 0.2, -0.03), 0.09, 0.75)
	if 3 in plaies:   # le ventre
		_sang(Vector3(-0.05 * c, by + 0.1, -0.13), 0.11, 0.85)
		_sang(Vector3(-0.07 * c, by - 0.04, -0.12), 0.07, 0.55)
	if 4 in plaies:   # la main droite
		_sang(repos[MAIN_D].origin + Vector3(0, -0.06, 0), 0.11, 0.85)
	if 5 in plaies:   # l'avant-bras gauche
		_sang(repos[AVANT_G].origin + Vector3(0, -0.12, 0), 0.07, 0.9)
	if 6 in plaies:   # le dos
		_sang(Vector3(0.06 * c, py + 0.1, 0.13), 0.12, 0.8)
	if 7 in plaies:   # une jambe
		var genou: Vector3 = repos[TIBIA_D].origin
		_sang(genou + Vector3(0, 0.08, -0.05), 0.09, 0.85)
		_sang(genou + Vector3(0, -0.1, -0.04), 0.06, 0.5)
	# Taches sombres : terre, graisse, ce qui a coulé.
	_tache(Vector3(-0.1 * c, py - 0.12, -0.12), 0.09, Color(0.14, 0.13, 0.11), 0.5)
	_tache(Vector3(-0.14 * c, by + 0.05, -0.08), 0.12, Color(0.12, 0.11, 0.09), 0.55)
	_sale(Vector3(0.1 * c, by + 0.0, 0.1), 0.2, 0.5)
	_sale(Vector3(-0.12 * c, py + 0.1, 0.1), 0.18, 0.4)
	_sale(repos[MAIN_G].origin + Vector3(0, -0.05, 0), 0.12, 0.6)
	_sale(repos[TIBIA_G].origin, 0.16, 0.5)
	_creux_du_corps()


func _creux_du_corps() -> void:
	var py: float = repos[POITRINE].origin.y
	var by: float = repos[BASSIN].origin.y
	var ep: Vector3 = m["epaule"]
	for cote: float in [-1.0, 1.0]:
		_ombre(Vector3(cote * (ep.x - 0.02), py + ep.y - 0.1, 0.0), 0.085, 0.5)   # aisselle
		_ombre(Vector3(cote * 0.03, by - 0.2, 0.0), 0.07, 0.35)                    # entre les cuisses
	_ombre(Vector3(0, by - 0.13, 0.0), 0.12, 0.45)                                 # sous le vêtement
	_ombre(Vector3(0, repos[TETE].origin.y - 0.02, -0.03), 0.065, 0.5)             # sous le menton


func _jambes(couleur: Color, ample: float, frange: float) -> void:
	_cotes = 12
	var by: float = m["bassin_y"]
	var c: float = m["c"]
	var bas := couleur.darkened(0.3)
	# Bassin : le fond du pantalon, qui relie les deux jambes.
	var fond := []
	fond.append(_anneau(Vector3(0, by - m["hanche_bas"] - 0.07, 0.005), Vector3(0.135 * c, 0, 0), Vector3(0, 0, 0.09), {BASSIN: 1.0}, couleur, 0.75))
	fond.append(_anneau(Vector3(0, by - 0.03, 0.01), Vector3(0.172 * c, 0, 0), Vector3(0, 0, 0.115 * c), {BASSIN: 1.0}, couleur, 0.8))
	fond.append(_anneau(Vector3(0, by + 0.07, 0.005), Vector3(0.16 * c, 0, 0), Vector3(0, 0, 0.108 * c), {BASSIN: 1.0}, couleur, 0.85))
	_peau(fond, true, true)
	for k in 2:
		var cote := -1.0 if k == 0 else 1.0
		var h: Vector3 = repos[CUISSE_G + k].origin
		var genou: float = h.y - m["cuisse"]
		var chev: float = m["cheville"]
		var cu := CUISSE_G + k
		var ti := TIBIA_G + k
		var a := ample * c
		# [hauteur, demi-largeur, demi-profondeur, décalage vers l'arrière, os, teinte]
		var sec := [
			[h.y + 0.06, 0.08, 0.092, 0.004, {BASSIN: 1.0}, couleur],
			[h.y - 0.03, 0.086, 0.098, 0.002, {BASSIN: 0.5, cu: 0.5}, couleur],
			[h.y - 0.13, 0.08, 0.092, -0.002, {cu: 1.0}, couleur],
			[h.y - 0.23, 0.073, 0.08, -0.004, {cu: 1.0}, couleur],
			[genou + 0.11, 0.067, 0.072, -0.002, {cu: 1.0}, couleur],
			[genou + 0.035, 0.062, 0.069, -0.007, {cu: 0.72, ti: 0.28}, couleur],   # le genou pointe
			[genou - 0.035, 0.06, 0.066, -0.003, {cu: 0.28, ti: 0.72}, couleur],
			[genou - 0.12, 0.058, 0.068, 0.008, {ti: 1.0}, couleur],                 # le mollet
			[genou - 0.21, 0.054, 0.062, 0.008, {ti: 1.0}, couleur],
			[chev + 0.16, 0.05, 0.056, 0.005, {ti: 1.0}, couleur.lerp(bas, 0.4)],
			[chev + 0.105, 0.055, 0.061, 0.004, {ti: 1.0}, couleur.lerp(bas, 0.6)],  # le tissu casse sur la chaussure
			[chev + 0.075, 0.051, 0.057, 0.004, {ti: 1.0}, bas],
			[chev + 0.04, 0.056, 0.063, 0.003, {ti: 1.0}, bas],
		]
		var anneaux := []
		for s in sec:
			var y: float = s[0]
			var dx := -cote * 0.012 if y > genou else 0.0
			var fr := Vector3(0, frange, 0) if s == sec[-1] else Vector3.ZERO
			anneaux.append(_anneau(Vector3(h.x + dx, y, s[3]), Vector3(s[1] * a, 0, 0), Vector3(0, 0, s[2] * a), s[4], s[5], 1.0, fr))
		# L'intérieur de l'ourlet : on voit l'épaisseur du tissu.
		anneaux.append(_anneau(Vector3(h.x, chev + 0.05, 0.003), Vector3(0.044 * a, 0, 0), Vector3(0, 0, 0.05 * a), {ti: 1.0}, bas.darkened(0.6)))
		_peau(anneaux, true, false)
		_ombre(Vector3(h.x, chev + 0.04, 0.0), 0.05, 0.4, anneaux[-1]["debut"])


func _chaussure(k: int, couleur: Color, nu: bool) -> void:
	_cotes = 12
	var a: Vector3 = repos[PIED_G + k].origin
	var pi := PIED_G + k
	var ti := TIBIA_G + k
	var s: float = m["s"]
	var debut := _v.size()
	if nu:
		# Pied nu : talon rond, voûte, avant-pied large et plat.
		_mat = PEAU
		var sec := [[0.068, 0.022, 0.022, 0.02], [0.05, 0.034, 0.034, 0.029], [0.0, 0.043, 0.043, 0.031],
				[-0.05, 0.033, 0.033, 0.035], [-0.1, 0.023, 0.023, 0.041], [-0.15, 0.015, 0.015, 0.045],
				[-0.183, 0.011, 0.011, 0.042], [-0.2, 0.008, 0.007, 0.03]]
		var anneaux := []
		for e in sec:
			var teinte := couleur.darkened(0.25) if e[0] < -0.14 else couleur
			anneaux.append(_anneau(Vector3(a.x, e[1] * s, e[0] * s), Vector3(e[3] * s, 0, 0), Vector3(0, e[2] * s, 0), {pi: 1.0}, teinte, 0.75))
		_peau(anneaux, true, true)
		var cheville := []
		cheville.append(_anneau(Vector3(a.x, a.y - 0.03, 0.008), Vector3(0.031, 0, 0), Vector3(0, 0, 0.037), {pi: 1.0}, couleur))
		cheville.append(_anneau(Vector3(a.x, a.y + 0.03, 0.006), Vector3(0.029, 0, 0), Vector3(0, 0, 0.034), {pi: 0.5, ti: 0.5}, couleur))
		cheville.append(_anneau(Vector3(a.x, a.y + 0.13, 0.006), Vector3(0.034, 0, 0), Vector3(0, 0, 0.04), {ti: 1.0}, couleur))
		_peau(cheville, false, false)
		_sale(Vector3(a.x, 0.0, -0.06), 0.2, 0.75, debut)
		return
	_mat = CUIR
	# Semelle : une plaque épaisse, plus large que la tige.
	var gomme := Color(0.05, 0.047, 0.043)
	var sem := [[0.074, 0.03], [0.05, 0.041], [0.0, 0.045], [-0.07, 0.048], [-0.14, 0.051], [-0.187, 0.043], [-0.207, 0.028]]
	var semelle := []
	for e in sem:
		var haut := 0.015 if e[0] > 0.02 else 0.011    # talon plus épais
		semelle.append(_anneau(Vector3(a.x, haut * s, e[0] * s), Vector3(e[1] * s, 0, 0), Vector3(0, haut * s, 0), {pi: 1.0}, gomme, 0.45))
	_peau(semelle, true, true)
	# Dessus : contrefort, cou-de-pied, bout arrondi.
	var des := [[0.07, 0.056, 0.036, 0.029], [0.04, 0.064, 0.044, 0.039], [0.0, 0.063, 0.043, 0.042],
			[-0.05, 0.052, 0.032, 0.043], [-0.1, 0.042, 0.022, 0.046], [-0.15, 0.037, 0.018, 0.047],
			[-0.188, 0.032, 0.014, 0.04], [-0.203, 0.027, 0.008, 0.026]]
	var dessus := []
	for e in des:
		var teinte := couleur.darkened(0.2) if e[0] < -0.13 else couleur
		dessus.append(_anneau(Vector3(a.x, e[1] * s, e[0] * s), Vector3(e[3] * s, 0, 0), Vector3(0, e[2] * s, 0), {pi: 1.0}, teinte, 0.7))
	_peau(dessus, true, true)
	# Tige, à cheval sur le pied et le tibia.
	var tige := []
	tige.append(_anneau(Vector3(a.x, a.y - 0.03, 0.005), Vector3(0.043, 0, 0), Vector3(0, 0, 0.05), {pi: 1.0}, couleur))
	tige.append(_anneau(Vector3(a.x, a.y + 0.03, 0.005), Vector3(0.042, 0, 0), Vector3(0, 0, 0.046), {pi: 0.5, ti: 0.5}, couleur))
	tige.append(_anneau(Vector3(a.x, a.y + 0.1, 0.004), Vector3(0.04, 0, 0), Vector3(0, 0, 0.044), {ti: 1.0}, couleur))
	_peau(tige, false, false)
	# Lacets : une ligne plus claire sur le cou-de-pied.
	for z: float in [-0.035, -0.065, -0.095]:
		_tache(Vector3(a.x, 0.085 * s + z * 0.35, z * s), 0.022, couleur.lightened(0.25), 0.5, pi)
	_sale(Vector3(a.x, 0.0, -0.06), 0.14, 0.6, debut)


## Sections du haut du corps selon le vêtement : [hauteur, décalage, demi-largeur, demi-profondeur, équarri].
func _sections_tronc(genre: String, c: float) -> Array:
	var by: float = m["bassin_y"]
	var vy: float = repos[VENTRE].origin.y
	var py: float = repos[POITRINE].origin.y
	var cy: float = repos[COU].origin.y
	var bas := by - 0.115
	if genre == "tshirt":
		bas = by - 0.075
	elif genre == "pull":
		bas = by - 0.09
	var sec := [
		[bas, 0.004, 0.188, 0.136, 0.85],
		[by, 0.004, 0.182, 0.132, 0.85],
		[vy, 0.004, 0.168, 0.12, 0.85],           # la taille
		[vy + 0.08, 0.0, 0.176, 0.126, 0.85],
		[py + 0.02, -0.006, 0.19, 0.134, 0.85],   # la poitrine avance
		[py + 0.12, 0.003, 0.196, 0.128, 0.82],   # les omoplates reculent
		[py + 0.19, 0.008, 0.192, 0.108, 0.86],    # épaules carrées
		[py + 0.226, 0.012, 0.168, 0.09, 0.85],
		[py + 0.243, 0.012, 0.105, 0.086, 1.0],   # les trapèzes montent vers le cou
		[cy - 0.005, 0.012, 0.082, 0.082, 1.0],
	]
	if genre == "pull":
		sec[0][2] = 0.172     # bord-côte : le bas se resserre
		sec[0][3] = 0.124
	if genre == "veste":
		sec.append([cy + 0.035, 0.012, 0.07, 0.076, 1.0])   # col montant
	elif genre == "chemise":
		sec.append([cy + 0.012, 0.012, 0.066, 0.07, 1.0])
	elif genre == "pull":
		sec.append([cy - 0.005, 0.012, 0.074, 0.076, 1.0])
	else:
		sec[-1] = [cy - 0.012, 0.012, 0.09, 0.084, 1.0]     # encolure ronde
	for s in sec:
		s[2] *= c
		s[3] *= c
	return sec


func _poids_tronc(y: float) -> Dictionary:
	var by: float = m["bassin_y"]
	var vy: float = repos[VENTRE].origin.y
	var py: float = repos[POITRINE].origin.y
	var cy: float = repos[COU].origin.y
	var cles := [[by - 0.05, [1.0, 0.0, 0.0, 0.0]], [by, [0.75, 0.25, 0.0, 0.0]], [vy, [0.2, 0.8, 0.0, 0.0]],
			[vy + 0.08, [0.0, 0.5, 0.5, 0.0]], [py + 0.02, [0.0, 0.0, 1.0, 0.0]], [py + 0.23, [0.0, 0.0, 1.0, 0.0]],
			[cy - 0.005, [0.0, 0.0, 0.6, 0.4]], [cy + 0.03, [0.0, 0.0, 0.0, 1.0]]]
	var p: Array = cles[0][1]
	if y >= float(cles[-1][0]):
		p = cles[-1][1]
	elif y > float(cles[0][0]):
		for j in cles.size() - 1:
			var y0: float = cles[j][0]
			var y1: float = cles[j + 1][0]
			if y <= y1:
				var t := (y - y0) / (y1 - y0)
				p = []
				for o in 4:
					p.append(lerpf(cles[j][1][o], cles[j + 1][1][o], t))
				break
	var out := {}
	for o in 4:
		if p[o] > 0.001:
			out[BASSIN + o] = p[o]
	return out


## Section du tronc à une hauteur donnée : [décalage, demi-largeur, demi-profondeur, équarri].
func _coupe_tronc(y: float) -> Array:
	var n := _tr.size()
	if y <= float(_tr[0][0]):
		return [_tr[0][1], _tr[0][2], _tr[0][3], _tr[0][4]]
	for j in n - 1:
		var y1: float = _tr[j + 1][0]
		if y <= y1:
			var y0: float = _tr[j][0]
			var t := (y - y0) / (y1 - y0)
			var out := []
			for o in range(1, 5):
				out.append(lerpf(_tr[j][o], _tr[j + 1][o], t))
			return out
	return [_tr[n - 1][1], _tr[n - 1][2], _tr[n - 1][3], _tr[n - 1][4]]


## Un point à la surface du vêtement : hauteur, angle autour du corps (AVANT = devant), épaisseur.
func _sur_tronc(y: float, a: float, ep := 0.0) -> Vector3:
	var s := _coupe_tronc(y)
	var ca := cos(a)
	var sa := sin(a)
	var k: float = s[3]
	var qx := signf(ca) * pow(absf(ca), k)
	var qz := signf(sa) * pow(absf(sa), k)
	var dehors := Vector3(ca * float(s[2]), 0.0, sa * float(s[1])).normalized()
	return Vector3(float(s[1]) * qx, y, float(s[0]) + float(s[2]) * qz) + dehors * ep


## Le haut du corps : veste, chemise, maillot ou pull, du bas des hanches jusqu'au col.
func _tronc(couleur: Color, genre: String, ampleur: float, frange: float) -> void:
	_cotes = 16
	var c: float = m["c"] * ampleur
	var by: float = m["bassin_y"]
	var vy: float = repos[VENTRE].origin.y
	var py: float = repos[POITRINE].origin.y
	var cy: float = repos[COU].origin.y
	var sombre := couleur.darkened(0.2)
	_tr = _sections_tronc(genre, c)
	var debut := _v.size()
	var hauteurs := []
	for j in _tr.size():
		hauteurs.append(float(_tr[j][0]))
		if j < _tr.size() - 1:
			# Un anneau intermédiaire : plus de sommets pour les plis et les taches.
			hauteurs.append((float(_tr[j][0]) + float(_tr[j + 1][0])) * 0.5)
	var haut: float = hauteurs[-1]
	var anneaux := []
	# L'intérieur de l'ourlet d'abord : on voit l'épaisseur du tissu et l'ombre dessous.
	var s0 := _coupe_tronc(hauteurs[0])
	anneaux.append(_anneau(Vector3(0, float(hauteurs[0]) + 0.02, s0[0]), Vector3(float(s0[1]) * 0.9, 0, 0), Vector3(0, 0, float(s0[2]) * 0.88), _poids_tronc(hauteurs[0]), sombre.darkened(0.6), s0[3]))
	for j in hauteurs.size():
		var y: float = hauteurs[j]
		var s := _coupe_tronc(y)
		var teinte := couleur
		if j == 0 or y > haut - 0.03:
			teinte = sombre
		var fr := Vector3(0, frange, 0) if j == 0 else Vector3.ZERO
		anneaux.append(_anneau(Vector3(0, y, s[0]), Vector3(s[1], 0, 0), Vector3(0, 0, s[2]), _poids_tronc(y), teinte, s[3], fr))
	# Le col a une épaisseur, lui aussi.
	var sh := _coupe_tronc(haut)
	anneaux.append(_anneau(Vector3(0, haut - 0.012, sh[0]), Vector3(float(sh[1]) * 0.86, 0, 0), Vector3(0, 0, float(sh[2]) * 0.86), _poids_tronc(haut), sombre.darkened(0.5), sh[3]))
	_peau(anneaux, false, false)
	_ombre(Vector3(0, float(hauteurs[0]) + 0.02, 0.0), 0.2, 0.5, debut, anneaux[0]["debut"] + _cotes)

	var bas: float = hauteurs[0]
	if genre == "veste":
		# Fermeture au milieu, rabats de poches, coutures d'épaule.
		_ligne_avant(debut, bas, cy + 0.03, couleur.darkened(0.45), 0.014)
		for cote: float in [-1.0, 1.0]:
			_plaque(by - 0.055, by + 0.005, AVANT + cote * 0.38, AVANT + cote * 1.0, 0.007, couleur.darkened(0.12))
			_tache(_sur_tronc(by - 0.06, AVANT + cote * 0.7), 0.04, couleur.darkened(0.5), 0.5)
		_plaque(py + 0.04, py + 0.1, AVANT - 0.85, AVANT - 0.36, 0.006, couleur.darkened(0.1))
	elif genre == "chemise":
		# Patte de boutonnage, poche de poitrine, col sombre de crasse.
		_ligne_avant(debut, bas, cy, couleur.lightened(0.1), 0.012)
		_plaque(py + 0.03, py + 0.105, AVANT - 0.8, AVANT - 0.34, 0.004, couleur.darkened(0.06))
		for y: float in [vy - 0.04, vy + 0.05, py - 0.02, py + 0.07, py + 0.15]:
			_tache(_sur_tronc(y, AVANT), 0.011, couleur.darkened(0.55), 0.8)
	elif genre == "pull":
		# Poche ventrale et bord-côte.
		_plaque(by - 0.03, by + 0.085, AVANT - 0.62, AVANT + 0.62, 0.008, couleur.darkened(0.07))
		for cote2: float in [-1.0, 1.0]:
			_tache(_sur_tronc(by + 0.02, AVANT + cote2 * 0.66), 0.035, couleur.darkened(0.5), 0.5)
	else:
		# Maillot : l'encolure se détend, la sueur a marqué le col.
		_tache(Vector3(0, cy - 0.06, -0.09), 0.09, couleur.darkened(0.3), 0.45)


## Teinte la ligne du milieu du devant (fermeture, boutonnage).
func _ligne_avant(debut: int, y0: float, y1: float, couleur: Color, large: float) -> void:
	for k in range(debut, _v.size()):
		var p := _v[k]
		if p.z < 0.0 and absf(p.x) < large and p.y >= y0 and p.y <= y1:
			_c[k] = _c[k].lerp(Color(couleur.r, couleur.g, couleur.b, _c[k].a), 0.85)
			_v[k].z += 0.004      # un léger sillon
			_x[k * 4 + 2] = _v[k].z


## Pièce cousue sur le tronc (rabat de poche, poche plaquée) : bombée au centre, à plat sur les bords.
func _plaque(y0: float, y1: float, a0: float, a1: float, ep: float, couleur: Color) -> void:
	var ny := 3
	var na := 5
	var debut := _v.size()
	for j in ny + 1:
		var y := lerpf(y0, y1, float(j) / ny)
		for k in na + 1:
			var a := lerpf(a0, a1, float(k) / na)
			var bord := j == 0 or j == ny or k == 0 or k == na
			_sommet(_sur_tronc(y, a, ep * (0.25 if bord else 1.0)), _poids_tronc(y), couleur.darkened(0.3) if bord else couleur)
	for j in ny:
		for k in na:
			var q := debut + j * (na + 1) + k
			var ext := Vector3(_v[q].x, 0.0, _v[q].z)
			_tri(q, q + na + 1, q + 1, ext)
			_tri(q + 1, q + na + 1, q + na + 2, ext)


func _poids_bras(k: int, t: float) -> Dictionary:
	var br := BRAS_G + k
	var av := AVANT_G + k
	var lb: float = m["bras"]
	if t < -0.055:
		return {POITRINE: 0.85, br: 0.15}
	if t < -0.02:
		return {POITRINE: 0.75, br: 0.25}
	if t < 0.02:
		return {POITRINE: 0.55, br: 0.45}
	if t < 0.08:
		return {br: 0.75, POITRINE: 0.25}
	if t < lb - 0.04:
		return {br: 1.0}
	if t < lb:
		return {br: 0.65, av: 0.35}
	if t < lb + 0.05:
		return {br: 0.25, av: 0.75}
	return {av: 1.0}


## Un bras : la manche couvre la part "fin" de sa longueur (1 = jusqu'au poignet) ; au-delà, la peau.
func _bras(k: int, manche: Color, fin: float, ample: float, frange: float) -> void:
	_cotes = 12
	var cote := -1.0 if k == 0 else 1.0
	var ep: Vector3 = repos[BRAS_G + k].origin
	var d := dir_bras(cote)
	var bb: Basis = repos[BRAS_G + k].basis
	var lb: float = m["bras"]
	var la: float = m["avant"]
	var c: float = m["c"] * ample
	var long := (lb + la) * fin
	var mat_manche := _mat
	# [distance depuis l'épaule, rayon]
	var sec := [[-0.07, 0.02], [-0.045, 0.04], [-0.005, 0.053], [0.045, 0.058], [0.11, 0.056],
			[lb * 0.62, 0.053], [lb - 0.06, 0.05], [lb - 0.015, 0.05], [lb + 0.03, 0.049], [lb + 0.09, 0.046],
			[lb + la * 0.68, 0.042], [lb + la - 0.055, 0.04], [lb + la - 0.03, 0.036], [lb + la - 0.012, 0.033]]
	var anneaux := []
	var r_fin := 0.04
	for j in sec.size():
		var t: float = sec[j][0]
		if t >= long - 0.005 and fin < 0.99:
			break
		r_fin = sec[j][1]
		# La tête de manche descend de l'épaule : pas de boule au-dessus du torse.
		var tombe := Vector3(0, -0.022, 0) * (1.0 - smoothstep(0.0, 0.13, t))
		anneaux.append(_anneau(ep + d * t + tombe, bb.x * r_fin * c, bb.z * r_fin * c, _poids_bras(k, t), manche))
	var ouverte := fin < 0.99
	if ouverte:
		# Manche courte ou arrachée : un bord libre, puis l'intérieur dans l'ombre.
		anneaux.append(_anneau(ep + d * long, bb.x * r_fin * c * 1.04, bb.z * r_fin * c * 1.04, _poids_bras(k, long), manche.darkened(0.15), 1.0, d * frange))
		anneaux.append(_anneau(ep + d * (long - 0.03), bb.x * r_fin * c * 0.8, bb.z * r_fin * c * 0.8, _poids_bras(k, long - 0.03), manche.darkened(0.7)))
		_peau(anneaux, true, false)
	else:
		# Poignet de manche : un bourrelet, puis l'ouverture où entre la main.
		anneaux.append(_anneau(ep + d * (lb + la - 0.02), bb.x * 0.022, bb.z * 0.026, {AVANT_G + k: 1.0}, manche.darkened(0.7)))
		_peau(anneaux, true, false)
	if ouverte:
		# Le bras nu, plus maigre que la manche.
		_mat = PEAU
		var maigre := (0.9 if _mort else 1.0) * lerpf(1.0, m["c"], 0.5)
		var nu := [[0.11, 0.043], [lb - 0.07, 0.039], [lb - 0.01, 0.036], [lb + 0.06, 0.039], [lb + la * 0.6, 0.033], [lb + la - 0.02, 0.026]]
		var t0 := maxf(long - 0.07, 0.06)
		var bras_nu := [_anneau(ep + d * t0, bb.x * 0.04 * maigre, bb.z * 0.04 * maigre, _poids_bras(k, t0), _c_peau)]
		for e in nu:
			if float(e[0]) > t0 + 0.02:
				var rr: float = float(e[1]) * maigre
				bras_nu.append(_anneau(ep + d * float(e[0]), bb.x * rr * 0.92, bb.z * rr, _poids_bras(k, e[0]), _c_peau))
		_peau(bras_nu, false, false)
		_mat = mat_manche


## Une main : paume, quatre doigts et un pouce. "pose" : ouverte (relâchée), griffe ou poing.
func _main(k: int, couleur: Color, pose: String) -> void:
	var cote := -1.0 if k == 0 else 1.0
	var d := dir_bras(cote)
	var bb: Basis = repos[MAIN_G + k].basis
	var o: Vector3 = repos[MAIN_G + k].origin
	var av := AVANT_G + k
	var ma := MAIN_G + k
	var g := (m["s"] as float) * (1.12 if _mat == CUIR else 1.0)   # un gant épaissit la main
	var paume_n: Vector3 = bb.x * cote     # du dos de la main vers la paume
	var os := {ma: 1.0}
	_cotes = 10
	var paume := []
	for e: Array in [[-0.028, 0.02, 0.026], [0.008, 0.017, 0.035], [0.045, 0.0155, 0.042], [0.08, 0.0125, 0.041]]:
		var poids := {av: 0.5, ma: 0.5} if e[0] < 0.0 else os
		paume.append(_anneau(o + d * float(e[0]) * g, bb.x * float(e[1]) * g, bb.z * float(e[2]) * g, poids, couleur, 0.72))
	_peau(paume, true, true)
	# Doigts : trois phalanges qui se referment vers la paume.
	var plis := [0.22, 0.42, 0.32]
	if pose == "griffe":
		plis = [0.3, 0.95, 0.75]
	elif pose == "poing":
		plis = [1.25, 1.45, 1.0]
	_cotes = 6
	var longueurs := [0.068, 0.077, 0.071, 0.055]
	for f in 4:
		var p: Vector3 = o + (d * 0.078 + bb.z * (-0.031 + f * 0.0205)) * g
		var long: float = longueurs[f] * g
		var ang := 0.0
		var ecart := 1.0 + 0.25 * sin(f * 2.4 + k)     # aucun doigt ne plie comme son voisin
		var doigt := []
		var r := 0.009 * g
		for j in 4:
			var pli: float = plis[mini(j, 2)] * ecart
			var a_milieu: float = ang + (pli * 0.5 if j < 3 else 0.0)
			var nrm := (-d * sin(a_milieu) + paume_n * cos(a_milieu)).normalized()
			var teinte := couleur.darkened(0.25) if j == 3 else couleur
			doigt.append(_anneau(p, bb.z * r, nrm * r, os, teinte))
			if j < 3:
				ang += pli
				p += (d * cos(ang) + paume_n * sin(ang)) * long * float([0.45, 0.31, 0.24][j])
				r *= 0.9
		_peau(doigt, true, true)
	# Pouce, sur le bord avant de la main.
	var p0: Vector3 = o + (d * 0.012 - bb.z * 0.03 + paume_n * 0.006) * g
	var d1 := (d * 0.55 - bb.z * 0.65 + paume_n * 0.35).normalized()
	var d2 := (d * 0.85 - bb.z * 0.2 + paume_n * 0.45).normalized()
	if pose == "poing":
		d2 = (paume_n * 0.85 + d * 0.5 + bb.z * 0.3).normalized()
	var pouce := []
	var b1 := base(d1, paume_n)
	var b2 := base(d2, paume_n)
	pouce.append(_anneau(p0, b1.x * 0.0125 * g, b1.z * 0.0125 * g, os, couleur))
	pouce.append(_anneau(p0 + d1 * 0.036 * g, b1.x * 0.011 * g, b1.z * 0.011 * g, os, couleur))
	pouce.append(_anneau(p0 + (d1 * 0.036 + d2 * 0.022) * g, b2.x * 0.0095 * g, b2.z * 0.0095 * g, os, couleur))
	pouce.append(_anneau(p0 + (d1 * 0.036 + d2 * 0.034) * g, b2.x * 0.006 * g, b2.z * 0.006 * g, os, couleur.darkened(0.25)))
	_peau(pouce, true, true)


# --- Tête ---

## Le crâne et le visage : une direction (depuis le centre de la tête) donne un point de la surface.
## Tout est en mètres pour une taille de référence ; le visage regarde vers -Z.
## On part d'un visage type (les yeux, le nez, la bouche y sont toujours au même
## endroit : l'affichage s'y repère), puis on le déforme selon les traits du personnage.
func _forme_tete(d: Vector3) -> Vector3:
	# La forme générale vient d'une tête de référence (voir tete_ref.gd) : un crâne plus long que
	# large, des tempes plates, des pommettes, une mâchoire à angle, un menton. Un rang de sommets
	# reste à hauteur constante : la ligne de la bouche est un rang.
	var rho := Ref.rayon(d)
	var plat := Vector2(d.x, d.z)
	plat = plat.normalized() if plat.length_squared() > 1e-12 else Vector2.ZERO
	var p := Vector3(plat.x * rho, Ref.hauteur(d), plat.y * rho)
	var face := smoothstep(-0.2, -0.62, d.z)
	var fx := p.x
	var fy := p.y
	_fq = Vector3(fx, fy, face)
	if face > 0.0:
		var ax := absf(fx)
		var out := 0.0
		# Par-dessus la référence : ce qui distingue un visage d'un autre, et un mort d'un vivant.
		var carrure := float(_vis["carrure"])
		var gras := float(_vis["gras"])
		var vieux := smoothstep(0.45, 1.0, float(_vis["age"]))
		# Front droit ou fuyant ; arcades plus ou moins fortes (marquées sur un visage massif).
		out -= 0.005 * float(_vis["front"]) * smoothstep(0.035, 0.1, fy) * exp(-pow(fx / 0.06, 2.0))
		out += 0.003 * (0.35 + float(_vis["arcade"]) + 0.8 * carrure) * exp(-pow((fy - 0.032) / 0.009, 2.0) - pow(fx / 0.052, 2.0)) * (0.7 + 0.3 * smoothstep(0.0, 0.02, ax))
		# L'oeil : l'orbite se creuse chez le mort et avec l'âge ; la paupière bombe sur le globe ; les poches dessous.
		var ex := ax - 0.031
		var ey := fy - 0.013
		out -= (0.0035 if _mort else 0.0012 * vieux) * exp(-pow(ex / 0.0155, 2.0) - pow(ey / 0.011, 2.0))
		out += 0.0012 * exp(-pow(ex / 0.0105, 2.0) - pow(ey / 0.0065, 2.0))
		out += 0.0013 * vieux * exp(-pow(ex / 0.012, 2.0) - pow((ey + 0.0115) / 0.004, 2.0))
		# Le nez : plus ou moins long, fort sur un visage massif, avec ou sans bosse sur l'arête.
		out += 0.0045 * (float(_vis["nez"]) + 0.45 * carrure + 0.3 * vieux) * exp(-pow(fx / 0.011, 2.0) - pow((fy + 0.018) / 0.02, 2.0))
		out += 0.0028 * float(_vis["bosse"]) * exp(-pow(fx / 0.007, 2.0) - pow((fy + 0.001) / 0.009, 2.0))
		# Pommettes saillantes ou effacées.
		out += 0.0038 * (float(_vis["pommettes"]) - 0.5 * gras) * exp(-pow((ax - 0.047) / 0.015, 2.0) - pow((fy + 0.006) / 0.011, 2.0))
		# Joues pleines ou creuses : elles se remplissent avec le poids, se vident avec l'âge et la mort.
		out += 0.004 * (float(_vis["joues"]) + 1.3 * gras - 0.6 * vieux - (1.6 if _mort else 0.0)) * exp(-pow((ax - 0.039) / 0.02, 2.0) - pow((fy + 0.045) / 0.022, 2.0))
		# Les bajoues : la peau tombe de part et d'autre du menton, avec l'âge ou le poids.
		out += 0.0045 * maxf(vieux, 0.8 * gras) * exp(-pow((ax - 0.033) / 0.013, 2.0) - pow((fy + 0.08) / 0.012, 2.0))
		# Le menton : en retrait ou en avant, carré sur un visage massif.
		out += 0.005 * (float(_vis["prognathe"]) + 0.4 * carrure) * exp(-pow(fx / (0.026 + 0.008 * carrure), 2.0) - pow((fy + 0.088) / 0.016, 2.0))
		# La bouche : deux lèvres plus ou moins charnues (elles s'amincissent avec l'âge), et la fente entre elles.
		var bx := exp(-pow(fx / 0.026, 2.0))
		var charnu := maxf(0.0, 0.6 + 0.5 * float(_vis["levres"]) - 0.25 * carrure - 0.4 * vieux)
		out += 0.0016 * charnu * bx * exp(-pow((fy + 0.0545) / 0.0035, 2.0))
		out += 0.002 * charnu * bx * exp(-pow((fy + 0.0645) / 0.0042, 2.0))
		out -= (0.004 if _mort else 0.0022) * exp(-pow(fx / 0.02, 2.0) - pow((fy + 0.0592) / 0.002, 2.0))
		p.z -= out * face
	# Les traits propres au personnage déforment le visage type (et ce qui est dessiné dessus avec lui).
	var bas := smoothstep(-0.01, -0.07, fy)
	p.x *= (1.0 + (0.11 * float(_vis["machoire"]) + 0.09 * float(_vis["carrure"]) + 0.08 * float(_vis["gras"])) * bas) * (1.0 + 0.035 * float(_vis["crane"]))
	p.y -= (0.009 * float(_vis["menton"]) + 0.004 * float(_vis["carrure"])) * smoothstep(-0.035, -0.1, fy)
	# Visage court ou long : tout ce qui est sous les yeux s'étire.
	p.y += 0.1 * float(_vis["long"]) * minf(fy - 0.013, 0.0)
	p.x *= 1.0 + 0.22 * float(_vis["nez_large"]) * exp(-pow(fx / 0.022, 2.0) - pow((fy + 0.03) / 0.014, 2.0)) * face
	return p * _ts


## Hauteur de la ligne de la bouche sur le visage type, et épaisseur de la bande qui s'étire dessous.
## Mêmes valeurs que dans le programme d'affichage.
func _bouche_y() -> float:
	return -0.0596 if _mort else -0.0588


func _bouche_e() -> float:
	return 0.0036 if _mort else 0.0012


## Part de la mâchoire dans chaque sommet de la tête : tout ce qui est sous la ligne de la bouche,
## d'un coup entre les lèvres, progressivement sur les joues. À appeler juste après _forme_tete.
func _poids_tete(d: Vector3) -> Dictionary:
	var y0 := _bouche_y()
	var y1 := lerpf(y0 - _bouche_e(), -0.088, smoothstep(0.016, 0.036, absf(_fq.x)))
	var w := clampf((_fq.y - y0) / (y1 - y0), 0.0, 1.0)
	w = w * w * (3.0 - 2.0 * w) * smoothstep(0.35, -0.15, d.z)
	if w < 0.002:
		return {TETE: 1.0}
	return {TETE: 1.0 - w, MACHOIRE: w}


func _couleur_tete(d: Vector3, _p: Vector3) -> Color:
	var fx := _fq.x
	var fy := _fq.y
	var face := _fq.z
	_q1 = [fx, fy, face, float(_vis["barbe"]) * (0.5 if _mort else 1.0)]
	var col := _c_peau
	var ax := absf(fx)
	# Les grandes ombres du visage : orbites, joues creuses. Le détail est dessiné à l'affichage.
	var orbite := exp(-pow((ax - 0.031) / 0.019, 2.0) - pow((fy - 0.014) / 0.013, 2.0)) * face
	col = col.lerp(Color(0.1, 0.075, 0.08) if _mort else col.darkened(0.35), orbite * (0.6 if _mort else 0.3))
	if _mort:
		col = col.lerp(col.darkened(0.35), exp(-pow((ax - 0.04) / 0.02, 2.0) - pow((fy + 0.046) / 0.022, 2.0)) * face)
	else:
		# Le sang affleure aux joues, au nez, aux oreilles.
		var rose := exp(-pow((ax - 0.04) / 0.02, 2.0) - pow((fy + 0.02) / 0.018, 2.0)) + 0.7 * exp(-pow(fx / 0.012, 2.0) - pow((fy + 0.024) / 0.01, 2.0))
		col = col.lerp(Color(col.r * 1.05, col.g * 0.84, col.b * 0.82), minf(1.0, rose) * 0.55 * face)
	# Le cuir chevelu prend la teinte des cheveux qui le couvrent.
	if _coiffure != "":
		col = col.lerp(_c_cheveux, (0.8 if _coiffure != "ras" else 0.5) * smoothstep(-0.05, 0.05, _bord_cheveux(d)))
	elif _coiffure == "degarni" and d.y > 0.3:
		col = col.lerp(_c_cheveux, 0.12)
	return col


## Distance (sans unité) à la lisière des cheveux : positive là où ils poussent.
func _bord_cheveux(d: Vector3) -> float:
	# Limite basse : haute sur le front, au-dessus de l'oreille sur le côté, basse sur la nuque.
	var lim := lerpf(0.62, -0.5, smoothstep(-0.3, 0.7, d.z))
	if _coiffure == "long":
		lim = lerpf(0.62, -0.95, smoothstep(-0.38, 0.25, d.z))
	var b := d.y - lim
	if _coiffure == "degarni":
		b = minf(b, maxf(0.55 - d.y, d.z - 0.5))    # le dessus du crâne est nu
	return b


func _garder_cheveux(d: Vector3) -> bool:
	return _bord_cheveux(d) > -0.12


func _forme_cheveux(d: Vector3) -> Vector3:
	var p := _forme_tete(d) / _ts
	var ep := 0.008
	if _coiffure == "long":
		ep = 0.014
		# Sous le crâne, les cheveux tombent droit au lieu de suivre la mâchoire.
		var tombe := smoothstep(0.0, -0.6, d.y)
		p.x = lerpf(p.x, signf(d.x) * 0.078 * sqrt(maxf(0.0, 1.0 - d.z * d.z * 0.8)), tombe * 0.9)
		p.z = lerpf(p.z, d.z * 0.105 + 0.012, tombe * 0.7 * smoothstep(-0.2, 0.3, d.z))
		p.y -= 0.03 * tombe
	elif _coiffure == "degarni":
		ep = 0.006
	ep *= 0.8 + 0.4 * sin(d.x * 13.0 + d.z * 9.0) * sin(d.y * 11.0)
	# À la lisière, les cheveux se couchent sur la peau.
	ep *= smoothstep(-0.12, 0.1, _bord_cheveux(d))
	return (p + Vector3(d.x, d.y * 0.9, d.z).normalized() * (ep + 0.003)) * _ts


func _couleur_cheveux(d: Vector3, _p: Vector3) -> Color:
	_q1 = [0.0, 0.0, _bord_cheveux(d), 0.0]
	return _c_cheveux


func _garder_bonnet(d: Vector3) -> bool:
	return d.y > lerpf(0.36, -0.3, smoothstep(-0.35, 0.5, d.z))


func _forme_bonnet(d: Vector3) -> Vector3:
	var p := _forme_tete(d) / _ts
	var lim := lerpf(0.36, -0.3, smoothstep(-0.35, 0.5, d.z))
	# Le revers est un peu plus épais que le reste, et le bord se referme sur la tête.
	var ep := 0.007 + 0.005 * smoothstep(lim + 0.34, lim + 0.2, d.y) - 0.007 * smoothstep(lim + 0.1, lim, d.y)
	p.y += 0.012 * smoothstep(0.55, 1.0, d.y)
	return (p + d * ep) * _ts


## Le pavillon de l'oreille : un disque mince, ourlé au bord, creusé au centre, décollé vers l'arrière.
func _forme_oreille(d: Vector3) -> Vector3:
	var r2 := d.y * d.y + d.z * d.z
	var dehors := 1.0 if d.x * _cote_oreille > 0.0 else 0.0
	var x := d.x * 0.0035
	x += _cote_oreille * dehors * (0.003 * smoothstep(0.55, 0.9, r2) - 0.0035 * (1.0 - smoothstep(0.0, 0.5, r2)))
	var y := d.y * 0.028 * (1.0 - 0.3 * smoothstep(0.0, -1.0, d.y))
	var z := d.z * 0.0145
	x += _cote_oreille * (z + 0.0145) * 0.2
	return Vector3(x, y, z) * _ts * (1.0 + 0.16 * float(_vis["oreilles"]) + 0.1 * smoothstep(0.45, 1.0, float(_vis["age"])))

var _cote_oreille := 1.0


func _couleur_oreille(d: Vector3, _p: Vector3) -> Color:
	var creux := (1.0 - smoothstep(0.0, 0.55, d.y * d.y + d.z * d.z)) * (1.0 if d.x * _cote_oreille > 0.0 else 0.0)
	var col := _c_peau if _mort else Color(_c_peau.r * 1.04, _c_peau.g * 0.88, _c_peau.b * 0.86)
	return col.darkened(0.1 + 0.45 * creux)


func _tete() -> void:
	var t: Vector3 = repos[TETE].origin
	var cy: float = repos[COU].origin.y
	var s := _ts
	var peau := _c_peau
	_mat = PEAU
	# Cou : large à la base, les trapèzes le rejoignent ; la pomme d'Adam pointe devant.
	_cotes = 14
	var mg := 0.92 if _mort else 1.0
	var cou := []
	cou.append(_anneau(Vector3(0, cy - 0.06, 0.014), Vector3(0.066 * mg, 0, 0), Vector3(0, 0, 0.062 * mg), {POITRINE: 0.6, COU: 0.4}, peau.darkened(0.15)))
	cou.append(_anneau(Vector3(0, cy - 0.01, 0.012), Vector3(0.053 * mg, 0, 0), Vector3(0, 0, 0.055 * mg), {COU: 1.0}, peau.darkened(0.1)))
	cou.append(_anneau(Vector3(0, cy + 0.035, 0.008), Vector3(0.049 * mg, 0, 0), Vector3(0, 0, 0.056 * mg), {COU: 0.75, TETE: 0.25}, peau.darkened(0.1)))
	cou.append(_anneau(Vector3(0, t.y + 0.03, 0.008), Vector3(0.048 * mg, 0, 0), Vector3(0, 0, 0.052 * mg), {COU: 0.4, TETE: 0.6}, peau.darkened(0.2)))
	_peau(cou, false, false)
	var centre := t + Vector3(0, 0.075 * s, -0.012)
	var os := {TETE: 1.0}
	# Le visage : maillage serré devant, lâche derrière.
	_mat = VISAGE
	_q2 = Vector2(clampf(_c_cheveux.get_luminance() * 1.6, 0.03, 0.6), _vis["age"])
	_globe(centre, 56, 64, _forme_tete, _poids_tete, _couleur_tete, Callable(), 0.5,
			[_bouche_y() / 0.114, (_bouche_y() - _bouche_e()) / 0.114])
	_q1 = [0.0, 0.0, 1.0, 0.0]
	# Oreilles.
	_mat = PEAU
	for cote2: float in [-1.0, 1.0]:
		_cote_oreille = cote2
		var dir2 := Vector3(cote2, -0.03, 0.14).normalized()
		var pos2 := centre + _forme_tete(dir2) + Vector3(-cote2 * 0.001, 0.0, 0.004) * s
		_globe(pos2, 10, 14, _forme_oreille, os, _couleur_oreille)
	if _coiffure != "" and _coiffure != "ras":
		_mat = CHEVEUX
		# Même découpage que le crâne : les deux surfaces restent parallèles, sans se traverser.
		_globe(centre, 56, 64, _forme_cheveux, os, _couleur_cheveux, _garder_cheveux, 0.5)
		_q1 = [0.0, 0.0, 1.0, 0.0]
	_q2 = Vector2.ZERO


func _bonnet(couleur: Color) -> void:
	var centre: Vector3 = repos[TETE].origin + Vector3(0, 0.075 * _ts, -0.012)
	var lim_c := couleur
	_globe(centre, 20, 24, _forme_bonnet, {TETE: 1.0},
			func(d: Vector3, _p: Vector3) -> Color: return lim_c.darkened(0.2) if d.y < lerpf(0.36, -0.3, smoothstep(-0.35, 0.5, d.z)) + 0.3 else lim_c,
			_garder_bonnet)


## Capuche relevée : un tube ouvert sur le visage, qui retombe sur les épaules.
func _capuche(couleur: Color) -> void:
	_cotes = 16
	var t: Vector3 = repos[TETE].origin
	var s := _ts
	var cy := t.y + 0.07 * s
	var os := {TETE: 0.85, COU: 0.15}
	# [avancée, hauteur du centre, demi-largeur, demi-hauteur, teinte]
	var sec := [
		[-0.128, cy + 0.01, 0.094, 0.124, couleur.darkened(0.75)],   # l'intérieur du bord
		[-0.152, cy + 0.012, 0.101, 0.131, couleur.darkened(0.25)],  # le bord, épais
		[-0.136, cy + 0.012, 0.108, 0.14, couleur],
		[-0.06, cy + 0.006, 0.113, 0.147, couleur],
		[0.03, cy + 0.0, 0.113, 0.148, couleur],
		[0.1, cy - 0.016, 0.095, 0.127, couleur],
		[0.142, cy - 0.04, 0.05, 0.07, couleur],
	]
	var anneaux := []
	for e in sec:
		anneaux.append(_anneau(Vector3(0, e[1], float(e[0]) * s), Vector3(float(e[2]) * s, 0, 0), Vector3(0, float(e[3]) * s, 0), os, e[4]))
	_peau(anneaux, false, true)
	# L'intérieur est dans l'ombre.
	_ombre(Vector3(0, cy, -0.13 * s), 0.11, 0.6, anneaux[0]["debut"], anneaux[0]["debut"] + _cotes)


## Capuche rabattue : un bourrelet de tissu derrière la nuque.
func _capuche_basse(couleur: Color) -> void:
	var cy: float = repos[COU].origin.y
	var centre := Vector3(0, cy - 0.035, 0.085 * float(m["c"]) + 0.02)
	var forme := func(d: Vector3) -> Vector3:
		return Vector3(d.x * 0.115, d.y * 0.062 - 0.02 * d.x * d.x, d.z * 0.05 + 0.012 * d.y)
	var c2 := couleur
	_globe(centre, 8, 14, forme, {POITRINE: 0.7, COU: 0.3},
			func(d: Vector3, _p: Vector3) -> Color: return c2.darkened(0.35) if d.y > 0.5 else c2)


func _sac(couleur: Color) -> void:
	_cotes = 12
	_mat = JEAN
	var vy: float = repos[VENTRE].origin.y
	var py: float = repos[POITRINE].origin.y
	var dos := _sur_tronc(py + 0.05, PI / 2.0).z
	var z := dos + 0.082
	var fonce := couleur.darkened(0.3)
	var sec := [
		[vy - 0.03, 0.105, 0.05, {VENTRE: 0.5, POITRINE: 0.5}, fonce],
		[vy - 0.02, 0.135, 0.078, {VENTRE: 0.5, POITRINE: 0.5}, fonce],
		[vy + 0.03, 0.15, 0.088, {VENTRE: 0.35, POITRINE: 0.65}, couleur],
		[py + 0.02, 0.152, 0.09, {POITRINE: 1.0}, couleur],
		[py + 0.13, 0.15, 0.085, {POITRINE: 1.0}, couleur],
		[py + 0.185, 0.132, 0.07, {POITRINE: 1.0}, couleur],
		[py + 0.2, 0.1, 0.05, {POITRINE: 1.0}, fonce],
	]
	var anneaux := []
	for e in sec:
		anneaux.append(_anneau(Vector3(0, e[0], z), Vector3(e[1], 0, 0), Vector3(0, 0, e[2]), e[3], e[4], 0.5))
	_peau(anneaux, true, true)
	# Le rabat qui ferme le dessus, plus large que le sac.
	var rabat := []
	for e2: Array in [[py + 0.09, 0.154, 0.094], [py + 0.16, 0.157, 0.095], [py + 0.205, 0.14, 0.08], [py + 0.215, 0.09, 0.045]]:
		rabat.append(_anneau(Vector3(0, e2[0], z + 0.004), Vector3(e2[1], 0, 0), Vector3(0, 0, e2[2]), {POITRINE: 1.0}, couleur.darkened(0.12), 0.5))
	_peau(rabat, false, true)
	# Une poche sur le devant du sac.
	var poche := []
	for e3: Array in [[vy + 0.0, 0.09, 0.02], [vy + 0.02, 0.105, 0.036], [py - 0.0, 0.105, 0.036], [py + 0.03, 0.09, 0.02]]:
		poche.append(_anneau(Vector3(0, e3[0], z + 0.085), Vector3(e3[1], 0, 0), Vector3(0, 0, e3[2]), {VENTRE: 0.3, POITRINE: 0.7}, couleur.darkened(0.08), 0.5))
	_peau(poche, true, true)
	# Sangles du rabat, boucles de métal terni.
	for cote: float in [-1.0, 1.0]:
		var sangle := []
		for e4: Array in [[py + 0.2, 0.05], [py + 0.13, 0.097], [py + 0.05, 0.1], [py + 0.02, 0.098]]:
			sangle.append(_anneau(Vector3(cote * 0.07, e4[0], z + float(e4[1])), Vector3(0.013, 0, 0), Vector3(0, 0.004, 0.004), {POITRINE: 1.0}, couleur.darkened(0.55), 0.6))
		_peau(sangle, true, true)
		_tache(Vector3(cote * 0.07, py + 0.05, z + 0.1), 0.02, Color(0.3, 0.3, 0.28), 0.8)
	# Une couverture roulée, sanglée au-dessus du sac.
	_mat = LAINE
	var rouleau := []
	var gris := Color(0.23, 0.24, 0.22)
	for x: float in [-0.178, -0.165, -0.08, 0.0, 0.08, 0.165, 0.178]:
		var r := 0.03 if absf(x) > 0.17 else (0.057 if absf(x) > 0.1 else 0.054)
		rouleau.append(_anneau(Vector3(x, py + 0.262, z - 0.01), Vector3(0, r, 0), Vector3(0, 0, r), {POITRINE: 1.0}, gris.darkened(0.4) if absf(x) > 0.17 else gris))
	_peau(rouleau, true, true)
	_mat = JEAN
	for x2: float in [-0.1, 0.1]:
		var lien := []
		for x3: float in [x2 - 0.009, x2 + 0.009]:
			lien.append(_anneau(Vector3(x3, py + 0.262, z - 0.01), Vector3(0, 0.06, 0), Vector3(0, 0, 0.06), {POITRINE: 1.0}, couleur.darkened(0.55)))
		_peau(lien, false, false)
	# Bretelles : deux bandes qui suivent le torse et passent par-dessus l'épaule.
	_cotes = 8
	for cote2: float in [-1.0, 1.0]:
		var bande := []
		var x4 := 0.112 * float(m["c"])
		var points := []
		for y: float in [py - 0.04, py + 0.05, py + 0.12, py + 0.17]:
			points.append(_sur_tronc(y, AVANT + cote2 * asin(clampf(x4 / float(_coupe_tronc(y)[1]), -0.95, 0.95)), 0.006))
		points.append(Vector3(cote2 * x4, py + 0.228, 0.01))
		for y2: float in [py + 0.19, py + 0.13]:
			points.append(_sur_tronc(y2, PI / 2.0 - cote2 * asin(clampf(x4 / float(_coupe_tronc(y2)[1]), -0.95, 0.95)), 0.008))
		for p: Vector3 in points:
			var plat := Vector3(0, 0.007, 0.007) if absf(p.z) > 0.05 else Vector3(0, 0.007, 0)
			bande.append(_anneau(p, Vector3(0.021, 0, 0), plat, {POITRINE: 1.0}, couleur.darkened(0.5), 0.6))
		_peau(bande, true, true)


func _batte() -> void:
	_cotes = 10
	var o: Vector3 = repos[BATTE].origin
	var bois := Color(0.5, 0.41, 0.28)
	var bande := Color(0.12, 0.115, 0.11)
	var manche := [[0.0, 0.019], [0.016, 0.021], [0.032, 0.0135], [0.1, 0.0142], [0.19, 0.0138], [0.27, 0.0145]]
	var corps_b := [[0.27, 0.0142, bois], [0.4, 0.0185, bois], [0.52, 0.026, bois], [0.66, 0.0315, bois.darkened(0.08)],
			[0.74, 0.0325, bois.darkened(0.14)], [0.785, 0.029, bois.darkened(0.22)], [0.8, 0.018, bois.darkened(0.3)]]
	_mat = CUIR
	var a1 := []
	for e in manche:
		a1.append(_anneau(o + Vector3(0, e[0], 0), Vector3(e[1], 0, 0), Vector3(0, 0, e[1]), {BATTE: 1.0}, bande))
	_peau(a1, true, false)
	_mat = BOIS
	var a2 := []
	for e2 in corps_b:
		a2.append(_anneau(o + Vector3(0, e2[0], 0), Vector3(e2[1], 0, 0), Vector3(0, 0, e2[1]), {BATTE: 1.0}, e2[2]))
	_peau(a2, false, true)
	# Elle a déjà servi : le bout est marqué.
	_tache(o + Vector3(0.02, 0.7, -0.02), 0.06, Color(0.16, 0.12, 0.09), 0.6, BATTE)


# --- Finitions ---

## Crasse générale : elle remonte par le bas des jambes. Les morts sont plus sales que les vivants.
func _finitions() -> void:
	var haut := 0.5 * float(m["s"])
	var fond := 0.22 if _mort else 0.06
	var bas := 0.6 if _mort else 0.42
	for k in _v.size():
		if _b[k * 4] == BATTE:
			continue
		var y := _x[k * 4 + 1]
		var sale := fond + bas * smoothstep(haut, 0.0, y)
		_uv[k].y = maxf(_uv[k].y, sale)


# --- Outils de maillage ---

func _sommet(p: Vector3, poids: Dictionary, couleur: Color) -> int:
	var k := _v.size()
	_v.append(p)
	_n.append(Vector3.ZERO)
	_c.append(Color(couleur.r, couleur.g, couleur.b, 0.0))
	_x.append(p.x)
	_x.append(p.y)
	_x.append(p.z)
	_x.append(float(_mat))
	_uv.append(Vector2(1.0, 0.0))
	_x1.append_array(_q1)
	_uv2.append(_q2)
	var os := poids.keys()
	var total := 0.0
	for o in os:
		total += poids[o]
	for j in 4:
		if j < os.size():
			_b.append(os[j])
			_w.append(poids[os[j]] / total)
		else:
			_b.append(0)
			_w.append(0.0)
	return k


## Ajoute un anneau de sommets. "carre" < 1 équarrit la section ; "frange" décale chaque
## sommet au hasard le long d'un vecteur (ourlet déchiré).
func _anneau(centre: Vector3, ax: Vector3, az: Vector3, poids: Dictionary, couleur: Color,
		carre := 1.0, frange := Vector3.ZERO, grain := 0.035) -> Dictionary:
	var debut := _v.size()
	for k in _cotes:
		var a := TAU * float(k) / _cotes
		var ca := cos(a)
		var sa := sin(a)
		if carre != 1.0:
			ca = signf(ca) * pow(absf(ca), carre)
			sa = signf(sa) * pow(absf(sa), carre)
		var p := centre + ax * ca + az * sa
		if frange != Vector3.ZERO:
			p += frange * _rng.randf_range(-1.0, 1.0)
		var f := 1.0 + _rng.randf_range(-grain, grain)
		_sommet(p, poids, Color(couleur.r * f, couleur.g * f, couleur.b * f))
	return {"debut": debut, "centre": centre, "poids": poids, "couleur": couleur, "n": _cotes}


## Relie des anneaux successifs en une manche, avec ou sans bouchons.
func _peau(anneaux: Array, bouchon_debut: bool, bouchon_fin: bool) -> void:
	for j in anneaux.size() - 1:
		var a: Dictionary = anneaux[j]
		var b: Dictionary = anneaux[j + 1]
		var n: int = a["n"]
		var milieu: Vector3 = (a["centre"] + b["centre"]) * 0.5
		for k in n:
			var k2 := (k + 1) % n
			var a0: int = a["debut"] + k
			var a1: int = a["debut"] + k2
			var b0: int = b["debut"] + k
			var b1: int = b["debut"] + k2
			var ext := (_v[a0] + _v[a1] + _v[b0] + _v[b1]) * 0.25 - milieu
			_tri(a0, b0, a1, ext)
			_tri(a1, b0, b1, ext)
	if bouchon_debut:
		_bouchon(anneaux[0], anneaux[0]["centre"] - anneaux[1]["centre"])
	if bouchon_fin:
		_bouchon(anneaux[-1], anneaux[-1]["centre"] - anneaux[-2]["centre"])


func _bouchon(a: Dictionary, ext: Vector3) -> void:
	var centre := _sommet(a["centre"], a["poids"], a["couleur"])
	var n: int = a["n"]
	for k in n:
		_tri(centre, a["debut"] + k, a["debut"] + (k + 1) % n, ext)


## Surface fermée sculptée par une fonction : "forme" reçoit une direction (depuis le centre) et
## rend un point ; "teinte" reçoit la direction et le point. "garder" permet de n'en tracer
## qu'une partie (calotte de cheveux, bonnet). "serre" resserre les sommets vers le visage (-Z).
func _globe(centre: Vector3, nlat: int, nlon: int, forme: Callable, poids: Variant, teinte: Callable,
		garder := Callable(), serre := 0.0, rangs := []) -> void:
	var debut := _v.size()
	var ok := PackedByteArray()
	# Latitudes des rangs de sommets. "rangs" force certains rangs à une hauteur exacte
	# (la ligne de la bouche), en déplaçant les plus proches.
	var lat := []
	for j in nlat + 1:
		lat.append(PI * float(j) / nlat)
	var voulus := []
	for dy: float in rangs:
		voulus.append(acos(clampf(-dy, -1.0, 1.0)))
	voulus.sort()
	var dernier := 0
	for a_v: float in voulus:
		var j_v := clampi(roundi(a_v / PI * nlat), dernier + 1, nlat - 1)
		lat[j_v] = a_v
		dernier = j_v
	for j in nlat + 1:
		var a: float = lat[j]
		for k in nlon:
			var u := TAU * float(k) / nlon
			var ph := u - serre * sin(u - 1.5 * PI)
			var d := Vector3(sin(a) * cos(ph), -cos(a), sin(a) * sin(ph))
			if garder.is_valid() and not garder.call(d):
				# Hors de la partie tracée : un sommet de remplissage, qu'aucun triangle n'utilise.
				_sommet(centre, {TETE: 1.0}, Color.BLACK)
				ok.append(0)
				continue
			var p: Vector3 = forme.call(d)
			var pd: Dictionary = poids.call(d) if poids is Callable else poids
			var col: Color = teinte.call(d, p)
			_sommet(centre + p, pd, col)
			ok.append(1)
	for j in nlat:
		for k in nlon:
			var k2 := (k + 1) % nlon
			var a0 := debut + j * nlon + k
			var a1 := debut + j * nlon + k2
			var b0 := a0 + nlon
			var b1 := a1 + nlon
			if ok[a0 - debut] + ok[a1 - debut] + ok[b0 - debut] + ok[b1 - debut] < 4:
				continue
			var ext := (_v[a0] + _v[a1] + _v[b0] + _v[b1]) * 0.25 - centre
			_tri(a0, b0, a1, ext)
			_tri(a1, b0, b1, ext)


## Un triangle dont la face avant regarde vers "ext" (Godot : sens horaire = face avant).
func _tri(a: int, b: int, c: int, ext: Vector3) -> void:
	var n := (_v[b] - _v[a]).cross(_v[c] - _v[a])
	if n.dot(ext) > 0.0:
		var t := b
		b = c
		c = t
		n = -n
	_i.append(a)
	_i.append(b)
	_i.append(c)
	_n[a] -= n
	_n[b] -= n
	_n[c] -= n


func _normales() -> void:
	for k in _n.size():
		_n[k] = _n[k].normalized() if _n[k].length() > 0.0 else Vector3.UP


## Teinte les sommets proches d'un point (tache, usure). "os" >= 0 : seulement ceux de cet os.
func _tache(centre: Vector3, rayon: float, couleur: Color, force: float, os := -1) -> void:
	for k in _v.size():
		var d := _v[k].distance_to(centre)
		if d < rayon:
			if os >= 0 and _b[k * 4] != os:
				continue
			var f := force * smoothstep(rayon, rayon * 0.35, d)
			var a := _c[k].a
			_c[k] = _c[k].lerp(couleur, f)
			_c[k].a = a


## Sang séché autour d'un point : l'affichage en déchire les bords.
func _sang(centre: Vector3, rayon: float, force: float) -> void:
	for k in _v.size():
		var d := _v[k].distance_to(centre)
		if d < rayon and _b[k * 4] != BATTE:
			_c[k].a = maxf(_c[k].a, force * smoothstep(rayon, rayon * 0.3, d))


## Assombrit un creux où la lumière n'entre pas (sommets de "debut" à "fin").
func _ombre(centre: Vector3, rayon: float, force: float, debut := 0, fin := -1) -> void:
	if fin < 0:
		fin = _v.size()
	for k in range(debut, fin):
		var d := _v[k].distance_to(centre)
		if d < rayon:
			_uv[k].x *= 1.0 - force * smoothstep(rayon, rayon * 0.35, d)


## Salit les sommets proches d'un point.
func _sale(centre: Vector3, rayon: float, force: float, debut := 0) -> void:
	for k in range(debut, _v.size()):
		var d := _v[k].distance_to(centre)
		if d < rayon:
			_uv[k].y = maxf(_uv[k].y, force * smoothstep(rayon, rayon * 0.35, d))
