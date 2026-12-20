extends Node3D
## L'habillage du jeu : ciel, brume, sol, maisons, épaves, arbres, herbe, poteaux.
## Rien ici ne décide de la partie : les murs et meubles qu'on ne traverse pas restent ceux
## de world.gd. Seuls les poteaux et les troncs ajoutent des obstacles, les mêmes chez tous
## (voir "solides"). Tout est fabriqué par le code, comme dans la vitrine.
##
## Touches : F2 lumière (crépuscule, jour gris, nuit), F3 qualité, F4 lampe torche.

const Ambiance := preload("res://scripts/vitrine/ambiance.gd")
const Geo := preload("res://scripts/vitrine/geo.gd")
const Matieres := preload("res://scripts/vitrine/matieres.gd")
const Terrain := preload("res://scripts/vitrine/terrain.gd")
const Vegetation := preload("res://scripts/vitrine/vegetation.gd")
const MaisonJeu := preload("res://scripts/decor_maison.gd")
const Mains := preload("res://scripts/decor_mains.gd")
const Layout := preload("res://scripts/layout.gd")
const Forest := preload("res://scripts/sim/forest.gd")

const REGLAGES := "user://image.cfg"
const ROUTE := 3.0          # demi-largeur de la chaussée
const BORD := 60.0          # demi-côté du terrain où l'on marche
const POTEAU_Z := 4.6
const POTEAU_PAS := 24.0
const VOITURES := [
	[Vector3(-6, 0, 1.6), 0.03, Color(1.9, 0.5, 0.42)],
	[Vector3(7, 0, -1.6), PI - 0.05, Color(0.85, 1.0, 1.5)],
]
## Grands arbres : [x, z, hauteur, graine, essence]. Tous hors de la zone où circulent les zombies.
const ARBRES := [
	[-23.0, 22.0, 13.0, 3, "chene"], [-5.0, 24.5, 10.5, 8, "frene"], [9.5, 21.5, 12.0, 12, "chene"],
	[27.0, 23.0, 14.0, 17, "chene"], [-31.0, -22.0, 12.5, 21, "frene"], [-14.0, -24.0, 14.5, 26, "chene"],
	[4.0, -21.5, 11.0, 33, "chene"], [20.5, -23.5, 13.0, 38, "frene"], [40.0, -8.5, 12.0, 41, "chene"],
	[41.5, 10.0, 10.0, 47, "frene"], [-40.0, 6.5, 13.5, 52, "chene"], [-39.0, -11.0, 11.0, 58, "chene"],
	[49.0, 27.0, 14.0, 63, "chene"], [-50.0, -28.0, 13.0, 69, "frene"], [-48.0, 31.0, 12.0, 74, "chene"],
	[52.0, -30.0, 12.5, 80, "frene"],
]
const NOMS_LUMIERE := {"crepuscule": "crépuscule", "jour": "jour gris", "nuit": "nuit"}
const NOMS_QUALITE := ["automatique (60 images/s)", "basse", "moyenne", "haute"]
const IMAGE_MS := 1000.0 / 60.0   # budget d'une image pour tenir 60 images par seconde

const GRAIN := """
shader_type canvas_item;
uniform float force = 0.012;
uniform float bords = 0.22;
float h(vec2 p){ vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
void fragment(){
	vec2 c = UV - 0.5;
	float v = smoothstep(0.35, 0.95, length(c * vec2(1.0, 0.8))) * bords;
	float g = h(FRAGCOORD.xy + fract(TIME * 7.0) * 311.0) - 0.5;
	float ag = abs(g) * force * (1.0 - v);
	float alpha = v + ag;
	COLOR = vec4(vec3(g > 0.0 ? ag / max(alpha, 0.0001) : 0.0), alpha);
}
"""

var ambiance: Node3D

var _veg: RefCounted
var _lampes: Array[OmniLight3D] = []
var _herbe_fine: Array[MultiMeshInstance3D] = []
var _torche: SpotLight3D
var _torche_voulue := false
var lampe_permise := true     # le jeu la retire à qui n'a pas de lampe en main
var _courant := true
var _camera_fixe: Camera3D
var _choix_qualite := 0      # 0 = automatique, sinon 1 à 3 imposé par le joueur
var _cout_ms := 0.0          # coût moyen d'une image (processeur + carte graphique)
var _lent := 0.0             # secondes passées au-dessus du budget
var _rapide := 0.0           # secondes passées largement en dessous
var _echelle := 1.0          # dernier recours en automatique : calculer moins de points


# --- Ce qui compte pour la partie : les obstacles ajoutés, identiques chez tous ---

## Volumes qu'on ne traverse pas, ajoutés par l'habillage : [taille, centre].
static func solides() -> Array:
	var out := []
	for x in _poteaux_x():
		if absf(x) < BORD - 1.0:
			out.append([Vector3(0.3, 4.0, 0.3), Vector3(x, 2.0, POTEAU_Z)])
	for a: Array in ARBRES:
		var d: float = a[2] * 0.07
		out.append([Vector3(d, 4.0, d), Vector3(a[0], 2.0, a[1])])
	return out


static func _poteaux_x() -> Array[float]:
	var out: Array[float] = []
	var x := -186.0
	while x < 190.0:
		out.append(x)
		x += POTEAU_PAS
	return out


# --- Relief et nature du sol ---

