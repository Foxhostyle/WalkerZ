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
const Layout := preload("res://scripts/layout.gd")

const REGLAGES := "user://image.cfg"
const ROUTE := 3.0          # demi-largeur de la chaussée
const BORD := Layout.TERRAIN   # demi-côté du terrain où l'on marche
const POTEAU_Z := 4.6
const POTEAU_PAS := 24.0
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

# Le monde par dalles : ce qui se voit n'existe qu'autour de la caméra. Le gros du travail
# (maillages, semis d'herbe) se fait dans des fils à part ; l'image, elle, ne s'arrête pas.
const CARRE := 25.0             # l'herbe fine et les feuilles se sèment par carrés de 25 m
const BATI_CHARGE := 300.0      # distances (m) où l'on fabrique, puis où l'on jette
const BATI_GARDE := 380.0
const BATI_VU := 260.0            # les murs d'une dalle ne sont plus dessinés au-delà (la brume les cache avant)
const DETAILS_VUS := 110.0       # les menus détails de façade (par quart de dalle) aussi
const INTERIEUR_VU := 70.0       # l'intérieur des maisons (par quart de dalle) n'est dessiné qu'en deçà
const SOL_CHARGE := 160.0
const SOL_GARDE := 230.0
const PRAIRIE_CHARGE := 170.0
const PRAIRIE_GARDE := 230.0
const CARRE_CHARGE := 72.0
const CARRE_GARDE := 104.0
var _noeud_dalles: Node3D
var _bati: Dictionary = {}       # dalle -> ses maisons, lampes et ouvrants (null : en fabrication)
var _sols: Dictionary = {}       # dalle -> {loin, pres, detail} : le sol vu de loin et de près
var _prairies: Dictionary = {}   # dalle -> l'herbe haute (null : en fabrication)
var _carres: Dictionary = {}     # carré -> herbe fine et feuilles (null : en fabrication)
var _bois: Dictionary = {}       # dalle -> les arbres de la campagne (null : elle n'en a pas)
var _arbres_pres: Array[ArrayMesh] = []   # modèles d'arbre vus de près, de loin, et buissons
var _arbres_loin: Array[ArrayMesh] = []
var _buissons: Array[ArrayMesh] = []
const BOIS_CHARGE := 290.0
const BOIS_GARDE := 360.0
const BOIS_PRES := 95.0          # en deçà, l'arbre a toutes ses branches
var _taches: Dictionary = {}     # clé -> [numéro de tâche, genre, où]
var _faits: Dictionary = {}      # clé -> ce que le fil a fabriqué
var _verrou := Mutex.new()
var _a_poser: Array[Callable] = []   # ce qu'il reste à mettre en scène, un peu à chaque image
var _foyer := Vector3.INF
var _chrono_dalles := 0.0
var _portee_herbe := 40.0
var _touffe_fine: ArrayMesh
var _touffe_large: ArrayMesh
var _feuille: ArrayMesh
var _vitres_cassees := false
var pire_pose_ms := 0.0          # la plus longue mise en scène en une image (pour les mesures)
var pire_suivi_ms := 0.0         # le plus long relevé des dalles en une image
var _survol: PackedFloat64Array  # pour les mesures : --survol=x0,x1,vitesse fait courir la caméra sur la route
var _chrono_survol := 0.0
var _torche: SpotLight3D
var _lumiere_forcee := ""    # "" : la lumière suit l'heure du monde
var _etat_lumiere := ""      # ce qui est affiché, pour ne rien refaire quand rien ne change
var _chrono_lumiere := 0.0
var _heure_forcee := -1.0
var _pluie: GPUParticles3D
var _pluie_forcee := false   # pour les captures (--pluie)
var _feux: Dictionary = {}    # id de feu -> son noeud
var _temps_feu := 0.0
var _camera_fixe: Camera3D
var _pieces: Dictionary = {}  # id d'ouverture -> ses pièces mobiles (battant, vitre, planches)
var _choix_qualite := 0      # 0 = automatique, sinon 1 à 3 imposé par le joueur
var _cout_ms := 0.0          # coût moyen d'une image (processeur + carte graphique)
var _lent := 0.0             # secondes passées au-dessus du budget
var _rapide := 0.0           # secondes passées largement en dessous
var _echelle := 1.0          # dernier recours en automatique : calculer moins de points
var _deja_charge := false
var _distance := 2500.0      # distance de vue choisie dans les paramètres
var _reglages: Node          # le menu des paramètres, quand il existe


# --- Ce qui compte pour la partie : les obstacles ajoutés, identiques chez tous ---

## Mobilier de la place : [nom, x, z, taille du volume qu'on ne traverse pas].
const PLACE_MOBILIER := [
	["fontaine", 117.0, -7.0, Vector3(3.2, 1.0, 3.2)],
	["monument", 108.5, -14.0, Vector3(1.5, 3.2, 1.5)],
	["banc", 112.0, 1.6, Vector3(1.8, 0.9, 0.5)],
	["banc", 122.0, 1.6, Vector3(1.8, 0.9, 0.5)],
]

## Volumes qu'on ne traverse pas, ajoutés par l'habillage : [taille, centre].
static func solides() -> Array:
	var out := []
	for x in _poteaux_x():
		out.append([Vector3(0.3, 4.0, 0.3), Vector3(x, 2.0, POTEAU_Z)])
	for a: Array in arbres():
		var d: float = a[2] * 0.07
		out.append([Vector3(d, 4.0, d), Vector3(a[0], 2.0, a[1])])
	for m: Array in mobilier():
		var t: Vector3 = m[3]
		out.append([t, Vector3(m[1], t.y / 2.0, m[2])])
	for l: Array in reverberes():
		out.append([Vector3(0.2, 4.0, 0.2), (l[0] as Vector3) + Vector3(0, 2.0, 0)])
	return out


static var _mobilier: Array = []


## Le mobilier des places : celui du village, puis, sur la place de chaque ville, un monument,
## une fontaine et deux bancs. Même format que PLACE_MOBILIER.
static func mobilier() -> Array:
	if _mobilier.is_empty():
		var out: Array = PLACE_MOBILIER.duplicate()
		var places := Layout.places()
		for k in range(1, places.size()):
			var p: Rect2 = places[k]
			var xm := p.get_center().x
			out.append(["monument", xm - 12.0, p.position.y + 9.0, Vector3(1.5, 3.2, 1.5)])
			out.append(["fontaine", xm + 13.0, p.position.y + 11.0, Vector3(3.2, 1.0, 3.2)])
			out.append(["banc", xm - 8.0, p.position.y + 1.4, Vector3(1.8, 0.9, 0.5)])
			out.append(["banc", xm + 8.0, p.position.y + 1.4, Vector3(1.8, 0.9, 0.5)])
		_mobilier = out
	return _mobilier


static var _reverberes: Array = []


## Les réverbères des villes (éteints) : [pied, cap]. Un tous les quarante mètres de rue, au bord
## du trottoir, un côté puis l'autre ; aucun dans un carrefour ni contre une épave.
static func reverberes() -> Array:
	if _reverberes.is_empty():
		var out := []
		for v: Array in Layout.VILLES:
			var rues: Array = Layout._rues_ville(v)
			rues.append([3.0, Layout.HAMEAUX[v[0]][0], Layout.HAMEAUX[v[0]][1]])   # la grande rue
			for rue: Array in rues:
				var a: Vector2 = rue[1]
				var b: Vector2 = rue[2]
				var le_long := (b - a).normalized()
				var cote := 1.0
				var u := 18.0
				while u < (b - a).length() - 6.0:
					var p := a + le_long * u + le_long.orthogonal() * cote * (float(rue[0]) + 0.35)
					u += 40.0
					if absf(Layout.ecart_rue(p.x, p.y)) < 3.2 or Layout.sous_epave(p.x, p.y) or Layout.distance_murs(p.x, p.y) < 0.4:
						continue
					# Le bras se tend vers la chaussée.
					var vers := -le_long.orthogonal() * cote
					out.append([Vector3(p.x, 0, p.y), atan2(-vers.x, -vers.y)])
					cote = -cote
		_reverberes = out
	return _reverberes


static var _liste_arbres: Array = []


## Grands arbres : [x, z, hauteur, graine, essence]. Derrière les pavillons, sur la place
## (les platanes) et autour du village, jamais sur une rue ni contre un mur.
static func arbres() -> Array:
	if _liste_arbres.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = 2024
		for p: Array in [[-18.0, 21.0], [-6.0, 23.0], [8.0, 20.5], [19.0, 22.0], [-17.0, -22.0], [5.0, -21.0], [20.0, -23.0]]:
			_liste_arbres.append([p[0], p[1], r.randf_range(10.0, 14.5), r.randi() % 1000, "chene" if r.randf() < 0.6 else "frene"])
		for p: Array in [[106.5, 1.0], [116.5, 1.6], [127.0, 1.0], [127.0, -16.0], [106.0, -5.5]]:
			_liste_arbres.append([p[0], p[1], r.randf_range(9.0, 11.0), r.randi() % 1000, "frene"])
		var zone := Layout.ZONE.grow(14.0)
		var essais := 0
		while _liste_arbres.size() < 34 and essais < 400:
			essais += 1
			var x := r.randf_range(zone.position.x, zone.end.x)
			var z := r.randf_range(zone.position.y, zone.end.y)
			if absf(Layout.ecart_rue(x, z)) < 7.0 or Layout.distance_murs(x, z) < 6.0 or Layout.PLACE.grow(3.0).has_point(Vector2(x, z)):
				continue
			if Vector2(x, z).length() < 30.0:
				continue
			_liste_arbres.append([x, z, r.randf_range(10.0, 14.5), r.randi() % 1000, "chene" if r.randf() < 0.6 else "frene"])
		# Dans les hameaux : un arbre au fond d'un jardin sur deux.
		for b: Dictionary in Layout.batiments():
			if int(b["index"]) < 21 or int(b["index"]) % 2 == 0:
				continue
			var fond: Vector3 = Layout.repere_bat(b["index"]) * Vector3(r.randf_range(-3.0, 3.0), 0, -float(b["d"]) / 2.0 - r.randf_range(5.0, 9.0))
			if absf(Layout.ecart_rue(fond.x, fond.z)) < 7.0 or Layout.distance_murs(fond.x, fond.z) < 4.0:
				continue
			_liste_arbres.append([fond.x, fond.z, r.randf_range(9.0, 13.5), r.randi() % 1000, "chene" if r.randf() < 0.5 else "frene"])
	return _liste_arbres


