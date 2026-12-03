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
var _herbe_fine: Array[MultiMeshInstance3D] = []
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
	for m: Array in PLACE_MOBILIER:
		var t: Vector3 = m[3]
		out.append([t, Vector3(m[1], t.y / 2.0, m[2])])
	return out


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
	var ax := absf(x)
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
	return Layout.ZONE.has_point(Vector2(x, z))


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
	var place := Layout.PLACE
	var hors_place := Vector2(maxf(maxf(place.position.x - p.x, p.x - place.end.x), 0.0), maxf(maxf(place.position.y - p.y, p.y - place.end.y), 0.0)).length()
	terre = maxf(terre, (1.0 - smoothstep(0.0, 1.6, hors_place + Terrain.bruit(x, z, 0.6) * 0.4)) * 0.85)
	var creux := smoothstep(0.42, 0.62, -Terrain.bruit(x + 40.0, z, 0.16) * 0.5 - Terrain.bruit(x, z + 9.0, 0.45) * 0.5)
	var humide := creux * maxf(route * 0.9, terre)
	return Color(route, terre * (1.0 - route), humide, clampf(e / 8.0 + 0.5, 0.0, 1.0))


static func _dans_maison(x: float, z: float, marge: float) -> bool:
	return not Layout.batiment_ici(x, z, marge).is_empty()


static func _sous_voiture(x: float, z: float) -> bool:
	for v: Array in Layout.EPAVES:
		var p: Vector3 = v[0]
		if absf(x - p.x) < 2.3 and absf(z - p.z) < 1.1:
			return true
	return false


# --- Construction ---

func _ready() -> void:
	name = "Habillage"
	Matieres.regler("sol_y", 0.0)
	ambiance = Ambiance.new()
	add_child(ambiance)
	_veg = Vegetation.new()
	_sol()
	_maisons()
	_ouvrants()
	_voitures()
	_poteaux()
	_arbres()
	_foret()
	_herbe()
	_feuilles()
	_voile()
	_pluie_et_feux()
	_charger_reglages()
	_camera_de_prise()


## Coordonnées d'un axe du maillage du sol : fines dans le village, de plus en plus larges au loin.
func _axe(debut: float, fin: float) -> PackedFloat32Array:
	var dehors := PackedFloat32Array()
	var pas := 0.8
	var bord := 0.0
	while bord < 480.0:
		pas = minf(pas * 1.22, 16.0)
		bord += pas
		dehors.append(bord)
	var out := PackedFloat32Array()
	for k in range(dehors.size() - 1, -1, -1):
		out.append(debut - dehors[k])
	var c := debut
	while c <= fin + 0.001:
		out.append(c)
		c += 0.8
	for k in dehors.size():
		out.append(c - 0.8 + dehors[k])
	return out


func _sol() -> void:
	var zone := Layout.ZONE
	var xs := _axe(zone.position.x, zone.end.x)
	var zs := _axe(zone.position.y, zone.end.y)
	var nx := xs.size()
	var nz := zs.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	verts.resize(nx * nz)
	norms.resize(nx * nz)
	cols.resize(nx * nz)
	for j in nz:
		for i in nx:
			var x := xs[i]
			var z := zs[j]
			verts[j * nx + i] = Vector3(x, hauteur(x, z), z)
			var d := 0.5
			norms[j * nx + i] = Vector3(hauteur(x - d, z) - hauteur(x + d, z), 2.0 * d, hauteur(x, z - d) - hauteur(x, z + d)).normalized()
			cols[j * nx + i] = masques(x, z) if zone.grow(4.0).has_point(Vector2(x, z)) else Color(0, 0, 0, 1)
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			idx.append(a); idx.append(a + 1); idx.append(a + nx)
			idx.append(a + 1); idx.append(a + nx + 1); idx.append(a + nx)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Matieres.get_mat("sol_jeu"))
	var mi := MeshInstance3D.new()
	mi.name = "Sol"
	mi.mesh = mesh
	add_child(mi)


func _maisons() -> void:
	var g := Geo.new(5)
	var maison := MaisonJeu.new()
	for i in Layout.batiments().size():
		maison.construire(g, i)
	g.poser(self, "Maisons")
	_place()
	_enseignes()
	for p in maison.lampes:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color(1.0, 0.66, 0.36)
		l.light_energy = 2.6
		l.omni_range = 9.0
		l.omni_attenuation = 1.3
		l.shadow_bias = 0.06
		l.light_volumetric_fog_energy = 0.6
		# De loin, une lampe ne coûte plus rien.
		l.distance_fade_enabled = true
		l.distance_fade_begin = 45.0
		l.distance_fade_length = 12.0
		add_child(l)
		_lampes.append(l)