## Plat là où l'on joue ; au-delà, la vallée remonte au nord et au sud vers des pentes boisées.
static func hauteur(x: float, z: float) -> float:
	var az := absf(z)
	var ax := absf(x)
	var dehors := maxf(maxf(ax, az) - (BORD + 2.0), 0.0)
	if dehors <= 0.0:
		return 0.0
	var h := pow(maxf(az - (BORD + 2.0), 0.0), 1.36) * 0.028
	h += Terrain.bruit(x, z, 0.02) * 1.5 * smoothstep(0.0, 40.0, dehors)
	h += (Terrain.bruit(x, z, 0.0032) * 22.0 + Terrain.bruit(x + 300.0, z, 0.0011) * 30.0) * smoothstep(90.0, 400.0, az)
	h += pow(maxf(ax - 150.0, 0.0), 1.2) * 0.012 * smoothstep(0.0, 60.0, az)
	# La route et ses abords restent plats d'un bout à l'autre de la vallée, comme la station des eaux.
	# Toute la vallée où l'on marche est plate, jusqu'au bout de la forêt.
	var plat := smoothstep(Forest.LIMIT_Z + 3.0, Forest.LIMIT_Z + 30.0, az)
	var station := maxf(maxf(absf(x - 170.0) - 40.0, az - 36.0), 0.0)
	return h * smoothstep(0.0, 14.0, dehors) * plat * smoothstep(0.0, 12.0, station) - _sous_la_foret(x, z)


## Là où la forêt dessine son propre sol, celui-ci passe juste en dessous (et bien en dessous
## du lit de la rivière).
static func _sous_la_foret(x: float, z: float) -> float:
	var az := absf(z)
	if az < Forest.ROAD_HALF + 0.3 or az > Forest.LIMIT_Z + 6.0 or maxf(absf(x), az) < Forest.DECOR_HALF + 0.8:
		return 0.0
	if Forest.town_gap(x, z) < 0.8:
		return 0.0
	return 1.3 if absf(z - Forest.river_z(x)) < 14.0 else 0.08


static func _maison_proche(x: float, z: float) -> Vector3:
	var best := Vector3.ZERO
	var dmin := INF
	for c in Layout.house_centers():
		var d := Vector2(x - c.x, z - c.z).length_squared()
		if d < dmin:
			dmin = d
			best = c
	return best


## Masques du sol : r = chaussée, g = terre battue, b = humidité (flaques).
static func masques(x: float, z: float) -> Color:
	var az := absf(z)
	var route := 1.0 - smoothstep(ROUTE - 0.15, ROUTE + 0.15, az + Terrain.bruit(x, z, 0.9) * 0.12)
	var terre := (1.0 - smoothstep(ROUTE + 0.2, ROUTE + 1.5, az + Terrain.bruit(x, z, 0.5) * 0.35)) * 0.8
	var c := _maison_proche(x, z)
	var dx := absf(x - c.x)
	var dz := absf(z - c.z)
	# Allée de la route à la porte, et sol piétiné autour de la maison.
	var allee := 1.0 - smoothstep(0.6, 1.4, dx + Terrain.bruit(x, z, 0.8) * 0.3)
	if az > absf(c.z) or az < ROUTE:
		allee = 0.0
	var mur := Vector2(maxf(dx - Layout.HOUSE_W * 0.5, 0.0), maxf(dz - Layout.HOUSE_D * 0.5, 0.0)).length()
	var seuil := (1.0 - smoothstep(0.3, 1.3, mur + Terrain.bruit(x, z, 0.7) * 0.3)) * 0.9
	terre = maxf(maxf(terre, allee), seuil)
	var creux := smoothstep(0.42, 0.62, -Terrain.bruit(x + 40.0, z, 0.16) * 0.5 - Terrain.bruit(x, z + 9.0, 0.45) * 0.5)
	var humide := creux * maxf(route * 0.9, terre)
	return Color(route, terre * (1.0 - route), humide, 1.0)


static func _dans_maison(x: float, z: float, marge: float) -> bool:
	var c := _maison_proche(x, z)
	return absf(x - c.x) < Layout.HOUSE_W * 0.5 + marge and absf(z - c.z) < Layout.HOUSE_D * 0.5 + marge


static func _sous_voiture(x: float, z: float) -> bool:
	for v: Array in VOITURES:
		var p: Vector3 = v[0]
		if absf(x - p.x) < 2.3 and absf(z - p.z) < 1.1:
			return true
	return false


# --- Construction ---

const LANTERNE_OMBRE := 35.0   # distance (m) jusqu'où la lanterne d'une maison porte des ombres
const SOL_PAVE := 48    # cases de côté pour un pavé du sol (29 m au centre, où la maille est fine)

func _ready() -> void:
	name = "Habillage"
	Matieres.regler("sol_y", 0.0)
	ambiance = Ambiance.new()
	add_child(ambiance)
	_veg = Vegetation.new()
	_sol()
	_maisons()
	_voitures()
	_poteaux()
	_arbres()
	_foret()
	_herbe()
	_feuilles()
	_voile()
	_charger_reglages()
	_camera_de_prise()