## Les poteaux bordent la route jusqu'à l'entrée du bourg.
static func _poteaux_x() -> Array[float]:
	var out: Array[float] = []
	var x := -186.0
	while x < 58.0:
		out.append(x)
		x += POTEAU_PAS
	return out


# --- Relief et nature du sol ---

## Plat là où l'on joue ; au-delà, la vallée remonte au nord et au sud vers des pentes boisées.
static func hauteur(x: float, z: float) -> float:
	var az := absf(z)
	var ax := maxf(absf(x) - (Layout.LONG - BORD), 0.0)   # la vallée est longue : seuls ses bouts remontent
	var dehors := maxf(maxf(ax, az) - (BORD + 2.0), 0.0)
	if dehors <= 0.0:
		return 0.0
	var h := pow(maxf(az - (BORD + 2.0), 0.0), 1.36) * 0.028
	h += Terrain.bruit(x, z, 0.02) * 1.5 * smoothstep(0.0, 40.0, dehors)
	h += (Terrain.bruit(x, z, 0.0032) * 22.0 + Terrain.bruit(x + 300.0, z, 0.0011) * 30.0) * smoothstep(90.0, 400.0, az)
	h += pow(maxf(ax - (BORD + 90.0), 0.0), 1.2) * 0.012 * smoothstep(0.0, 60.0, az)
	return h * smoothstep(0.0, 14.0, dehors)


## Vrai dans le village : là où le sol est détaillé et où l'herbe est fine.
static func detaille(x: float, z: float) -> bool:
	return absf(x) < Layout.LONG and absf(z) < BORD


static func ecart_rue(x: float, z: float) -> float:
	return Layout.ecart_rue(x, z)


## Masques du sol : r = chaussée, g = terre battue, b = humidité (flaques), a = écart à la rue.
static func masques(x: float, z: float) -> Color:
	var e := ecart_rue(x, z)
	var ae := absf(e)
	var route := 1.0 - smoothstep(ROUTE - 0.15, ROUTE + 0.15, ae + Terrain.bruit(x, z, 0.9) * 0.12)
	var terre := (1.0 - smoothstep(ROUTE + 0.2, ROUTE + 1.5, ae + Terrain.bruit(x, z, 0.5) * 0.35)) * 0.8
	# Sol piétiné au pied des murs, allée des pavillons, et la place, en terre stabilisée.
	var seuil := (1.0 - smoothstep(0.3, 1.3, Layout.distance_murs(x, z) + Terrain.bruit(x, z, 0.7) * 0.3)) * 0.9
	terre = maxf(terre, seuil)
	if absf(x) < 17.0 and absf(z) < 7.0:
		var cx := clampf(roundf(x / 12.0) * 12.0, -12.0, 12.0)
		terre = maxf(terre, 1.0 - smoothstep(0.6, 1.4, absf(x - cx) + Terrain.bruit(x, z, 0.8) * 0.3))
	var p := Vector2(x, z)
	var hors_place := 99.0
	for place: Rect2 in Layout.places():
		if absf(p.x - place.get_center().x) < 80.0:
			hors_place = minf(hors_place, Vector2(maxf(maxf(place.position.x - p.x, p.x - place.end.x), 0.0), maxf(maxf(place.position.y - p.y, p.y - place.end.y), 0.0)).length())
	terre = maxf(terre, (1.0 - smoothstep(0.0, 1.6, hors_place + Terrain.bruit(x, z, 0.6) * 0.4)) * 0.85)
	var creux := smoothstep(0.42, 0.62, -Terrain.bruit(x + 40.0, z, 0.16) * 0.5 - Terrain.bruit(x, z + 9.0, 0.45) * 0.5)
	var humide := creux * maxf(route * 0.9, terre)
	return Color(route, terre * (1.0 - route), humide, clampf(e / 8.0 + 0.5, 0.0, 1.0))


static func _dans_maison(x: float, z: float, marge: float) -> bool:
	return not Layout.batiment_ici(x, z, marge).is_empty()


static func _sous_voiture(x: float, z: float) -> bool:
	return Layout.sous_epave(x, z)


# --- Construction ---

func _ready() -> void:
	name = "Habillage"
	Matieres.regler("sol_y", 0.0)
	ambiance = Ambiance.new()
	add_child(ambiance)
	_veg = Vegetation.new()
	_noeud_dalles = Node3D.new()
	_noeud_dalles.name = "Dalles"
	add_child(_noeud_dalles)
	_touffe_fine = _veg._touffe(11, 0.006, 0.11)
	_touffe_large = _veg._touffe(8, 0.013, 0.2)
	_feuille = _veg._feuille()
	_vitres_cassees = OS.get_cmdline_user_args().has("--vitres-cassees")
	Net.opening_changed.connect(_suivre_ouverture.bind(true))
	Net.opening_moving.connect(_manoeuvrer)
	_sol()
	_place()
	_voitures()
	_poteaux()
	_arbres()
	_foret()
	_voile()
	_pluie_et_feux()
	_charger_reglages()
	_camera_de_prise()
	_diffuser()


## Le sol. Autour de la vallée, les pentes : un seul maillage, large. Dans la vallée, une
## dalle de 100 m à la fois : grossière vue de loin, fine (et fabriquée à la demande) de près.
func _sol() -> void:
	var debut := Time.get_ticks_msec()
	var pas := 25.0
	var x_min := -Layout.LONG - 500.0
	var z_min := -BORD - 400.0
	var nx := int(-2.0 * x_min / pas) + 1
	var nz := int(-2.0 * z_min / pas) + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	verts.resize(nx * nz)
	norms.resize(nx * nz)
	cols.resize(nx * nz)
	for j in nz:
		for i in nx:
			var x := x_min + pas * float(i)
			var z := z_min + pas * float(j)
			verts[j * nx + i] = Vector3(x, hauteur(x, z), z)
			var d := 0.5
			norms[j * nx + i] = Vector3.UP if absf(x) < Layout.LONG and absf(z) < BORD else Vector3(hauteur(x - d, z) - hauteur(x + d, z), 2.0 * d, hauteur(x, z - d) - hauteur(x, z + d)).normalized()
			cols[j * nx + i] = Color(0, 0, 0, 1)
	for j in nz - 1:
		for i in nx - 1:
			var x0 := x_min + pas * float(i)
			var z0 := z_min + pas * float(j)
			if x0 >= -Layout.LONG and x0 + pas <= Layout.LONG and z0 >= -BORD and z0 + pas <= BORD:
				continue   # la vallée : ce sont les dalles qui la couvrent
			var a := j * nx + i
			idx.append(a); idx.append(a + 1); idx.append(a + nx)
			idx.append(a + 1); idx.append(a + nx + 1); idx.append(a + nx)
	add_child(_noeud_sol("Pentes", [verts, norms, cols, idx]))
	# Un fond sous la vallée : si deux dalles ne se rejoignent pas au pixel près, on ne voit pas le vide.
	var fond := _noeud_sol("Fond", _grille_sol(Rect2(-Layout.LONG, -BORD, Layout.LONG * 2.0, BORD * 2.0), 1, false))
	fond.position.y = -0.08
	add_child(fond)
	for dalle: Vector2i in Layout.dalles():
		var detail := _dalle_detaillee(dalle)
		var loin := _noeud_sol("Loin_%d_%d" % [dalle.x, dalle.y], _grille_sol(Layout.rect_dalle(dalle), 2, false))
		_noeud_dalles.add_child(loin)
		_sols[dalle] = {"loin": loin, "pres": null, "detail": detail}
	print("Sol : %d dalles en %.1f s." % [_sols.size(), (Time.get_ticks_msec() - debut) / 1000.0])


## Vrai si la dalle porte une route ou des murs : son sol mérite un maillage fin.
static func _dalle_detaillee(dalle: Vector2i) -> bool:
	var r := Layout.rect_dalle(dalle)
	for voisine: Vector2i in Layout.dalles_baties():
		if absi(voisine.x - dalle.x) <= 1 and absi(voisine.y - dalle.y) <= 1:
			for index: int in Layout.batiments_dalle(voisine):
				var c: Vector3 = Layout.batiments()[index]["c"]
				if r.grow(14.0).has_point(Vector2(c.x, c.z)):
					return true
	for j in 9:
		for i in 9:
			if absf(Layout.ecart_rue(r.position.x + r.size.x * float(i) / 8.0, r.position.y + r.size.y * float(j) / 8.0)) < 15.0:
				return true
	return false


## (fil de travail) Un carré de sol plat, en n x n cases : [sommets, normales, couleurs, indices].
static func _grille_sol(r: Rect2, n: int, masque: bool) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var m := n + 1
	verts.resize(m * m)
	norms.resize(m * m)
	cols.resize(m * m)
	for j in m:
		for i in m:
			var x := r.position.x + r.size.x * float(i) / float(n)
			var z := r.position.y + r.size.y * float(j) / float(n)
			verts[j * m + i] = Vector3(x, 0.0, z)
			norms[j * m + i] = Vector3.UP
			cols[j * m + i] = masques(x, z) if masque else Color(0, 0, 0, 1)
	for j in n:
		for i in n:
			var a := j * m + i
			idx.append(a); idx.append(a + 1); idx.append(a + m)
			idx.append(a + 1); idx.append(a + m + 1); idx.append(a + m)
	return [verts, norms, cols, idx]


func _noeud_sol(nom: String, t: Array) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = t[0]
	arrays[Mesh.ARRAY_NORMAL] = t[1]
	arrays[Mesh.ARRAY_COLOR] = t[2]
	arrays[Mesh.ARRAY_INDEX] = t[3]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Matieres.get_mat("sol_jeu"))
	var mi := MeshInstance3D.new()
	mi.name = nom
	mi.mesh = mesh
	return mi