## La place : sa fontaine, son monument aux morts, ses bancs.
func _place() -> void:
	var g := Geo.new(77)
	for m: Array in PLACE_MOBILIER:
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
	g.poser(self, "Place")


## Les enseignes : le nom des commerces et de la mairie, peint au-dessus de la porte.
func _enseignes() -> void:
	for b: Dictionary in Layout.batiments():
		if not Layout.ENSEIGNES.has(b["genre"]):
			continue
		var texte := Label3D.new()
		texte.text = Layout.ENSEIGNES[b["genre"]]
		texte.font_size = 64
		texte.pixel_size = 0.0045
		texte.modulate = Color(0.9, 0.86, 0.72)
		texte.outline_size = 0
		texte.shaded = true
		texte.transform = Layout.repere_bat(b["index"]) * Transform3D(Basis.IDENTITY, Vector3(0, 2.72, float(b["d"]) / 2.0 + Layout.WALL / 2.0 + 0.065))
		texte.visibility_range_end = 70.0
		add_child(texte)


## Ce qui bouge dans les maisons : le battant de chaque porte, les vitres, les planches.
## Leur état vient de l'hôte (Net.openings) ; on le suit quand il change.
func _ouvrants() -> void:
	var groupe := Node3D.new()
	groupe.name = "Ouvrants"
	add_child(groupe)
	var r := RandomNumberGenerator.new()
	for index in Layout.batiments().size():
		for o: Dictionary in Layout.ouvertures(index):
			var id := int(o["id"])
			r.seed = 500 + id
			var repere := Layout.repere_mur(index, o["mur"])
			var larg: float = o["u1"] - o["u0"]
			var haut: float = o["v1"] - o["v0"]
			if o["type"] == "porte":
				# Le battant pivote autour de son gond, vers l'intérieur.
				var gond := Node3D.new()
				# Le battant remplit exactement le cadre : entre les deux montants, sous la traverse,
				# et dans l'épaisseur du mur.
				gond.transform = repere * Transform3D(Basis.IDENTITY, Vector3(float(o["u0"]) + 0.053, 0.0, -0.03))
				groupe.add_child(gond)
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
				_portee(g.poser(gond, "Battant"))
				# Trois planches clouées en travers, d'un montant à l'autre, visibles des deux côtés.
				var barres: Array[Node3D] = []
				var milieu := repere * Vector3((float(o["u0"]) + float(o["u1"])) / 2.0, 0.0, 0.0)
				for i in Layout.PLANCHES_MAX:
					var gb := Geo.new(id * 10 + i)
					var y := 0.5 + 0.55 * float(i) + r.randf_range(-0.06, 0.06)
					for cote: float in [-1.0, 1.0]:
						var xf := Transform3D(repere.basis, milieu) * Transform3D(Basis(Vector3.BACK, r.randf_range(-0.12, 0.12)), Vector3(r.randf_range(-0.05, 0.05), y, cote * (Layout.WALL / 2.0 + 0.03)))
						gb.boite(Vector3(larg + r.randf_range(0.4, 0.6), r.randf_range(0.18, 0.24), 0.025), xf, "bois_gris", Color(1, 1, 1) * r.randf_range(0.75, 1.2), 0.004)
					barres.append(_portee(gb.poser(groupe, "Barre%d_%d" % [id, i])))
				_pieces[id] = {"type": "porte", "gond": gond, "planches": barres}
			else:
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
				var vitre := gv.poser(groupe, "Vitre%d" % id, false)
				_portee(vitre)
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
				var eclats := ge.poser(groupe, "Eclats%d" % id, false)
				_portee(eclats)
				# Trois planches clouées de travers, par-dessus la fenêtre, côté rue.
				var planches: Array[Node3D] = []
				for i in Layout.PLANCHES_MAX:
					var gp := Geo.new(id * 10 + i)
					var y := haut * (float(i) + 0.5) / float(Layout.PLANCHES_MAX) - haut / 2.0 + r.randf_range(-0.05, 0.05)
					var rot := Basis(Vector3.BACK, r.randf_range(-0.14, 0.14))
					var xf := Transform3D(repere.basis, centre) * Transform3D(rot, Vector3(r.randf_range(-0.06, 0.06), y, Layout.WALL / 2.0 + 0.03 + 0.012 * float(i % 2)))
					gp.boite(Vector3(larg + r.randf_range(0.35, 0.6), r.randf_range(0.2, 0.27), 0.025), xf, "bois_gris", Color(1, 1, 1) * r.randf_range(0.75, 1.2), 0.004)
					planches.append(_portee(gp.poser(groupe, "Planche%d_%d" % [id, i])))
				_pieces[id] = {"type": "fenetre", "vitre": vitre, "eclats": eclats, "planches": planches}
			_suivre_ouverture(id, false)
	# Pour les captures : --vitres-cassees montre toutes les fenêtres cassées (à l'image seulement).
	if OS.get_cmdline_user_args().has("--vitres-cassees"):
		for id: int in _pieces:
			if _pieces[id]["type"] == "fenetre":
				(_pieces[id]["vitre"] as Node3D).visible = false
				(_pieces[id]["eclats"] as Node3D).visible = true
	Net.opening_changed.connect(_suivre_ouverture.bind(true))
	Net.opening_moving.connect(_manoeuvrer)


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
		var barres: Array = piece["planches"]
		for i in barres.size():
			(barres[i] as Node3D).visible = i < int(state.get("planches", 0))
	else:
		(piece["vitre"] as Node3D).visible = state["vitre"]
		(piece["eclats"] as Node3D).visible = not state["vitre"]
		var planches: Array = piece["planches"]
		for i in planches.size():
			(planches[i] as Node3D).visible = i < int(state["planches"])