func _sol() -> void:
	var coords := PackedFloat32Array()
	var pas := 0.6
	var c := -66.0
	while c <= 66.001:
		coords.append(c)
		c += pas
	var all := PackedFloat32Array()
	var outer := PackedFloat32Array()
	var edge := 66.0
	while edge < 430.0:
		pas = minf(pas * 1.22, 16.0)
		edge += pas
		outer.append(edge)
	for k in range(outer.size() - 1, -1, -1):
		all.append(-outer[k])
	all.append_array(coords)
	all.append_array(outer)
	var n := all.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	verts.resize(n * n)
	norms.resize(n * n)
	cols.resize(n * n)
	for j in n:
		for i in n:
			var x := all[i]
			var z := all[j]
			verts[j * n + i] = Vector3(x, hauteur(x, z), z)
			var d := 0.5
			norms[j * n + i] = Vector3(hauteur(x - d, z) - hauteur(x + d, z), 2.0 * d, hauteur(x, z - d) - hauteur(x, z + d)).normalized()
			cols[j * n + i] = masques(x, z) if maxf(absf(x), absf(z)) < 70.0 else Color(0, 0, 0, 1)
	# Le même sol, découpé en pavés de SOL_PAVE cases : d'un seul tenant, ses 166 000 triangles
	# étaient redessinés en entier pour l'ombre de chaque lampe et pour chaque tranche de
	# l'ombre du soleil. Les points et les normales sont ceux du sol entier : aucun raccord.
	var groupe := Node3D.new()
	groupe.name = "Sol"
	add_child(groupe)
	var j0 := 0
	while j0 < n - 1:
		var j1 := mini(j0 + SOL_PAVE, n - 1)
		var i0 := 0
		while i0 < n - 1:
			var i1 := mini(i0 + SOL_PAVE, n - 1)
			var large := i1 - i0 + 1
			var pv := PackedVector3Array()
			var pn := PackedVector3Array()
			var pc := PackedColorArray()
			for j in range(j0, j1 + 1):
				pv.append_array(verts.slice(j * n + i0, j * n + i1 + 1))
				pn.append_array(norms.slice(j * n + i0, j * n + i1 + 1))
				pc.append_array(cols.slice(j * n + i0, j * n + i1 + 1))
			idx = PackedInt32Array()
			for j in j1 - j0:
				for i in i1 - i0:
					var a := j * large + i
					idx.append(a); idx.append(a + 1); idx.append(a + large)
					idx.append(a + 1); idx.append(a + large + 1); idx.append(a + large)
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = pv
			arrays[Mesh.ARRAY_NORMAL] = pn
			arrays[Mesh.ARRAY_COLOR] = pc
			arrays[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(0, Matieres.get_mat("sol_jeu"))
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			groupe.add_child(mi)
			i0 = i1
		j0 = j1


func _maisons() -> void:
	var g := Geo.new(5)
	var maison := MaisonJeu.new()
	var centres := Layout.house_centers()
	# Un lot de maillages par maison (le même chantier, vidé entre deux : rien ne change aux
	# pièces) : la lanterne d'une maison ne redessine plus les cinq autres pour faire son ombre.
	var groupe := Node3D.new()
	groupe.name = "Maisons"
	add_child(groupe)
	for i in centres.size():
		maison.construire(g, centres[i], i)
		g.poser(groupe, "Maison%d" % i)
		g.vider()
	for p in maison.lampes:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color(1.0, 0.66, 0.36)
		l.light_energy = 2.6
		l.omni_range = 9.0
		l.omni_attenuation = 1.3
		l.shadow_bias = 0.06
		l.light_volumetric_fog_energy = 0.6
		# De loin, la lanterne éclaire toujours mais son ombre n'est plus calculée : six lanternes,
		# six faces chacune, redessinaient tout le quartier à chaque image, même hors de vue utile.
		l.distance_fade_enabled = true
		l.distance_fade_begin = 4000.0
		l.distance_fade_shadow = LANTERNE_OMBRE
		l.distance_fade_length = 10.0
		add_child(l)
		_lampes.append(l)


## Deux épaves de berlines sur la chaussée, dans le volume des voitures du jeu (4,2 x 1,4 x 1,8 m).
func _voitures() -> void:
	var g := Geo.new(9)
	for v: Array in VOITURES:
		var cap: float = v[1]
		# Repère de l'épave : avant vers -z. Elle est posée le long de la route (axe x).
		_voiture(g, Transform3D(Basis(Vector3.UP, PI / 2.0 + cap), v[0]), v[2], true)
	g.poser(self, "Epaves")


## Une berline, l'avant vers -z, posée sur y = 0. "epave" : plus une vitre (il n'en reste que
## les montants) ; les autres ont des vitres teintées au travers desquelles on voit l'habitacle.
func _voiture(g: Geo, xf: Transform3D, teinte: Color, epave := false) -> void:
	var larg := 1.66
	var long := xf * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO)    # profils : x le long de la voiture, vers l'arrière
	# La caisse : le capot, le coffre et, entre les deux, une cuvette — l'habitacle, où l'on
	# voit ceux qui sont assis. Elle descend entre les roues : les pieds n'en dépassent pas.
	var caisse := PackedVector2Array([
		Vector2(-2.04, 0.3), Vector2(-2.08, 0.56), Vector2(-2.0, 0.72), Vector2(-1.15, 0.82), Vector2(-1.1, 0.86),
		Vector2(-0.86, 0.86), Vector2(-0.84, 0.28), Vector2(0.76, 0.28), Vector2(0.8, 0.36), Vector2(1.4, 0.36), Vector2(1.42, 0.9), Vector2(1.5, 0.9),
		Vector2(2.02, 0.84), Vector2(2.08, 0.56), Vector2(2.03, 0.3), Vector2(0.87, 0.3), Vector2(0.82, 0.19),
		Vector2(-0.84, 0.19), Vector2(-0.89, 0.3),
	])
	g.extrusion(caisse, larg, long, "carrosserie", teinte)
	# Le toit, d'un montant à l'autre.
	g.extrusion(PackedVector2Array([Vector2(-0.52, 1.335), Vector2(0.82, 1.365), Vector2(0.8, 1.32), Vector2(-0.5, 1.29)]), larg, long, "carrosserie", teinte)
	var sombre := Color(0.5, 0.52, 0.54)
	# Pare-brise et lunette arrière : teintés, on voit au travers dans les deux sens.
	for pan: Array in [[Vector3(0, 0.86, -1.1), Vector3(0, 1.31, -0.53)], [Vector3(0, 1.33, 0.83), Vector3(0, 0.93, 1.46)]]:
		var a: Vector3 = pan[0]
		var b: Vector3 = pan[1]
		var demi := Vector3(larg / 2.0 - 0.05, 0.0, 0.0)
		var n := (b - a).cross(Vector3.RIGHT).normalized()
		if not epave:
			g.plaque(PackedVector3Array([xf * (a - demi), xf * (a + demi), xf * (b + demi), xf * (b - demi)]), xf.basis * (n if n.y > 0.0 else -n), "verre_auto", sombre)
	for s: float in [-1.0, 1.0]:
		var bord := s * (larg / 2.0 - 0.03)
		# La portière, de la cuvette à la ceinture de caisse ; les montants ; les vitres de côté.
		g.extrusion(PackedVector2Array([Vector2(-0.86, 0.28), Vector2(-0.86, 0.86), Vector2(-0.99, 0.86), Vector2(-0.98, 0.885), Vector2(1.3, 0.925), Vector2(1.4, 0.9), Vector2(1.4, 0.36), Vector2(0.8, 0.36), Vector2(0.76, 0.28)]),
			0.06, long * Transform3D(Basis.IDENTITY, Vector3(0, 0, -bord)), "carrosserie", teinte)
		g.extrusion(PackedVector2Array([Vector2(-1.13, 0.855), Vector2(-0.52, 1.335), Vector2(-0.4, 1.335), Vector2(-0.4, 1.29), Vector2(-0.46, 1.285), Vector2(-0.99, 0.87)]),
			0.06, long * Transform3D(Basis.IDENTITY, Vector3(0, 0, -bord)), "carrosserie", teinte)
		g.extrusion(PackedVector2Array([Vector2(0.7, 1.36), Vector2(0.82, 1.365), Vector2(1.5, 0.9), Vector2(1.28, 0.92), Vector2(0.7, 1.3)]),
			0.06, long * Transform3D(Basis.IDENTITY, Vector3(0, 0, -bord)), "carrosserie", teinte)
		g.boite(Vector3(0.06, 0.42, 0.07), xf * Transform3D(Basis.IDENTITY, Vector3(bord, 1.1, 0.16)), "carrosserie", teinte, 0.004)
		var cote := s * (larg / 2.0 - 0.012)
		if not epave:
			g.plaque(PackedVector3Array([xf * Vector3(cote, 0.88, -0.98), xf * Vector3(cote, 1.29, -0.45), xf * Vector3(cote, 1.3, 0.72), xf * Vector3(cote, 0.92, 1.29)]), xf.basis * Vector3(s, 0, 0), "verre_auto", sombre)
		# Les sièges : deux à l'avant (assise, dossier, appuie-tête), une banquette à l'arrière.
		var tissu := Color(0.3, 0.29, 0.3)
		g.boite(Vector3(0.48, 0.16, 0.5), xf * Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(s * 0.4, 0.33, -0.3)), "tissu", tissu, 0.04)
		g.boite(Vector3(0.46, 0.68, 0.11), xf * Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(s * 0.4, 0.72, 0.03)), "tissu", tissu, 0.04)
		g.boite(Vector3(0.24, 0.15, 0.08), xf * Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(s * 0.4, 1.12, 0.12)), "tissu", tissu.darkened(0.15), 0.03)
		g.boite(Vector3(0.24, 0.15, 0.08), xf * Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(s * 0.4, 1.12, 1.17)), "tissu", tissu.darkened(0.15), 0.03)
	g.boite(Vector3(larg - 0.16, 0.16, 0.52), xf * Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0, 0.33, 0.72)), "tissu", Color(0.3, 0.29, 0.3), 0.04)
	g.boite(Vector3(larg - 0.16, 0.66, 0.12), xf * Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 0.7, 1.07)), "tissu", Color(0.3, 0.29, 0.3), 0.04)
	g.boite(Vector3(larg - 0.14, 0.03, 0.36), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.9, 1.26)), "plastique_noir", Color.WHITE, 0.01)
	# La planche de bord, la casquette des compteurs, la colonne et le volant (à gauche).
	g.boite(Vector3(larg - 0.12, 0.2, 0.3), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.79, -0.98)), "plastique_noir", Color.WHITE, 0.04)
	var v := xf * Mains.volant()
	g.boite(Vector3(0.38, 0.1, 0.16), xf * Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(Mains.VOLANT.x, 0.91, -0.9)), "plastique_noir", Color.WHITE, 0.03)
	for x: float in [-0.08, 0.08]:
		g.cylindre(xf * Vector3(Mains.VOLANT.x + x, 0.915, -0.83), xf * Vector3(Mains.VOLANT.x + x, 0.918, -0.817), 0.045, 10, "email", Color(0.75, 0.75, 0.7))
	g.cylindre(v * Vector3(0, 0, -0.26), v * Vector3(0, 0, -0.01), 0.03, 7, "plastique_noir")
	g.cylindre(v * Vector3(0, 0, -0.03), v * Vector3(0, 0, 0.012), 0.05, 8, "plastique_noir")
	var jante := PackedVector3Array()
	var rayons := PackedFloat32Array()
	for k in 15:
		var ang := TAU * float(k) / 14.0
		jante.append(v * Vector3(cos(ang) * Mains.VOLANT_RAYON, sin(ang) * Mains.VOLANT_RAYON, 0.0))
		rayons.append(0.015)
	g.tube(jante, rayons, 6, "plastique_noir", Color.WHITE, false)
	for ang: float in [0.0, PI, -PI / 2.0]:
		g.boite(Vector3(Mains.VOLANT_RAYON, 0.03, 0.014), v * Transform3D(Basis(Vector3.BACK, ang), Vector3(cos(ang), sin(ang), 0.0) * Mains.VOLANT_RAYON * 0.5 + Vector3(0, 0, -0.008)), "plastique_noir", Color.WHITE, 0.004)
	for s: float in [-1.0, 1.0]:
		g.boite(Vector3(0.008, 0.56, 0.012), xf * Transform3D(Basis.IDENTITY, Vector3(s * (larg / 2.0 + 0.002), 0.6, 0.16)), "plastique_noir", Color.WHITE, 0.0)
		g.boite(Vector3(0.008, 0.56, 0.012), xf * Transform3D(Basis.IDENTITY, Vector3(s * (larg / 2.0 + 0.002), 0.6, -0.95)), "plastique_noir", Color.WHITE, 0.0)
		g.boite(Vector3(0.02, 0.03, 0.13), xf * Transform3D(Basis.IDENTITY, Vector3(s * (larg / 2.0 + 0.01), 0.8, -0.05)), "plastique_noir", Color.WHITE, 0.004)
		g.boite(Vector3(0.1, 0.12, 0.05), xf * Transform3D(Basis(Vector3.UP, s * 0.3), Vector3(s * (larg / 2.0 + 0.09), 0.95, -0.95)), "plastique_noir", Color.WHITE, 0.015)
		g.boite(Vector3(0.014, 0.06, 3.5), xf * Transform3D(Basis.IDENTITY, Vector3(s * (larg / 2.0 + 0.007), 0.5, 0.0)), "plastique_noir", Color.WHITE, 0.004)
		for z: float in [-1.3, 1.28]:
			g.cylindre(xf * Vector3(s * (larg / 2.0 - 0.22), 0.34, z), xf * Vector3(s * (larg / 2.0 + 0.012), 0.34, z), 0.36, 14, "plastique_noir")
			var plat := 0.05 if (s < 0.0 and z < 0.0) else 0.0
			g.cylindre(xf * Vector3(s * (larg / 2.0 - 0.2), 0.29 - plat, z), xf * Vector3(s * (larg / 2.0 + 0.02), 0.29 - plat, z), 0.29, 16, "pneu")
			g.cylindre(xf * Vector3(s * larg / 2.0, 0.29 - plat, z), xf * Vector3(s * (larg / 2.0 + 0.03), 0.29 - plat, z), 0.16, 10, "zinc", Color(0.7, 0.7, 0.7))
		g.boite(Vector3(0.32, 0.13, 0.04), xf * Transform3D(Basis.IDENTITY, Vector3(s * 0.56, 0.66, -2.03)), "email", Color(0.62, 0.64, 0.62), 0.015)
		g.boite(Vector3(0.3, 0.12, 0.03), xf * Transform3D(Basis.IDENTITY, Vector3(s * 0.6, 0.72, 2.045)), "email", Color(0.34, 0.12, 0.1), 0.01)
	g.boite(Vector3(0.7, 0.11, 0.03), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.66, -2.03)), "plastique_noir", Color.WHITE, 0.008)
	g.boite(Vector3(larg + 0.06, 0.18, 0.14), xf * Transform3D(Basis(Vector3.BACK, 0.04), Vector3(0, 0.42, -2.05)), "plastique_noir", Color.WHITE, 0.04)
	g.boite(Vector3(larg + 0.06, 0.18, 0.14), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.42, 2.06)), "plastique_noir", Color.WHITE, 0.04)
	g.boite(Vector3(0.5, 0.11, 0.01), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.42, -2.125)), "email", Color(0.6, 0.6, 0.55), 0.002)