# --- Le monde par dalles ---

## Lance un travail dans un fil à part. Son résultat sera ramassé par "_recolter".
func _lancer(cle: String, genre: String, ou: Vector2i, travail: Callable) -> void:
	var tache := WorkerThreadPool.add_task(func() -> void:
		var r: Variant = travail.call()
		_verrou.lock()
		_faits[cle] = r
		_verrou.unlock())
	_taches[cle] = [tache, genre, ou]


## Ramasse les travaux finis ("tous" : attend ceux qui ne le sont pas encore).
func _recolter(tous := false) -> void:
	for cle: String in _taches.keys():
		var t: Array = _taches[cle]
		if not tous and not WorkerThreadPool.is_task_completed(t[0]):
			continue
		WorkerThreadPool.wait_for_task_completion(t[0])
		_taches.erase(cle)
		_verrou.lock()
		var r: Variant = _faits[cle]
		_faits.erase(cle)
		_verrou.unlock()
		var ou: Vector2i = t[2]
		match t[1]:
			"bati":
				_finir_bati(ou, r)
			"sol":
				_a_poser.append(_finir_sol.bind(ou, r))
			"prairie":
				_a_poser.append(func() -> void:
					if _prairies.has(ou) and _prairies[ou] == null:
						_prairies[ou] = _semis(r, "Prairie_%d_%d" % [ou.x, ou.y]))
			"carre":
				_a_poser.append(func() -> void:
					if _carres.has(ou) and _carres[ou] == null:
						_carres[ou] = _semis(r, "Carre_%d_%d" % [ou.x, ou.y]))


func _exit_tree() -> void:
	# Aucun fil ne doit survivre au décor.
	for cle: String in _taches:
		WorkerThreadPool.wait_for_task_completion(_taches[cle][0])
	_taches.clear()


## Fabrique ce qui entre à portée de la caméra, jette ce qui en sort. Au lancement, ou quand la
## caméra saute d'un coup au loin, on attend que les alentours soient prêts avant de montrer l'image.
func _diffuser() -> void:
	var cam := get_viewport().get_camera_3d()
	var ici := Layout.player_spawn(Net.my_id())
	if _camera_fixe != null:
		ici = _camera_fixe.position
	elif cam != null:
		ici = cam.global_position
	var saut := _foyer == Vector3.INF or ici.distance_to(_foyer) > 60.0
	_foyer = ici
	_recolter()
	if saut:
		# D'abord l'essentiel, tout de suite ; le reste suivra pendant qu'on joue.
		_vouloir(ici, 0.55, 999)
		_recolter(true)
		while not _a_poser.is_empty():
			(_a_poser.pop_front() as Callable).call()
	_vouloir(ici, 1.0, maxi(2, OS.get_processor_count() - 2))
	if _camera_fixe != null and _survol.size() < 3 and not _taches.is_empty():
		# Pour une capture, pas question d'attendre : tout doit être là sur la première image.
		_vouloir(ici, 1.0, 999)
		_recolter(true)
		while not _a_poser.is_empty():
			(_a_poser.pop_front() as Callable).call()


var _suivis: Dictionary = {}   # dalles dont le sol fin est demandé ou posé


func _vouloir(ici: Vector3, part: float, fils: int) -> void:
	var demandes: Array = []   # [distance, clé, genre, où]
	for dalle: Vector2i in Layout.dalles_baties():
		var d := Layout.distance_dalle(dalle, ici)
		if _bati.has(dalle):
			if d > BATI_GARDE:
				_jeter_bati(dalle)
		elif d < BATI_CHARGE * maxf(part, 0.75):
			demandes.append([d * 0.4, "b%d_%d" % [dalle.x, dalle.y], "bati", dalle])
	# Des centaines de dalles : on ne regarde que celles d'alentour et celles qui ont du détail.
	var a_voir := Layout.dalles_autour([ici], PRAIRIE_GARDE + 10.0)
	for dalle: Vector2i in _prairies:
		a_voir[dalle] = true
	for dalle: Vector2i in _suivis:
		a_voir[dalle] = true
	_suivis = {}
	for dalle: Vector2i in a_voir:
		var d := Layout.distance_dalle(dalle, ici)
		var sol: Dictionary = _sols[dalle]
		if sol.has("demande"):
			_suivis[dalle] = true
		if sol["detail"]:
			if sol.has("demande"):
				if d > SOL_GARDE:
					sol.erase("demande")
					if sol["pres"] != null:
						(sol["pres"] as Node).queue_free()
						sol["pres"] = null
					(sol["loin"] as Node3D).visible = true
			elif d < SOL_CHARGE * part:
				demandes.append([d, "s%d_%d" % [dalle.x, dalle.y], "sol", dalle])
		if _prairies.has(dalle):
			if d > PRAIRIE_GARDE:
				if _prairies[dalle] != null:
					(_prairies[dalle] as Node).queue_free()
				_prairies.erase(dalle)
		elif d < PRAIRIE_CHARGE * part:
			demandes.append([d + 20.0, "p%d_%d" % [dalle.x, dalle.y], "prairie", dalle])
	# Les bois et les haies : quelques centaines de repères à poser, sans attendre un fil.
	for dalle: Vector2i in _bois.keys():
		if Layout.distance_dalle(dalle, ici) > BOIS_GARDE:
			if _bois[dalle] != null:
				(_bois[dalle] as Node).queue_free()
			_bois.erase(dalle)
	var poses := 0
	for dalle: Vector2i in Layout.dalles_autour([ici], BOIS_CHARGE):
		if not _bois.has(dalle) and Layout.distance_dalle(dalle, ici) < BOIS_CHARGE and (poses < 1 or fils >= 999):
			_bois[dalle] = _poser_bois(dalle)
			poses += 1
	for carre: Vector2i in _carres.keys():
		if _distance_carre(carre, ici) > CARRE_GARDE:
			if _carres[carre] != null:
				(_carres[carre] as Node).queue_free()
			_carres.erase(carre)
	var portee := CARRE_CHARGE * part
	for cx in range(floori((ici.x - portee) / CARRE), floori((ici.x + portee) / CARRE) + 1):
		for cz in range(floori((ici.z - portee) / CARRE), floori((ici.z + portee) / CARRE) + 1):
			var carre := Vector2i(cx, cz)
			if _carres.has(carre) or absf((float(cx) + 0.5) * CARRE) > Layout.LONG or absf((float(cz) + 0.5) * CARRE) > BORD:
				continue
			var d := _distance_carre(carre, ici)
			if d < portee:
				demandes.append([d, "c%d_%d" % [cx, cz], "carre", carre])
	demandes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for dem: Array in demandes:
		if _taches.size() >= fils:
			break
		if _taches.has(dem[1]):
			continue
		var ou: Vector2i = dem[3]
		match dem[2]:
			"bati":
				_bati[ou] = null
				_lancer(dem[1], "bati", ou, _tache_bati.bind(Layout.batiments_dalle(ou)))
			"sol":
				_sols[ou]["demande"] = true
				_suivis[ou] = true
				_lancer(dem[1], "sol", ou, _grille_sol.bind(Layout.rect_dalle(ou), 128, true))
			"prairie":
				_prairies[ou] = null
				_lancer(dem[1], "prairie", ou, _tache_prairie.bind(ou))
			"carre":
				_carres[ou] = null
				_lancer(dem[1], "carre", ou, _tache_carre.bind(ou))


static func _distance_carre(carre: Vector2i, p: Vector3) -> float:
	var x0 := float(carre.x) * CARRE
	var z0 := float(carre.y) * CARRE
	return Vector2(maxf(maxf(x0 - p.x, p.x - x0 - CARRE), 0.0), maxf(maxf(z0 - p.z, p.z - z0 - CARRE), 0.0)).length()


func _finir_sol(dalle: Vector2i, t: Array) -> void:
	var sol: Dictionary = _sols[dalle]
	if not sol.has("demande") or sol["pres"] != null:
		return   # on s'est éloigné entre-temps
	var pres := _noeud_sol("Pres_%d_%d" % [dalle.x, dalle.y], t)
	_noeud_dalles.add_child(pres)
	sol["pres"] = pres
	(sol["loin"] as Node3D).visible = false


## (fil de travail) Les maisons d'une dalle, fondues en un seul chantier, et leurs ouvrants.
static func _tache_bati(indices: Array) -> Dictionary:
	var g := Geo.new(5)
	var maison := MaisonJeu.new()
	var ouvrants := []
	for index: int in indices:
		# L'intérieur est rangé par quart de dalle (50 m) : on ne le dessine que près de la caméra.
		var c: Vector3 = Layout.batiments()[index]["c"]
		var quart := (1 if fposmod(c.x, Layout.DALLE) >= Layout.DALLE / 2.0 else 0) + (2 if fposmod(c.z, Layout.DALLE) >= Layout.DALLE / 2.0 else 0)
		maison.construire(g, index, "int%d:" % quart, "det%d:" % quart)
		for o: Dictionary in Layout.ouvertures(index):
			ouvrants.append(_pieces_ouverture(index, o))
	return {"geo": g, "lampes": maison.lampes, "ouvrants": ouvrants, "indices": indices}