## Deux épaves de berlines sur la chaussée, dans le volume des voitures du jeu (4,2 x 1,4 x 1,8 m).
func _voitures() -> void:
	var g := Geo.new(9)
	for v: Array in Layout.EPAVES:
		var cap: float = v[1]
		# Repère de l'épave : avant vers -z. Elle est posée le long de la route (axe x).
		_voiture(g, Transform3D(Basis(Vector3.UP, PI / 2.0 + cap), v[0]), v[2])
	g.poser(self, "Epaves")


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
	for a: Array in arbres():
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
	for i in 36000:
		var x := r.randf_range(-560.0, 560.0)
		var z := r.randf_range(-560.0, 560.0)
		var loin := maxf(absf(x), absf(z))
		if loin < BORD + 6.0 or absf(z) < ROUTE + 7.0:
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
	for k in 6:
		_veg._multi(self, "Bois%d" % k, modeles[k], listes[k], [], k < 4)
	_veg._multi(self, "Sapins", _veg._sapin(), sapins, [], false)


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
	if detaille(x, z):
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
		var zone := Layout.ZONE if nappe == 0 else Layout.ZONE.grow(75.0)
		var total := 230000 if nappe == 0 else 60000
		for i in total:
			var x := r.randf_range(zone.position.x, zone.end.x)
			var z := r.randf_range(zone.position.y, zone.end.y)
			var ok := _herbe_possible(x, z)
			if ok <= 0.0 or r.randf() > ok:
				continue
			# Herbe haute là où personne ne passe : au pied des murs, en friche derrière les maisons.
			var friche := Terrain.bruit(x, z, 0.09) * 0.5 + 0.5
			var h := lerpf(0.14, 0.42, friche) * r.randf_range(0.6, 1.3)
			h += 0.22 * smoothstep(13.0, 20.0, absf(ecart_rue(x, z)))
			h += 0.2 * (1.0 - smoothstep(0.0, 1.2, absf(absf(ecart_rue(x, z)) - ROUTE - 1.9)))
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
	for i in 600000:
		if xfs.size() >= 70000:
			break
		var x := r.randf_range(Layout.ZONE.position.x, Layout.ZONE.end.x)
		var z := r.randf_range(Layout.ZONE.position.y, Layout.ZONE.end.y)
		if _dans_maison(x, z, 0.12) or _sous_voiture(x, z):
			continue
		var mur := Layout.distance_murs(x, z)
		var d := 0.04 + (1.0 - smoothstep(0.0, 1.2, mur))
		var e := absf(ecart_rue(x, z))
		d += 0.55 * (1.0 - smoothstep(0.0, 0.6, absf(e - ROUTE - 0.1)))
		d *= 0.55 + 0.9 * (Terrain.bruit(x, z, 0.35) * 0.5 + 0.5)
		if e < ROUTE - 0.3:
			d *= 0.25
		if r.randf() * 1.6 > d:
			continue
		var s := r.randf_range(0.05, 0.1)
		var basis := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.35, 0.35)) * Basis(Vector3.BACK, r.randf_range(-0.35, 0.35))
		xfs.append(Transform3D(basis.scaled(Vector3(s, s, s)), Vector3(x, 0.012 + r.randf() * 0.02, z)))
		var col: Color = teintes[r.randi() % teintes.size()]
		cols.append(col * r.randf_range(0.7, 1.25))
	_dalles("Feuilles", _veg._feuille(), xfs, cols, 20.0, 46.0)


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
	for h in _herbe_fine:
		h.visibility_range_end = minf([24.0, 40.0, 55.0][q - 1], _distance)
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