## Poteaux de bois et leurs fils, le long de la route. Un fil a cédé.
func _poteaux() -> void:
	var g := Geo.new(14)
	var r := RandomNumberGenerator.new()
	r.seed = 8
	var tetes: Array = []
	var xs := _poteaux_x()
	for i in xs.size():
		var x := xs[i]
		var pied := Vector3(x, hauteur(x, POTEAU_Z) - 0.3, POTEAU_Z)
		var b := Basis(Vector3.RIGHT, r.randf_range(-0.03, 0.03)) * Basis(Vector3.BACK, r.randf_range(-0.035, 0.035))
		var h := 8.3
		var haut := pied + b * Vector3(0, h, 0)
		g.tube(PackedVector3Array([pied, pied.lerp(haut, 0.5), haut]), PackedFloat32Array([0.14, 0.115, 0.09]), 8, "bois_gris", Color(0.75, 0.7, 0.62))
		var bras := Transform3D(b, pied + b * Vector3(0, h - 0.45, 0))
		g.boite(Vector3(0.09, 0.11, 1.7), bras, "bois_gris", Color(0.8, 0.75, 0.7), 0.01)
		var liste: Array[Vector3] = []
		for k in 3:
			var p := bras * Vector3(0, 0.055, -0.72 + 0.72 * float(k))
			g.cylindre(p, p + b * Vector3(0, 0.13, 0), 0.03, 6, "email", Color(0.5, 0.55, 0.52))
			liste.append(p + b * Vector3(0, 0.13, 0))
		tetes.append(liste)
	for i in tetes.size() - 1:
		for k in 3:
			var a: Vector3 = tetes[i][k]
			var c: Vector3 = tetes[i + 1][k]
			if absf(a.x - 30.0) < 1.0 and k == 0:
				_fil(g, a, Vector3(a.x + 4.0, 0.03, a.z - 1.6), 0.4, true)
				continue
			_fil(g, a, c, r.randf_range(0.5, 0.75), false)
	g.poser(self, "Poteaux")