func _finir_bati(dalle: Vector2i, r: Dictionary) -> void:
	if not _bati.has(dalle):
		return
	var racine := Node3D.new()
	racine.name = "Bati_%d_%d" % [dalle.x, dalle.y]
	racine.set_meta("indices", r["indices"])
	racine.set_meta("lampes", [])
	_noeud_dalles.add_child(racine)
	_bati[dalle] = racine
	# Une matière à la fois : un gros maillage de plus par image, pas davantage.
	var g: Geo = r["geo"]
	for mat: String in g._surfaces:
		_a_poser.append(func() -> void:
			if not is_instance_valid(racine) or (g._surfaces[mat]["v"] as PackedVector3Array).is_empty():
				return
			var mi := MeshInstance3D.new()
			mi.name = mat
			mi.mesh = g.maillage(mat)
			if mat.begins_with("int"):
				mi.visibility_range_end = INTERIEUR_VU
				mi.visibility_range_end_margin = 6.0
			elif mat.begins_with("det"):
				# Dans la brume, ces détails ne se voient plus ; leur ombre ne se remarque pas.
				mi.visibility_range_end = DETAILS_VUS
				mi.visibility_range_end_margin = 8.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				# Les murs et les toits : la brume les a avalés bien avant cette distance.
				mi.visibility_range_end = BATI_VU
				mi.visibility_range_end_margin = 10.0
			racine.add_child(mi))
	_a_poser.append(func() -> void:
		if not is_instance_valid(racine):
			return
		_enseignes(racine, r["indices"])
		for p: Vector3 in r["lampes"]:
			var l := OmniLight3D.new()
			l.position = p
			l.light_color = Color(1.0, 0.66, 0.36)
			l.light_energy = 2.6
			l.omni_range = 9.0
			l.omni_attenuation = 1.3
			l.shadow_bias = 0.06
			l.light_volumetric_fog_energy = 0.6
			l.shadow_enabled = ambiance.qualite() >= 3
			# De loin, une lampe ne coûte plus rien.
			l.distance_fade_enabled = true
			l.distance_fade_begin = 45.0
			l.distance_fade_length = 12.0
			racine.add_child(l)
			_lampes.append(l)
			(racine.get_meta("lampes") as Array).append(l))
	for p: Dictionary in r["ouvrants"]:
		_a_poser.append(func() -> void:
			if is_instance_valid(racine):
				_poser_ouverture(racine, p))


func _jeter_bati(dalle: Vector2i) -> void:
	var racine: Node3D = _bati[dalle]
	_bati.erase(dalle)
	if racine == null:
		return
	for l: OmniLight3D in racine.get_meta("lampes"):
		_lampes.erase(l)
	for index: int in racine.get_meta("indices"):
		for o: Dictionary in Layout.ouvertures(index):
			var id := int(o["id"])
			if _pieces.has(id):
				var piece: Dictionary = _pieces[id]
				if piece.has("tween") and (piece["tween"] as Tween).is_valid():
					(piece["tween"] as Tween).kill()
				_pieces.erase(id)
	racine.queue_free()


## Met en scène un semis sorti d'un fil : [[maillage, centre, tampon, portée, fine], ...].
func _semis(lots: Array, nom: String) -> Node3D:
	var groupe := Node3D.new()
	groupe.name = nom
	for lot: Array in lots:
		var tampon: PackedFloat32Array = lot[2]
		if tampon.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = [_touffe_fine, _touffe_large, _feuille][int(lot[0])]
		mm.instance_count = tampon.size() / 16
		mm.buffer = tampon
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.position = lot[1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = minf(_portee_herbe, _distance) if int(lot[0]) == 0 else float(lot[3])
		mmi.visibility_range_end_margin = 4.0
		mmi.set_meta("fine", int(lot[0]) == 0)
		groupe.add_child(mmi)
	_noeud_dalles.add_child(groupe)
	return groupe


## Ajoute une touffe (ou une feuille) au tampon d'un semis : sa place autour du centre du lot,
## puis sa couleur.
static func _planter(tampon: PackedFloat32Array, b: Basis, o: Vector3, c: Color) -> void:
	tampon.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, c.r, c.g, c.b, c.a]))


## La place : sa fontaine, son monument aux morts, ses bancs.
func _place() -> void:
	# Un groupe par place : celles des villes lointaines ne sont pas dessinées.
	var par_place := {}
	for m: Array in mobilier():
		var cle := roundi(float(m[1]) / 400.0)
		if not par_place.has(cle):
			par_place[cle] = Geo.new(77 + cle)
		var g: Geo = par_place[cle]
		var c := Vector3(m[1], 0, m[2])
		match m[0]:
			"fontaine":
				# Un bassin rond de pierre, une colonne et sa vasque. L'eau ne coule plus.
				var n := 16
				for i in n:
					var a := TAU * float(i) / float(n)
					g.boite(Vector3(0.62, 0.75, 0.3), Transform3D(Basis(Vector3.UP, -a), c + Vector3(cos(a + PI / 2.0) * 1.45, 0.375, sin(a + PI / 2.0) * 1.45)), "pierre", Color(1.2, 1.2, 1.15), 0.03)
				g.cylindre(c + Vector3(0, 0.0, 0), c + Vector3(0, 0.5, 0), 1.35, 16, "verre_sale", Color(0.25, 0.32, 0.3))
				g.cylindre(c, c + Vector3(0, 1.7, 0), 0.22, 10, "pierre", Color(1.2, 1.2, 1.15))
				g.cylindre(c + Vector3(0, 1.7, 0), c + Vector3(0, 1.85, 0), 0.6, 12, "pierre", Color(1.1, 1.1, 1.05))
			"monument":
				g.boite(Vector3(1.5, 0.35, 1.5), Transform3D(Basis.IDENTITY, c + Vector3(0, 0.175, 0)), "pierre", Color(1.25, 1.25, 1.2), 0.03)
				g.boite(Vector3(1.0, 0.9, 1.0), Transform3D(Basis.IDENTITY, c + Vector3(0, 0.8, 0)), "beton", Color(1.3, 1.3, 1.25), 0.03)
				g.tube(PackedVector3Array([c + Vector3(0, 1.25, 0), c + Vector3(0, 3.2, 0)]), PackedFloat32Array([0.42, 0.2]), 4, "beton", Color(1.35, 1.35, 1.3))
			"banc":
				g.boite(Vector3(1.8, 0.06, 0.4), Transform3D(Basis.IDENTITY, c + Vector3(0, 0.45, 0.02)), "bois_gris", Color.WHITE, 0.01)
				g.boite(Vector3(1.8, 0.4, 0.05), Transform3D(Basis(Vector3.RIGHT, -0.15), c + Vector3(0, 0.72, -0.2)), "bois_gris", Color.WHITE, 0.01)
				for sx: float in [-0.8, 0.8]:
					g.boite(Vector3(0.06, 0.45, 0.4), Transform3D(Basis.IDENTITY, c + Vector3(sx, 0.225, 0)), "fer", Color.WHITE, 0.006)
	for cle: int in par_place:
		var groupe: Node3D = (par_place[cle] as Geo).poser(self, "Place%d" % cle)
		for mi: Node in groupe.find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).visibility_range_end = BATI_VU
	_poser_reverberes()


## Les réverbères : un seul modèle, posé par dalle.
func _poser_reverberes() -> void:
	var g := Geo.new(55)
	g.tube(PackedVector3Array([Vector3(0, -0.2, 0), Vector3(0, 2.6, 0), Vector3(0, 5.2, 0)]), PackedFloat32Array([0.085, 0.06, 0.05]), 8, "fer", Color(0.55, 0.6, 0.58))
	g.boite(Vector3(0.05, 0.05, 1.0), Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 5.2, -0.45)), "fer", Color(0.55, 0.6, 0.58), 0.008)
	g.boite(Vector3(0.24, 0.1, 0.5), Transform3D(Basis.IDENTITY, Vector3(0, 5.22, -1.0)), "fer", Color(0.5, 0.52, 0.5), 0.02)
	g.boite(Vector3(0.18, 0.03, 0.4), Transform3D(Basis.IDENTITY, Vector3(0, 5.155, -1.0)), "fer", Color(1.5, 1.5, 1.4), 0.004)
	var modele := g.maillage("fer")
	var paquets := {}
	for l: Array in reverberes():
		var pied: Vector3 = l[0]
		var dalle := Layout.dalle_de(pied.x, pied.z)
		if not paquets.has(dalle):
			paquets[dalle] = []
		paquets[dalle].append(Transform3D(Basis(Vector3.UP, l[1]), pied))
	for dalle: Vector2i in paquets:
		var mmi: MultiMeshInstance3D = _veg._multi(self, "Reverberes_%d_%d" % [dalle.x, dalle.y], modele, paquets[dalle], [], true)
		mmi.visibility_range_end = BATI_VU


## Les enseignes : le nom des commerces et de la mairie, peint au-dessus de la porte.
func _enseignes(racine: Node3D, indices: Array) -> void:
	for index: int in indices:
		var b: Dictionary = Layout.batiments()[index]
		if Layout.enseigne(b) == "":
			continue
		var texte := Label3D.new()
		texte.text = Layout.enseigne(b)
		texte.font_size = 64
		texte.pixel_size = 0.0045
		texte.modulate = Color(0.9, 0.86, 0.72)
		texte.outline_size = 0
		texte.shaded = true
		texte.transform = Layout.repere_bat(b["index"]) * Transform3D(Basis.IDENTITY, Vector3(0, 2.72, float(b["d"]) / 2.0 + Layout.WALL / 2.0 + 0.065))
		texte.visibility_range_end = 70.0
		racine.add_child(texte)


## Ce qui bouge dans les maisons : le battant de chaque porte, les vitres, les planches.
## Leur état vient de l'hôte (Net.openings) ; on le suit quand il change.
## (fil de travail) Ici, on prépare les pièces d'une ouverture ; "_poser_ouverture" les met en scène.
static func _pieces_ouverture(index: int, o: Dictionary) -> Dictionary:
	var id := int(o["id"])
	var r := RandomNumberGenerator.new()
	r.seed = 500 + id
	var repere := Layout.repere_mur(index, o["mur"])
	var larg: float = o["u1"] - o["u0"]
	var haut: float = o["v1"] - o["v0"]
	var out := {"id": id, "type": o["type"], "repere": repere, "u0": float(o["u0"])}
	if o["type"] == "porte":
		# Le battant remplit exactement le cadre : entre les deux montants, sous la traverse,
		# et dans l'épaisseur du mur.
		var g := Geo.new(id)
		var lb := larg - 0.106
		var teinte := Color(0.75, 0.82, 0.85) * r.randf_range(0.8, 1.15)
		for i in 5:
			var lp := lb / 5.0
			g.boite(Vector3(lp - 0.002, haut - 0.06, 0.04), Transform3D(Basis.IDENTITY, Vector3(lp * (float(i) + 0.5), (haut - 0.06) / 2.0 + 0.006, 0.0)), "bois_volet", teinte * r.randf_range(0.85, 1.15), 0.003)
		for v: float in [0.25, 1.0, 1.75]:
			g.boite(Vector3(lb, 0.11, 0.025), Transform3D(Basis.IDENTITY, Vector3(lb / 2.0, v, -0.03)), "bois_volet", teinte * 0.8, 0.004)
		g.boite(Vector3(0.13, 0.025, 0.05), Transform3D(Basis.IDENTITY, Vector3(lb - 0.1, 1.02, 0.045)), "fer", Color.WHITE, 0.006)
		g.boite(Vector3(0.13, 0.025, 0.05), Transform3D(Basis.IDENTITY, Vector3(lb - 0.1, 1.02, -0.06)), "fer", Color.WHITE, 0.006)
		out["battant"] = g
		# Trois planches clouées en travers, d'un montant à l'autre, visibles des deux côtés.
		var barres := []
		var milieu := repere * Vector3((float(o["u0"]) + float(o["u1"])) / 2.0, 0.0, 0.0)
		for i in Layout.PLANCHES_MAX:
			var gb := Geo.new(id * 10 + i)
			var y := 0.5 + 0.55 * float(i) + r.randf_range(-0.06, 0.06)
			for cote: float in [-1.0, 1.0]:
				var xf := Transform3D(repere.basis, milieu) * Transform3D(Basis(Vector3.BACK, r.randf_range(-0.12, 0.12)), Vector3(r.randf_range(-0.05, 0.05), y, cote * (Layout.WALL / 2.0 + 0.03)))
				gb.boite(Vector3(larg + r.randf_range(0.4, 0.6), r.randf_range(0.18, 0.24), 0.025), xf, "bois_gris", Color(1, 1, 1) * r.randf_range(0.75, 1.2), 0.004)
			barres.append(gb)
		out["planches"] = barres
		return out
	var centre := repere * Vector3((float(o["u0"]) + float(o["u1"])) / 2.0, (float(o["v0"]) + float(o["v1"])) / 2.0, 0.0)
	var gv := Geo.new(id)
	var plan := Transform3D(repere.basis, centre)
	var blanc := Color(0.62, 0.6, 0.55)
	gv.boite(Vector3(larg - 0.1, haut - 0.1, 0.006), plan, "verre", Color.WHITE, 0.0)
	# Les croisillons tiennent à la vitre : ils partent avec elle.
	var montants := 1 if larg < 1.5 else 3
	for k in montants:
		var x := larg * (float(k) + 1.0) / float(montants + 1) - larg / 2.0
		gv.boite(Vector3(0.05, haut - 0.1, 0.05), plan * Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), "peint", blanc, 0.006)
	gv.boite(Vector3(larg - 0.1, 0.03, 0.035), plan * Transform3D(Basis.IDENTITY, Vector3(0, haut * 0.17, 0)), "peint", blanc, 0.004)
	out["vitre"] = gv
	# Une fois cassée : des éclats restent accrochés au cadre, et un bout de croisillon pend.
	var ge := Geo.new(id + 7)
	var demi_l := larg / 2.0 - 0.055
	var demi_h := haut / 2.0 - 0.055
	var nb := int(larg * 5.0)
	for k in nb:
		var x := lerpf(-demi_l, demi_l, (float(k) + r.randf()) / float(nb))
		var lg := r.randf_range(0.06, 0.16)
		for bord: float in [-1.0, 1.0]:
			var pointe := r.randf_range(0.06, 0.28) * (1.0 if bord < 0.0 else 0.7)
			ge.plaque(PackedVector3Array([plan * Vector3(x - lg, bord * demi_h, 0), plan * Vector3(x + lg, bord * demi_h, 0), plan * Vector3(x + r.randf_range(-lg, lg), bord * (demi_h - pointe), 0)]), repere.basis.z, "verre_sale", Color(1.5, 1.65, 1.7))
	for k in int(haut * 4.0):
		var y := lerpf(-demi_h, demi_h, (float(k) + r.randf()) / float(int(haut * 4.0)))
		var lg := r.randf_range(0.05, 0.14)
		for bord: float in [-1.0, 1.0]:
			ge.plaque(PackedVector3Array([plan * Vector3(bord * demi_l, y - lg, 0), plan * Vector3(bord * demi_l, y + lg, 0), plan * Vector3(bord * (demi_l - r.randf_range(0.05, 0.2)), y + r.randf_range(-lg, lg), 0)]), repere.basis.z, "verre_sale", Color(1.5, 1.65, 1.7))
	ge.boite(Vector3(0.05, haut * 0.3, 0.05), plan * Transform3D(Basis(Vector3.BACK, 0.5), Vector3(-demi_l * 0.2, demi_h - haut * 0.13, 0.02)), "peint", blanc, 0.006)
	out["eclats"] = ge
	# Trois planches clouées de travers, par-dessus la fenêtre, côté rue.
	var planches := []
	for i in Layout.PLANCHES_MAX:
		var gp := Geo.new(id * 10 + i)
		var y := haut * (float(i) + 0.5) / float(Layout.PLANCHES_MAX) - haut / 2.0 + r.randf_range(-0.05, 0.05)
		var rot := Basis(Vector3.BACK, r.randf_range(-0.14, 0.14))
		var xf := Transform3D(repere.basis, centre) * Transform3D(rot, Vector3(r.randf_range(-0.06, 0.06), y, Layout.WALL / 2.0 + 0.03 + 0.012 * float(i % 2)))
		gp.boite(Vector3(larg + r.randf_range(0.35, 0.6), r.randf_range(0.2, 0.27), 0.025), xf, "bois_gris", Color(1, 1, 1) * r.randf_range(0.75, 1.2), 0.004)
		planches.append(gp)
	out["planches"] = planches
	return out


## Met en scène les pièces d'une ouverture. Les planches, elles, ne sont posées que le jour où
## quelqu'un en cloue : la plupart des ouvertures n'en ont jamais.
func _poser_ouverture(racine: Node3D, p: Dictionary) -> void:
	var id: int = p["id"]
	if p["type"] == "porte":
		# Le battant pivote autour de son gond, vers l'intérieur.
		var gond := Node3D.new()
		gond.transform = (p["repere"] as Transform3D) * Transform3D(Basis.IDENTITY, Vector3(float(p["u0"]) + 0.053, 0.0, -0.03))
		racine.add_child(gond)
		_portee((p["battant"] as Geo).poser(gond, "Battant"))
		_pieces[id] = {"type": "porte", "gond": gond, "planches": [], "chantiers": p["planches"], "racine": racine}
	else:
		var vitre := _portee((p["vitre"] as Geo).poser(racine, "Vitre%d" % id, false))
		var eclats := _portee((p["eclats"] as Geo).poser(racine, "Eclats%d" % id, false))
		_pieces[id] = {"type": "fenetre", "vitre": vitre, "eclats": eclats, "planches": [], "chantiers": p["planches"], "racine": racine}
	_suivre_ouverture(id, false)
	# Pour les captures : --vitres-cassees montre toutes les fenêtres cassées (à l'image seulement).
	if _vitres_cassees and p["type"] != "porte":
		(_pieces[id]["vitre"] as Node3D).visible = false
		(_pieces[id]["eclats"] as Node3D).visible = true


## Une porte qu'on ouvre ou ferme doucement : le battant tourne lentement.
func _manoeuvrer(id: int, vers_ouvert: bool, secondes: float) -> void:
	if not _pieces.has(id) or _pieces[id]["type"] != "porte":
		return
	var piece: Dictionary = _pieces[id]
	var gond: Node3D = piece["gond"]
	var base: Basis = piece.get("base", gond.transform.basis)
	piece["base"] = base
	if piece.has("tween") and (piece["tween"] as Tween).is_valid():
		(piece["tween"] as Tween).kill()
	var tween := create_tween()
	tween.tween_property(gond, "transform:basis", base * Basis.from_euler(Vector3(0.0, 1.47 if vers_ouvert else 0.0, 0.0)), secondes).set_trans(Tween.TRANS_SINE)
	piece["tween"] = tween


## Les petites pièces ne sont dessinées que de près.
func _portee(groupe: Node3D) -> Node3D:
	for enfant in groupe.get_children():
		if enfant is GeometryInstance3D:
			(enfant as GeometryInstance3D).visibility_range_end = 75.0
	return groupe


func _suivre_ouverture(id: int, anime: bool) -> void:
	if not _pieces.has(id) or not Net.openings.has(id):
		return
	var piece: Dictionary = _pieces[id]
	var state: Dictionary = Net.openings[id]
	if piece["type"] == "porte":
		var gond: Node3D = piece["gond"]
		var defoncee: bool = int(state["pv"]) <= 0
		# Fermée : dans le plan du mur. Ouverte : rabattue à l'intérieur. Défoncée : elle pend de travers.
		var cible := Vector3(0.0, 1.47 if state["ouverte"] else 0.0, 0.0)
		if defoncee:
			cible = Vector3(0.12, 1.2, -0.2)
		var base: Basis = piece.get("base", gond.transform.basis)
		piece["base"] = base
		var vers := base * Basis.from_euler(cible)
		if piece.has("tween") and (piece["tween"] as Tween).is_valid():
			(piece["tween"] as Tween).kill()
		if anime:
			var tween := create_tween()
			tween.tween_property(gond, "transform:basis", vers, 0.15).set_trans(Tween.TRANS_SINE)
			piece["tween"] = tween
		else:
			gond.transform.basis = vers
	else:
		(piece["vitre"] as Node3D).visible = state["vitre"]
		(piece["eclats"] as Node3D).visible = not state["vitre"]
	var clouees := mini(int(state.get("planches", 0)), Layout.PLANCHES_MAX)
	var planches: Array = piece["planches"]
	while planches.size() < clouees:
		var i := planches.size()
		planches.append(_portee((piece["chantiers"][i] as Geo).poser(piece["racine"], "Planche%d_%d" % [id, i])))
	for i in planches.size():
		(planches[i] as Node3D).visible = i < clouees