func _fil(g: Geo, a: Vector3, c: Vector3, fleche: float, tombe: bool) -> void:
	var pts := PackedVector3Array()
	var ray := PackedFloat32Array()
	var n := 14
	for i in n + 1:
		var t := float(i) / float(n)
		var p := a.lerp(c, t)
		if tombe:
			p = a.lerp(c, pow(t, 2.2))
			p.y = lerpf(a.y, c.y, pow(t, 0.75))
		else:
			p.y -= fleche * 4.0 * t * (1.0 - t)
		pts.append(p)
		ray.append(0.011)
	g.tube(pts, ray, 3, "fil", Color.WHITE, false)


func _arbres() -> void:
	var groupe := Node3D.new()
	groupe.name = "Arbres"
	add_child(groupe)
	for a: Array in ARBRES:
		var g := Geo.new(a[3])
		_veg._arbre(g, a[3], a[2], a[4], 5)
		var mi := MeshInstance3D.new()
		mi.mesh = g.maillage("ecorce")
		mi.position = Vector3(a[0], -0.15, a[1])
		groupe.add_child(mi)


## Les pentes boisées autour de la vallée : feuillus nus puis résineux, qui se perdent dans la brume.
func _foret() -> void:
	var modeles: Array[ArrayMesh] = []
	for k in 6:
		var g := Geo.new(40 + k)
		_veg._arbre(g, 70 + k, 1.0, "chene", 3 if k < 4 else 2)
		modeles.append(g.maillage("ecorce"))
	var listes: Array = [[], [], [], [], [], []]
	var sapins: Array[Transform3D] = []
	var r := RandomNumberGenerator.new()
	r.seed = 99
	for i in 30000:
		var x := r.randf_range(-390.0, 390.0)
		var z := r.randf_range(-390.0, 390.0)
		var loin := maxf(absf(x), absf(z))
		if loin < BORD + 6.0 or absf(z) < Forest.LIMIT_Z + 3.0:
			continue   # dans la vallée, les arbres sont ceux de la forêt (sim/forest.gd) : de vrais obstacles
		var bois := Terrain.bruit(x, z, 0.006) * 0.5 + 0.5
		var pente := smoothstep(BORD + 4.0, 120.0, absf(z))
		var haie := 1.0 - smoothstep(0.0, 4.0, absf(fposmod(x + Terrain.bruit(z, 0.0, 0.02) * 18.0, 62.0) - 31.0))
		var dens := maxf(pente * smoothstep(0.2, 0.5, bois), haie * 0.3 * (1.0 - pente))
		if r.randf() > dens:
			continue
		var y := hauteur(x, z)
		var resineux := smoothstep(90.0, 200.0, absf(z)) * 0.9 + 0.08 * pente
		if r.randf() < resineux:
			var s := r.randf_range(12.0, 22.0)
			sapins.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s * r.randf_range(0.8, 1.1), s, s * r.randf_range(0.8, 1.1))), Vector3(x, y - 0.3, z)))
		else:
			var s := r.randf_range(8.0, 15.0)
			var k := r.randi() % 4 if loin < 140.0 else 4 + r.randi() % 2
			listes[k].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.85, 1.1), s)), Vector3(x, y - 0.2, z)))
	# Par dalles : d'une ville, ou le dos tourné, on ne dessine plus tout le tour de la vallée
	# (2,4 millions de triangles d'un bloc), et l'ombre du soleil ne prend que les arbres proches.
	for k in 6:
		_veg._multi_dalles(self, "Bois%d" % k, modeles[k], listes[k], k < 4, 70.0 if k < 4 else 130.0)
	_veg._multi_dalles(self, "Sapins", _veg._sapin(), sapins, false, 130.0)


## Répartit des instances en dalles carrées, chacune masquée au-delà de "portee" : de loin,
## l'herbe fine ne coûte plus rien.
func _dalles(nom: String, mesh: Mesh, xfs: Array, cols: Array, cote: float, portee: float) -> Array[MultiMeshInstance3D]:
	var par_dalle := {}
	for i in xfs.size():
		var o: Vector3 = (xfs[i] as Transform3D).origin
		var cle := Vector2i(floori(o.x / cote), floori(o.z / cote))
		if not par_dalle.has(cle):
			par_dalle[cle] = []
		par_dalle[cle].append(i)
	var out: Array[MultiMeshInstance3D] = []
	var groupe := Node3D.new()
	groupe.name = nom
	add_child(groupe)
	for cle: Vector2i in par_dalle:
		var centre := Vector3((float(cle.x) + 0.5) * cote, 0, (float(cle.y) + 0.5) * cote)
		var liste: Array = par_dalle[cle]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = liste.size()
		for k in liste.size():
			var xf: Transform3D = xfs[liste[k]]
			xf.origin -= centre
			mm.set_instance_transform(k, xf)
			mm.set_instance_color(k, cols[liste[k]])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.position = centre
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = portee
		mmi.visibility_range_end_margin = 4.0
		groupe.add_child(mmi)
		out.append(mmi)
	return out


func _herbe_possible(x: float, z: float) -> float:
	if maxf(absf(x), absf(z)) < 70.0:
		var m := masques(x, z)
		if m.r > 0.25 or m.g > 0.55:
			return 0.0
		if _dans_maison(x, z, 0.2) or _sous_voiture(x, z):
			return 0.0
		return 1.0 - m.g * 1.2
	return 1.0