## Deux épaves de berlines sur la chaussée, dans le volume des voitures du jeu (4,2 x 1,4 x 1,8 m).
func _voitures() -> void:
	# Un maillage par dalle : celles des villes lointaines ne sont pas dessinées.
	var epaves := Layout.epaves()
	var par_dalle := {}
	for k in epaves.size():
		var dalle := Layout.dalle_de((epaves[k][0] as Vector3).x, (epaves[k][0] as Vector3).z)
		if not par_dalle.has(dalle):
			par_dalle[dalle] = Geo.new(9 + k)
		var cap: float = epaves[k][1]
		# Repère de l'épave : avant vers -z. Cap 0 : elle est posée le long de l'axe x.
		_voiture(par_dalle[dalle], Transform3D(Basis(Vector3.UP, PI / 2.0 + cap), epaves[k][0]), epaves[k][2])
	for dalle: Vector2i in par_dalle:
		var racine := Node3D.new()
		racine.name = "Epaves_%d_%d" % [dalle.x, dalle.y]
		add_child(racine)
		(par_dalle[dalle] as Geo).poser(racine, "Epaves")
		for mi: Node in racine.find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).visibility_range_end = BATI_VU


func _voiture(g: Geo, xf: Transform3D, teinte: Color) -> void:
	var larg := 1.66
	var profil := PackedVector2Array([
		Vector2(-2.04, 0.3), Vector2(-2.08, 0.56), Vector2(-2.0, 0.72), Vector2(-1.15, 0.82),
		Vector2(-0.5, 1.33), Vector2(0.8, 1.36), Vector2(1.5, 0.9), Vector2(2.02, 0.84),
		Vector2(2.08, 0.56), Vector2(2.03, 0.3),
	])
	g.extrusion(profil, larg, xf * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO), "carrosserie", teinte)
	var noir := Color(0.25, 0.27, 0.28)
	# Pare-brise et lunette arrière, posés sur les pans inclinés.
	for pan: Array in [[Vector3(0, 0.86, -1.1), Vector3(0, 1.31, -0.53)], [Vector3(0, 1.33, 0.83), Vector3(0, 0.93, 1.46)]]:
		var a: Vector3 = pan[0]
		var b: Vector3 = pan[1]
		var d := b - a
		g.boite(Vector3(larg - 0.2, 0.012, d.length() - 0.1), xf * Transform3D(Basis(Vector3.RIGHT, -atan2(d.y, d.z)), (a + b) / 2.0 + Vector3(0, 0.014, 0)), "verre_sale", noir, 0.004)
	for s: float in [-1.0, 1.0]:
		var vit := PackedVector2Array([Vector2(-0.98, 0.88), Vector2(-0.46, 1.28), Vector2(0.74, 1.3), Vector2(1.3, 0.92)])
		g.extrusion(vit, 0.012, xf * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(s * (larg / 2.0 + 0.004), 0, 0)), "verre_sale", noir)
		g.boite(Vector3(0.014, 0.42, 0.05), xf * Transform3D(Basis.IDENTITY, Vector3(s * (larg / 2.0 + 0.006), 1.1, 0.16)), "carrosserie", teinte, 0.004)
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
	var liste := arbres()
	# Ceux du village de départ ont chacun leur forme. Les autres (plus d'un millier, au fond des
	# jardins) partagent huit modèles, posés par dalle : hors de vue, ils ne coûtent rien.
	for i in mini(34, liste.size()):
		var a: Array = liste[i]
		var g := Geo.new(a[3])
		_veg._arbre(g, a[3], a[2], a[4], 5)
		var mi := MeshInstance3D.new()
		mi.mesh = g.maillage("ecorce")
		mi.position = Vector3(a[0], -0.15, a[1])
		groupe.add_child(mi)
	var modeles: Array[ArrayMesh] = []
	for k in 8:
		var g := Geo.new(140 + k)
		_veg._arbre(g, 170 + k, 1.0, "chene" if k < 4 else "frene", 4)
		modeles.append(g.maillage("ecorce"))
	var paquets := {}
	var r := RandomNumberGenerator.new()
	for i in range(34, liste.size()):
		var a: Array = liste[i]
		r.seed = int(a[3]) + i
		var cle := Vector3i(floori(float(a[0]) / Layout.DALLE), floori(float(a[1]) / Layout.DALLE), (int(a[3]) % 4) + (0 if a[4] == "chene" else 4))
		if not paquets.has(cle):
			paquets[cle] = []
		var h: float = a[2]
		paquets[cle].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(h, h, h)), Vector3(a[0], -0.15, a[1])))
	for cle: Vector3i in paquets:
		var mmi: MultiMeshInstance3D = _veg._multi(groupe, "Jardin%d_%d_%d" % [cle.z, cle.x, cle.y], modeles[cle.z], paquets[cle], [], true)
		mmi.visibility_range_end = BATI_VU


## Les modèles partagés par tous les arbres de la campagne.
func _modeles_campagne() -> void:
	for k in 4:
		var g := Geo.new(240 + k)
		_veg._arbre(g, 270 + k, 1.0, "chene" if k < 2 else "frene", 3)
		_arbres_pres.append(g.maillage("ecorce"))
	for k in 2:
		var g := Geo.new(250 + k)
		_veg._arbre(g, 280 + k, 1.0, "chene", 2)
		_arbres_loin.append(g.maillage("ecorce"))
	# Un buisson : une gerbe de tiges arquées, d'un mètre de haut.
	for k in 2:
		var g := Geo.new(260 + k)
		var r := RandomNumberGenerator.new()
		r.seed = 600 + k
		for tige in 14:
			var az := r.randf() * TAU
			var d := Vector3(cos(az) * r.randf_range(0.25, 0.9), 1.0, sin(az) * r.randf_range(0.25, 0.9)).normalized()
			var p := Vector3(cos(az), 0, sin(az)) * r.randf_range(0.0, 0.3)
			var pts := PackedVector3Array([p])
			var ray := PackedFloat32Array([0.012])
			for s in 4:
				d = (d + Vector3(r.randf_range(-0.25, 0.25), -0.28, r.randf_range(-0.25, 0.25))).normalized()
				p += d * r.randf_range(0.22, 0.34)
				pts.append(p)
				ray.append(lerpf(0.012, 0.004, float(s + 1) / 4.0))
				if s >= 1:
					var d2 := (d + Vector3(r.randf_range(-0.9, 0.9), r.randf_range(0.0, 0.6), r.randf_range(-0.9, 0.9))).normalized()
					g.tube(PackedVector3Array([p, p + d2 * 0.3]), PackedFloat32Array([0.006, 0.003]), 3, "ecorce", Color(0.9, 0.75, 0.6), false)
			g.tube(pts, ray, 3, "ecorce", Color(1.0, 0.8, 0.65) * r.randf_range(0.7, 1.1), false)
		_buissons.append(g.maillage("ecorce"))


## Pose les arbres de la campagne d'une dalle, par quart de dalle : près, chaque arbre a toutes
## ses branches ; plus loin, une silhouette ; au-delà de la brume, rien.
func _poser_bois(dalle: Vector2i) -> Node3D:
	var arbres := Layout.arbres_dalle(dalle)
	if arbres.is_empty():
		return null
	if _arbres_pres.is_empty():
		_modeles_campagne()
	var racine := Node3D.new()
	racine.name = "Bois_%d_%d" % [dalle.x, dalle.y]
	var paquets := {}   # [quart, sorte, modèle] -> repères
	var r := RandomNumberGenerator.new()
	r.seed = dalle.x * 7919 + dalle.y * 104729
	for a: Array in arbres:
		var quart := int(fposmod(a[0], Layout.DALLE) >= 50.0) + 2 * int(fposmod(a[1], Layout.DALLE) >= 50.0)
		var h: float = a[2]
		var xf := Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(h, h * r.randf_range(0.9, 1.1), h)), Vector3(a[0], -0.15, a[1]))
		var cles: Array = [[quart, 2, int(a[3]) % 2]] if a[4] == "buisson" else [[quart, 0, int(a[3]) % 4], [quart, 1, int(a[3]) % 2]]
		for cle: Array in cles:
			if not paquets.has(cle):
				paquets[cle] = []
			paquets[cle].append(xf)
	for cle: Array in paquets:
		var sorte: int = cle[1]
		var modele: ArrayMesh = [_arbres_pres, _arbres_loin, _buissons][sorte][cle[2]]
		var mmi: MultiMeshInstance3D = _veg._multi(racine, "q%d_%d_%d" % cle, modele, paquets[cle], [], sorte == 0)
		match sorte:
			0:
				mmi.visibility_range_end = BOIS_PRES
				mmi.visibility_range_end_margin = 8.0
			1:
				mmi.visibility_range_begin = BOIS_PRES
				mmi.visibility_range_begin_margin = 8.0
				mmi.visibility_range_end = BATI_VU
			2:
				mmi.visibility_range_end = 130.0
	add_child(racine)
	return racine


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
	var large := Layout.LONG + 360.0
	var profond := BORD + 360.0
	for i in int(36000.0 * large / 560.0 * profond / 560.0):
		var x := r.randf_range(-large, large)
		var z := r.randf_range(-profond, profond)
		var loin := maxf(maxf(absf(x) - (Layout.LONG - BORD), 0.0), absf(z))
		if loin < BORD + 6.0 or absf(ecart_rue(x, z)) < ROUTE + 7.0:
			continue
		var bois := Terrain.bruit(x, z, 0.006) * 0.5 + 0.5
		var pente := smoothstep(BORD + 4.0, BORD + 70.0, absf(z))
		var haie := 1.0 - smoothstep(0.0, 4.0, absf(fposmod(x + Terrain.bruit(z, 0.0, 0.02) * 18.0, 62.0) - 31.0))
		var dens := maxf(pente * smoothstep(0.2, 0.5, bois), haie * 0.3 * (1.0 - pente))
		if r.randf() > dens:
			continue
		var y := hauteur(x, z)
		var resineux := smoothstep(BORD + 40.0, BORD + 150.0, absf(z)) * 0.9 + 0.08 * pente
		if r.randf() < resineux:
			var s := r.randf_range(12.0, 22.0)
			sapins.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s * r.randf_range(0.8, 1.1), s, s * r.randf_range(0.8, 1.1))), Vector3(x, y - 0.3, z)))
		else:
			var s := r.randf_range(8.0, 15.0)
			var k := r.randi() % 4 if loin < BORD + 90.0 else 4 + r.randi() % 2
			listes[k].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.85, 1.1), s)), Vector3(x, y - 0.2, z)))
	# Par paquets de 280 m : ce qui est hors champ n'est pas dessiné.
	var sapin: ArrayMesh = _veg._sapin()
	for k in 7:
		var paquets := {}
		for xf: Transform3D in (listes[k] if k < 6 else sapins):
			var cle := Vector2i(floori(xf.origin.x / 280.0), floori(xf.origin.z / 280.0))
			if not paquets.has(cle):
				paquets[cle] = []
			paquets[cle].append(xf)
		for cle: Vector2i in paquets:
			# Par 280 m : au-delà de 450 m du centre du paquet, la brume a tout avalé.
			_veg._multi(self, "Bois%d_%d_%d" % [k, cle.x, cle.y], modeles[k] if k < 6 else sapin, paquets[cle], [], k < 4)
			(get_node("Bois%d_%d_%d" % [k, cle.x, cle.y]) as GeometryInstance3D).visibility_range_end = 450.0


## Là où l'herbe pousse : ni sur la chaussée, ni sur la terre battue, ni dans les maisons.
static func _herbe_possible(x: float, z: float) -> float:
	var m := masques(x, z)
	if m.r > 0.25 or m.g > 0.55:
		return 0.0
	if _dans_maison(x, z, 0.2) or _sous_voiture(x, z):
		return 0.0
	return 1.0 - m.g * 1.2


const PAILLE := Color(0.33, 0.28, 0.14)
const OLIVE := Color(0.15, 0.17, 0.07)
const BRUN := Color(0.2, 0.15, 0.08)


## (fil de travail) Sème "essais" touffes dans un carré, rangées en cases de "cote" mètres.
## Renvoie des lots [maillage, centre, tampon, portée].
static func _semer_herbe(r: RandomNumberGenerator, zone: Rect2, essais: int, fine: bool, cote: float, portee: float) -> Array:
	var cases := {}
	for i in essais:
		var x := r.randf_range(zone.position.x, zone.end.x)
		var z := r.randf_range(zone.position.y, zone.end.y)
		var ok := _herbe_possible(x, z)
		if ok <= 0.0 or r.randf() > ok:
			continue
		# Herbe haute là où personne ne passe : au pied des murs, en friche derrière les maisons.
		var friche := Terrain.bruit(x, z, 0.09) * 0.5 + 0.5
		var h := lerpf(0.14, 0.42, friche) * r.randf_range(0.6, 1.3)
		var e := absf(ecart_rue(x, z))
		h += 0.22 * smoothstep(13.0, 20.0, e)
		h += 0.2 * (1.0 - smoothstep(0.0, 1.2, absf(e - ROUTE - 1.9)))
		var large := r.randf_range(0.8, 1.5) if fine else r.randf_range(2.0, 3.6)
		if not fine:
			h *= 1.25
		var c := PAILLE.lerp(OLIVE, clampf(Terrain.bruit(x, z, 0.05) * 0.8 + 0.45 + r.randf_range(-0.25, 0.25), 0.0, 1.0))
		c = c.lerp(BRUN, r.randf() * 0.4)
		c *= r.randf_range(0.75, 1.2)
		var cle := Vector2i(floori(x / cote), floori(z / cote))
		if not cases.has(cle):
			cases[cle] = PackedFloat32Array()
		var centre := Vector3((float(cle.x) + 0.5) * cote, 0, (float(cle.y) + 0.5) * cote)
		_planter(cases[cle], Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(large, h, large)), Vector3(x, -0.01, z) - centre, c)
	var lots := []
	for cle: Vector2i in cases:
		lots.append([0 if fine else 1, Vector3((float(cle.x) + 0.5) * cote, 0, (float(cle.y) + 0.5) * cote), cases[cle], portee])
	return lots


## (fil de travail) L'herbe haute d'une dalle : des touffes grosses et rares, visibles de loin.
static func _tache_prairie(dalle: Vector2i) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(dalle) + 31
	return _semer_herbe(r, Layout.rect_dalle(dalle), 6000, false, Layout.DALLE / 3.0, 120.0)


## (fil de travail) Un carré de 25 m vu de près : l'herbe fine, serrée, et les feuilles mortes
## que le vent pousse au pied des murs, des troncs et sur les bords de la route.
static func _tache_carre(carre: Vector2i) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(carre) + 77
	var zone := Rect2(float(carre.x) * CARRE, float(carre.y) * CARRE, CARRE, CARRE)
	var lots := _semer_herbe(r, zone, 5300, true, CARRE / 2.0, 40.0)
	# Les feuilles : seulement là où il y a une route ou des murs pour les retenir.
	var pres := false
	for p: Vector2 in [zone.get_center(), zone.position, zone.end, Vector2(zone.position.x, zone.end.y), Vector2(zone.end.x, zone.position.y)]:
		if absf(ecart_rue(p.x, p.y)) < 22.0 or Layout.distance_murs(p.x, p.y) < 20.0:
			pres = true
	if not pres:
		return lots
	var teintes := [Color(0.38, 0.24, 0.08), Color(0.22, 0.13, 0.06), Color(0.11, 0.075, 0.045), Color(0.42, 0.33, 0.11), Color(0.3, 0.19, 0.08)]
	var centre := Vector3(zone.get_center().x, 0, zone.get_center().y)
	var tampon := PackedFloat32Array()
	for i in 13800:
		var x := r.randf_range(zone.position.x, zone.end.x)
		var z := r.randf_range(zone.position.y, zone.end.y)
		var e := absf(ecart_rue(x, z))
		var mur := Layout.distance_murs(x, z)
		var d := 0.04 + (1.0 - smoothstep(0.0, 1.2, mur))
		d += 0.55 * (1.0 - smoothstep(0.0, 0.6, absf(e - ROUTE - 0.1)))
		d *= 0.55 + 0.9 * (Terrain.bruit(x, z, 0.35) * 0.5 + 0.5)
		if e < ROUTE - 0.3:
			d *= 0.25
		if r.randf() * 1.6 > d:
			continue
		if _dans_maison(x, z, 0.12) or _sous_voiture(x, z):
			continue
		var s := r.randf_range(0.05, 0.1)
		var basis := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.35, 0.35)) * Basis(Vector3.BACK, r.randf_range(-0.35, 0.35))
		var col: Color = teintes[r.randi() % teintes.size()]
		_planter(tampon, basis.scaled(Vector3(s, s, s)), Vector3(x, 0.012 + r.randf() * 0.02, z) - centre, col * r.randf_range(0.7, 1.25))
	lots.append([2, centre, tampon, 46.0])
	return lots


## La pluie tombe autour de la caméra ; les feux de camp brûlent là où l'hôte les annonce.
func _pluie_et_feux() -> void:
	_pluie = GPUParticles3D.new()
	_pluie.amount = 2200
	_pluie.lifetime = 0.9
	_pluie.visibility_aabb = AABB(Vector3(-16, -14, -16), Vector3(32, 22, 32))
	_pluie.local_coords = false
	var chute := ParticleProcessMaterial.new()
	chute.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	chute.emission_box_extents = Vector3(14, 0.5, 14)
	chute.direction = Vector3(0.12, -1, 0.04)
	chute.spread = 2.0
	chute.initial_velocity_min = 13.0
	chute.initial_velocity_max = 16.0
	chute.gravity = Vector3(0, -6, 0)
	_pluie.process_material = chute
	var goutte := QuadMesh.new()
	goutte.size = Vector2(0.012, 0.55)
	var eau := StandardMaterial3D.new()
	eau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	eau.albedo_color = Color(0.75, 0.8, 0.85, 0.28)
	eau.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	eau.cull_mode = BaseMaterial3D.CULL_DISABLED
	goutte.material = eau
	_pluie.draw_pass_1 = goutte
	_pluie.emitting = false
	add_child(_pluie)
	Net.fire_changed.connect(_suivre_feu)
	for fire_id: int in Net.fires:
		_suivre_feu(fire_id)


## Un feu de camp : quelques bûches en étoile, des braises, une flamme, et sa lueur.
func _suivre_feu(id: int) -> void:
	if _feux.has(id):
		(_feux[id] as Node).queue_free()
		_feux.erase(id)
	if not Net.fires.has(id):
		return
	var noeud := Node3D.new()
	noeud.position = Net.fires[id]["pos"]
	add_child(noeud)
	var g := Geo.new(id)
	for k in 5:
		var a := TAU * float(k) / 5.0 + 0.3
		g.boite(Vector3(0.09, 0.09, 0.55), Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.25), Vector3(sin(a) * 0.2, 0.09, cos(a) * 0.2)), "buche", Color(0.6, 0.5, 0.45), 0.02)
	for k in 7:
		var a := TAU * float(k) / 7.0
		g.boite(Vector3(0.16, 0.12, 0.14), Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * 0.42, 0.05, cos(a) * 0.42)), "pierre", Color(1.1, 1.1, 1.05), 0.03)
	for flamme: Array in [[0.0, 0.22, 0.0, 0.16, 0.42], [0.08, 0.16, 0.05, 0.1, 0.28], [-0.07, 0.15, -0.06, 0.1, 0.24]]:
		g.tube(PackedVector3Array([Vector3(flamme[0], 0.06, flamme[2]), Vector3(flamme[0], flamme[1], flamme[2]), Vector3(flamme[0] * 0.5, 0.06 + flamme[4], flamme[2] * 0.5)]), PackedFloat32Array([flamme[3], flamme[3] * 0.8, 0.01]), 6, "flamme")
	g.poser(noeud, "Feu", false)
	var lueur := OmniLight3D.new()
	lueur.position = Vector3(0, 0.45, 0)
	lueur.light_color = Color(1.0, 0.55, 0.22)
	lueur.light_energy = 4.5
	lueur.omni_range = 9.0
	lueur.omni_attenuation = 1.2
	lueur.shadow_enabled = true
	lueur.light_volumetric_fog_energy = 1.5
	lueur.distance_fade_enabled = true
	lueur.distance_fade_begin = 50.0
	noeud.add_child(lueur)
	noeud.set_meta("lueur", lueur)
	_feux[id] = noeud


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
	if _reglages == null:
		_reglages = get_tree().get_first_node_in_group("reglages")
		if _reglages != null:
			_reglages.change.connect(_charger_reglages)
	var cfg := ConfigFile.new()
	cfg.load(REGLAGES)
	var lumiere: String = cfg.get_value("image", "lumiere", "crepuscule")
	if _deja_charge:
		lumiere = ambiance.lumiere   # relecture en cours de partie : on garde la lumière du moment
	_deja_charge = true
	var qualite: int = cfg.get_value("image", "qualite", 0)
	_distance = float(cfg.get_value("image", "distance", 2500))
	_echelle = 1.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lumiere="):
			lumiere = arg.trim_prefix("--lumiere=")
		elif arg.begins_with("--qualite="):
			qualite = int(arg.trim_prefix("--qualite="))
	_lumiere_forcee = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lumiere=") and Ambiance.LUMIERES.has(arg.trim_prefix("--lumiere=")):
			_lumiere_forcee = arg.trim_prefix("--lumiere=")
	for arg in OS.get_cmdline_user_args():
		if arg == "--pluie":
			_pluie_forcee = true
		if arg.begins_with("--heure="):   # pour les captures : fige l'heure du monde, à l'image seulement
			_heure_forcee = float(arg.trim_prefix("--heure="))
	ambiance.env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	_choix_qualite = clampi(qualite, 0, 3)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	# En automatique, on part de la qualité moyenne et la mesure ajuste ensuite.
	_appliquer(lumiere, _choix_qualite if _choix_qualite > 0 else 2)