func _herbe() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 31
	var paille := Color(0.33, 0.28, 0.14)
	var olive := Color(0.15, 0.17, 0.07)
	var brun := Color(0.2, 0.15, 0.08)
	# Deux nappes : des touffes fines et serrées dans le quartier, visibles de près seulement ;
	# des touffes plus grosses et plus rares partout, visibles de loin.
	for nappe in 2:
		var xfs: Array = []
		var cols: Array = []
		var demi := Vector2(52.0, 36.0) if nappe == 0 else Vector2(92.0, 84.0)
		var total := 70000 if nappe == 0 else 26000
		for i in total:
			var x := r.randf_range(-demi.x, demi.x)
			var z := r.randf_range(-demi.y, demi.y)
			var ok := _herbe_possible(x, z)
			if ok <= 0.0 or r.randf() > ok:
				continue
			# Herbe haute là où personne ne passe : au pied des murs, en friche derrière les maisons.
			var friche := Terrain.bruit(x, z, 0.09) * 0.5 + 0.5
			var h := lerpf(0.14, 0.42, friche) * r.randf_range(0.6, 1.3)
			h += 0.22 * smoothstep(13.0, 20.0, absf(z))
			h += 0.2 * (1.0 - smoothstep(0.0, 1.2, absf(absf(z) - ROUTE - 1.9)))
			var large := r.randf_range(0.8, 1.5) if nappe == 0 else r.randf_range(2.0, 3.6)
			if nappe == 1:
				h *= 1.25
			var basis := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(large, h, large))
			xfs.append(Transform3D(basis, Vector3(x, hauteur(x, z) - 0.01, z)))
			var c := paille.lerp(olive, clampf(Terrain.bruit(x, z, 0.05) * 0.8 + 0.45 + r.randf_range(-0.25, 0.25), 0.0, 1.0))
			c = c.lerp(brun, r.randf() * 0.4)
			cols.append(c * r.randf_range(0.75, 1.2))
		if nappe == 0:
			_herbe_fine = _dalles("HerbeFine", _veg._touffe(11, 0.006, 0.11), xfs, cols, 13.0, 40.0)
		else:
			_dalles("HerbeLarge", _veg._touffe(8, 0.013, 0.2), xfs, cols, 30.0, 120.0)


## Feuilles mortes : le vent les pousse au pied des murs, des troncs et sur les bords de la route.
func _feuilles() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var xfs: Array = []
	var cols: Array = []
	var teintes := [Color(0.38, 0.24, 0.08), Color(0.22, 0.13, 0.06), Color(0.11, 0.075, 0.045), Color(0.42, 0.33, 0.11), Color(0.3, 0.19, 0.08)]
	for i in 220000:
		if xfs.size() >= 26000:
			break
		var x := r.randf_range(-56.0, 56.0)
		var z := r.randf_range(-38.0, 38.0)
		if _dans_maison(x, z, 0.12) or _sous_voiture(x, z):
			continue
		var c := _maison_proche(x, z)
		var mur := Vector2(maxf(absf(x - c.x) - Layout.HOUSE_W * 0.5, 0.0), maxf(absf(z - c.z) - Layout.HOUSE_D * 0.5, 0.0)).length()
		var d := 0.04 + (1.0 - smoothstep(0.0, 1.2, mur))
		for a: Array in ARBRES:
			d += 0.8 * (1.0 - smoothstep(0.0, a[2] * 0.6, Vector2(x - a[0], z - a[1]).length()))
		d += 0.55 * (1.0 - smoothstep(0.0, 0.6, absf(absf(z) - ROUTE - 0.1)))
		d *= 0.55 + 0.9 * (Terrain.bruit(x, z, 0.35) * 0.5 + 0.5)
		if absf(z) < ROUTE - 0.3:
			d *= 0.25
		if r.randf() * 1.6 > d:
			continue
		var s := r.randf_range(0.05, 0.1)
		var basis := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.35, 0.35)) * Basis(Vector3.BACK, r.randf_range(-0.35, 0.35))
		xfs.append(Transform3D(basis.scaled(Vector3(s, s, s)), Vector3(x, 0.012 + r.randf() * 0.02, z)))
		var col: Color = teintes[r.randi() % teintes.size()]
		cols.append(col * r.randf_range(0.7, 1.25))
	_dalles("Feuilles", _veg._feuille(), xfs, cols, 20.0, 46.0)


## Grain léger et bords à peine assombris, sous l'affichage du jeu.
func _voile() -> void:
	var couche := CanvasLayer.new()
	couche.layer = 0
	add_child(couche)
	var sh := Shader.new()
	sh.code = GRAIN
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var rect := ColorRect.new()
	rect.material = mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	couche.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# --- Réglages d'image ---