## Règle la lumière sur l'heure du monde (ou sur celle qu'on a forcée avec F2). Le passage d'une
## lumière à l'autre se fait par petits pas, pour ne pas recalculer le ciel à chaque image.
func _eclairer() -> void:
	var etat := _lumiere_forcee
	var melange := [_lumiere_forcee, _lumiere_forcee, 0.0]
	if _lumiere_forcee == "":
		melange = Layout.lumiere(_heure_forcee if _heure_forcee >= 0.0 else Layout.heure(Net.age))
		etat = "%s>%s:%d" % [melange[0], melange[1], int(float(melange[2]) * 60.0)]
	etat += " pluie" if (Net.rain or _pluie_forcee) else ""
	if etat == _etat_lumiere:
		return
	_etat_lumiere = etat
	ambiance.melanger(melange[0], melange[1], melange[2])
	# Le jeu demande d'y voir un peu plus clair que le tableau de la vitrine.
	ambiance.env.ambient_light_energy *= 1.3
	ambiance.env.tonemap_exposure *= 1.1
	if Net.rain or _pluie_forcee:
		# Sous la pluie : tout est trempé, la brume s'épaissit, le jour baisse.
		Matieres.regler("humidite", 1.0)
		ambiance.env.fog_density *= 1.5
		ambiance.env.volumetric_fog_density *= 1.35
		ambiance.env.ambient_light_energy *= 0.85


func _appliquer(_lumiere: String, qualite: int) -> void:
	_etat_lumiere = ""
	_eclairer()
	ambiance.regler_qualite(qualite)
	var q: int = ambiance.qualite()
	for l in _lampes:
		l.shadow_enabled = q >= 3
	_portee_herbe = [24.0, 40.0, 55.0][q - 1]
	for carre: Vector2i in _carres:
		if _carres[carre] != null:
			for h: MultiMeshInstance3D in (_carres[carre] as Node).get_children():
				if h.get_meta("fine"):
					h.visibility_range_end = minf(_portee_herbe, _distance)
	ambiance.soleil.directional_shadow_max_distance = minf(ambiance.soleil.directional_shadow_max_distance, _distance)
	_fixer_echelle()


## Part de l'écran réellement calculée pour la 3D : la qualité basse, la résolution choisie
## dans les paramètres et, en dernier recours, la qualité automatique la réduisent.
func _fixer_echelle() -> void:
	var base := 0.75 if ambiance.qualite() == 1 else 1.0
	var choisie: float = _reglages.echelle if _reglages != null else 1.0
	var vp := get_viewport()
	var fsr: Array = _reglages.ECHELLES[_reglages.mise_echelle] if _reglages != null else ["", 0, 1.0]
	var mode: int = fsr[1]
	vp.scaling_3d_mode = [Viewport.SCALING_3D_MODE_BILINEAR, Viewport.SCALING_3D_MODE_FSR, Viewport.SCALING_3D_MODE_FSR2][mode]
	if mode == 2:
		# Le FSR 2 lisse déjà les contours avec les images précédentes : le lissage d'après coup
		# ferait double emploi. (L'autre lissage, celui de la qualité choisie, reste : sans lui
		# les murs s'assombrissent nettement.)
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	# En dessous d'un tiers de l'image, le FSR n'a plus assez de matière pour reconstruire.
	vp.scaling_3d_scale = clampf(base * _echelle * choisie * float(fsr[2]), 0.2 if mode == 0 else 0.33, 1.0)


func _enregistrer() -> void:
	var cfg := ConfigFile.new()
	cfg.load(REGLAGES)   # on garde ce que le menu des paramètres y a écrit
	cfg.set_value("image", "lumiere", ambiance.lumiere)
	cfg.set_value("image", "qualite", _choix_qualite)
	cfg.save(REGLAGES)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F2:
			# Pour voir : force une lumière, puis rend la main à l'heure du monde.
			var tour: Array = ["", "crepuscule", "jour", "nuit"]
			_lumiere_forcee = tour[(tour.find(_lumiere_forcee) + 1) % tour.size()]
			_etat_lumiere = ""
			_eclairer()
			Net.notice.emit("Lumière : %s" % (NOMS_LUMIERE[_lumiere_forcee] + " (forcée)" if _lumiere_forcee != "" else "l'heure du monde"))
		KEY_F3:
			_choix_qualite = (_choix_qualite + 1) % 4
			_echelle = 1.0
			_lent = 0.0
			_rapide = 0.0
			_appliquer(ambiance.lumiere, _choix_qualite if _choix_qualite > 0 else 2)
			_enregistrer()
			Net.notice.emit("Qualité d'image : %s" % NOMS_QUALITE[_choix_qualite])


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
	_fixer_echelle()


func _process(delta: float) -> void:
	_tenir_la_cadence(delta)
	# Le monde suit la caméra : on relève les travaux finis, on en lance d'autres, et on met en
	# scène ce qui est prêt, sans jamais y passer plus de deux millièmes de seconde par image.
	_chrono_dalles -= delta
	if _survol.size() >= 3 and _camera_fixe != null:
		_survoler(delta)
	if _chrono_dalles <= 0.0:
		_chrono_dalles = 0.25
		var avant := Time.get_ticks_usec()
		_diffuser()
		pire_suivi_ms = maxf(pire_suivi_ms, float(Time.get_ticks_usec() - avant) / 1000.0)
	var debut := Time.get_ticks_usec()
	while not _a_poser.is_empty() and Time.get_ticks_usec() - debut < 2000:
		(_a_poser.pop_front() as Callable).call()
	if Time.get_ticks_usec() - debut > 300:
		pire_pose_ms = maxf(pire_pose_ms, float(Time.get_ticks_usec() - debut) / 1000.0)
	_chrono_lumiere += delta
	if _chrono_lumiere >= 1.0:
		_chrono_lumiere = 0.0
		_eclairer()
	# La lampe torche suit la caméra du joueur (elle n'existe qu'une fois la partie lancée).
	var cam := get_viewport().get_camera_3d()
	# La pluie suit la caméra, et ne tombe pas quand on est sous un toit.
	if cam != null:
		var ici := cam.global_position
		_pluie.global_position = ici + Vector3(0, 9.0, 0)
		_pluie.emitting = (Net.rain or _pluie_forcee) and Layout.batiment_ici(ici.x, ici.z).is_empty()
	# Les feux vacillent.
	_temps_feu += delta
	for fire_id: int in _feux:
		var lueur: OmniLight3D = (_feux[fire_id] as Node).get_meta("lueur")
		lueur.light_energy = 4.5 * (0.85 + 0.12 * sin(_temps_feu * 9.0 + float(fire_id)) + 0.08 * sin(_temps_feu * 23.0))
	if cam == null or cam == _camera_fixe:
		return
	cam.far = _distance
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
	_torche.visible = bool(Net.players.get(Net.my_id(), {}).get("torch", false))


## Pour les mesures : la caméra court le long de la route, et on note ce que le suivi des dalles
## coûte à l'image (le travail des fils à part ne compte pas : il ne la retient pas).
func _survoler(delta: float) -> void:
	var x := move_toward(_camera_fixe.position.x, _survol[1], _survol[2] * minf(delta, 0.25))
	var sens := signf(_survol[1] - _survol[0])
	_camera_fixe.look_at_from_position(Vector3(x, 1.7, Layout.z_route(x)), Vector3(x + sens * 30.0, 1.5, Layout.z_route(x + sens * 30.0)))
	_chrono_survol += delta
	if _chrono_survol >= 5.0 or is_equal_approx(x, _survol[1]):
		_chrono_survol = -1e9 if is_equal_approx(x, _survol[1]) else 0.0
		print("Survol x=%.0f : suivi %.1f ms au pire, mise en scène %.1f ms au pire, %d travaux en cours, %d à poser, %d carrés, %d dalles bâties" % [x, pire_suivi_ms, pire_pose_ms, _taches.size(), _a_poser.size(), _carres.size(), _bati.size()])
		pire_suivi_ms = 0.0
		pire_pose_ms = 0.0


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
		if arg.begins_with("--survol="):
			_survol = arg.trim_prefix("--survol=").split_floats(",")


func _garder_camera() -> void:
	while is_inside_tree():
		_camera_fixe.make_current()
		await get_tree().process_frame