func _charger_reglages() -> void:
	var cfg := ConfigFile.new()
	cfg.load(REGLAGES)
	var lumiere: String = cfg.get_value("image", "lumiere", "crepuscule")
	var qualite: int = cfg.get_value("image", "qualite", 0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lumiere="):
			lumiere = arg.trim_prefix("--lumiere=")
		elif arg.begins_with("--qualite="):
			qualite = int(arg.trim_prefix("--qualite="))
	if not Ambiance.LUMIERES.has(lumiere):
		lumiere = "crepuscule"
	_choix_qualite = clampi(qualite, 0, 3)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	# En automatique, on part de la qualité moyenne et la mesure ajuste ensuite.
	_appliquer(lumiere, _choix_qualite if _choix_qualite > 0 else 2)


func _appliquer(lumiere: String, qualite: int) -> void:
	ambiance.appliquer(lumiere)
	ambiance.regler_qualite(qualite)
	# Le jeu demande d'y voir un peu plus clair que le tableau de la vitrine.
	ambiance.env.ambient_light_energy *= 1.3
	ambiance.env.tonemap_exposure *= 1.1
	if lumiere == "nuit":
		# Le clair de lune : faible, mais par temps clair on devine les troncs et le sentier.
		ambiance.soleil.light_energy *= _lune
		ambiance.env.ambient_light_energy *= lerpf(0.95, 1.45, clampf((_lune - 0.8) / 1.8, 0.0, 1.0))
	var q: int = ambiance.qualite()
	for l in _lampes:
		l.shadow_enabled = q >= 2
	for h in _herbe_fine:
		h.visibility_range_end = [24.0, 40.0, 55.0][q - 1]
	_torche_voulue = ambiance.lampe_voulue()


## Le jeu règle la lumière d'après l'heure.
func set_light(lumiere: String) -> void:
	if Ambiance.LUMIERES.has(lumiere) and ambiance.lumiere != lumiere:
		_appliquer(lumiere, ambiance.qualite())
		set_power(_courant)


## Ce que donne la lune cette nuit (voir sim/lights.gd, moonlight) : selon le temps qu'il fait.
var _lune := 1.0

func set_moon(facteur: float) -> void:
	if is_equal_approx(facteur, _lune):
		return
	_lune = facteur
	if ambiance.lumiere == "nuit":
		_appliquer("nuit", ambiance.qualite())
		set_power(_courant)


## Le temps qu'il fait : la brume s'épaissit ou se lève.
func set_fog(facteur: float) -> void:
	ambiance.regler_brume(facteur)


## Plus de courant : les lanternes des maisons s'éteignent.
func set_power(on: bool) -> void:
	_courant = on
	for l in _lampes:
		l.visible = on


func lampe_allumee() -> bool:
	return _torche_voulue and lampe_permise


func _enregistrer() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("image", "lumiere", ambiance.lumiere)
	cfg.set_value("image", "qualite", _choix_qualite)
	cfg.save(REGLAGES)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F2:
			var noms: Array = Ambiance.NOMS
			_appliquer(noms[(noms.find(ambiance.lumiere) + 1) % noms.size()], ambiance.qualite())
			_enregistrer()
			Net.notice.emit("Lumière : %s" % NOMS_LUMIERE[ambiance.lumiere])
		KEY_F3:
			_choix_qualite = (_choix_qualite + 1) % 4
			_echelle = 1.0
			_lent = 0.0
			_rapide = 0.0
			_appliquer(ambiance.lumiere, _choix_qualite if _choix_qualite > 0 else 2)
			_enregistrer()
			Net.notice.emit("Qualité d'image : %s" % NOMS_QUALITE[_choix_qualite])
		KEY_F4:
			_torche_voulue = not _torche_voulue


## Qualité automatique : on mesure ce que coûte réellement chaque image (et non le nombre
## d'images affichées, plafonné par l'écran). Trop cher pour 60 images par seconde : on baisse
## d'un cran, puis on calcule moins de points. Beaucoup de marge : on remonte.
func _tenir_la_cadence(delta: float) -> void:
	var vp := get_viewport().get_viewport_rid()
	var cout := RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.viewport_get_measured_render_time_gpu(vp)
	# Si l'image met plus longtemps que prévu à arriver, c'est aussi un signe (processeur chargé).
	var reel := delta * 1000.0
	_cout_ms = lerpf(_cout_ms, maxf(cout, reel if reel > IMAGE_MS * 1.15 else 0.0), 0.05)
	if _choix_qualite != 0:
		return
	if _cout_ms > IMAGE_MS * 0.95:
		_lent += delta
		_rapide = 0.0
	elif _cout_ms < IMAGE_MS * 0.5:
		_rapide += delta
		_lent = 0.0
	else:
		_lent = maxf(0.0, _lent - delta)
		_rapide = 0.0
	var q: int = ambiance.qualite()
	if _lent > 1.5:
		_lent = 0.0
		if q > 1:
			_appliquer(ambiance.lumiere, q - 1)
		elif _echelle > 0.5:
			_echelle = maxf(0.5, _echelle - 0.1)
		_cout_ms = IMAGE_MS * 0.7   # laisse le temps à la mesure de retomber
	elif _rapide > 8.0:
		_rapide = 0.0
		if _echelle < 1.0:
			_echelle = minf(1.0, _echelle + 0.1)
		elif q < 3:
			_appliquer(ambiance.lumiere, q + 1)
		_cout_ms = IMAGE_MS * 0.7
	if q == 1:
		get_viewport().scaling_3d_scale = 0.75 * _echelle


func _process(delta: float) -> void:
	_tenir_la_cadence(delta)
	# La lampe torche suit la caméra du joueur (elle n'existe qu'une fois la partie lancée).
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam == _camera_fixe:
		return
	if _torche == null or _torche.get_parent() != cam:
		if _torche != null:
			_torche.queue_free()
		_torche = SpotLight3D.new()
		_torche.position = Vector3(0.18, -0.22, -0.1)
		_torche.light_color = Color(1.0, 0.93, 0.8)
		_torche.light_energy = 7.0
		_torche.spot_range = 32.0
		_torche.spot_angle = 26.0
		_torche.spot_angle_attenuation = 0.7
		_torche.spot_attenuation = 1.3
		_torche.shadow_enabled = true
		_torche.shadow_bias = 0.04
		_torche.light_volumetric_fog_energy = 2.2
		cam.add_child(_torche)
	_torche.visible = _torche_voulue and lampe_permise


## Pour les captures : --cam=x,y,z,vx,vy,vz place une caméra fixe qui regarde le point v.
func _camera_de_prise() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--cam="):
			var v := arg.trim_prefix("--cam=").split_floats(",")
			if v.size() >= 6:
				_camera_fixe = Camera3D.new()
				_camera_fixe.fov = 62.0
				_camera_fixe.far = 2500.0
				add_child(_camera_fixe)
				_camera_fixe.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]))
				_garder_camera.call_deferred()


func _garder_camera() -> void:
	while is_inside_tree():
		_camera_fixe.make_current()
		await get_tree().process_frame
