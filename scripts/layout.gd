extends RefCounted
## Plan du quartier : maisons, butin de départ, points d'apparition.
## Le décor est le même chez tous les joueurs ; le butin de départ n'est tiré qu'une fois,
## par l'hôte, à la création du monde.

const Items := preload("res://scripts/items.gd")
const Relief := preload("res://scripts/vitrine/terrain.gd")

const HOUSE_W := 8.0
const HOUSE_D := 8.0
const HOUSE_H := 3.0
const WALL := 0.2
const DOOR_W := 1.2
const DOOR_H := 2.1

const ZOMBIE_SPAWN := Vector3(22, 0, 2)
const LOOT_TYPES := ["conserve", "eau", "bandage", "piles", "antibiotiques", "allumettes", "desinfectant", "attelle"]


# --- Le village ---
# À l'ouest, la sortie du bourg : six pavillons autour du point de départ. La route file vers
# l'est et entre dans le bourg : la Grande Rue qui tourne, des maisons mitoyennes à étage,
# la place avec l'église et la mairie, les commerces, et une ruelle qui revient vers la route.

const TERRAIN := 500.0                               # demi-largeur de la vallée où l'on peut marcher (z) : 1 km
const LONG := 4000.0                                 # demi-longueur de la vallée (x) : la carte fait 8 km
const DALLE := 100.0                                 # côté d'une dalle : le monde se charge dalle par dalle
const ZONE := Rect2(-48.0, -78.0, 222.0, 122.0)      # le village (x, z) : sol détaillé, herbe, trajets des zombies
const PLACE := Rect2(103.0, -19.0, 28.0, 23.0)       # la place de l'église (x, z)
## Rues : [demi-largeur, points (x, z)...]. La première est la route principale.
const RUES := [
	[3.0,
		Vector2(-4000, 28), Vector2(-3805, 28), Vector2(-3640, -7), Vector2(-3450, -7), Vector2(-3320, -16), Vector2(-3147, 4),
		Vector2(-2980, 5), Vector2(-2800, 5), Vector2(-2670, -5), Vector2(-2530, 28), Vector2(-2330, 60), Vector2(-2050, 60),
		Vector2(-1895, 70), Vector2(-1738, 70), Vector2(-1560, 52), Vector2(-1380, 52), Vector2(-1157, 70), Vector2(-1000, 40),
		Vector2(-740, 40), Vector2(-560, 40), Vector2(-380, 0), Vector2(-200, 0), Vector2(60, 0), Vector2(95, 8),
		Vector2(143, 8), Vector2(200, -6), Vector2(360, -30), Vector2(520, -30), Vector2(700, -30), Vector2(860, 10),
		Vector2(1000, 10), Vector2(1191, -9), Vector2(1380, -9), Vector2(1560, -9), Vector2(1716, -38), Vector2(1934, -64),
		Vector2(2050, -60), Vector2(2330, -60), Vector2(2487, -34), Vector2(2664, -68), Vector2(2800, -60), Vector2(2980, -60),
		Vector2(3185, -45), Vector2(3320, -53), Vector2(3450, -60), Vector2(3640, -60), Vector2(3860, -44), Vector2(4000, -44),
	],
	[1.9, Vector2(103, -19), Vector2(92, -40), Vector2(72, -55), Vector2(48, -42), Vector2(30, -3)],
]
## Épaves sur la chaussée : [position au sol, cap, teinte]. Les deux premières sont celles d'origine.
const EPAVES := [
	[Vector3(-6, 0, 1.6), 0.03, Color(1.9, 0.5, 0.42)],
	[Vector3(7, 0, -1.6), PI - 0.05, Color(0.85, 1.0, 1.5)],
	[Vector3(112, 0, 9.4), 0.05, Color(1.3, 1.25, 1.1)],
	[Vector3(135.5, 0, 6.5), PI + 0.04, Color(0.6, 0.9, 0.7)],
	[Vector3(126, 0, -2.5), PI / 2.0 + 0.2, Color(1.6, 1.4, 0.6)],
	[Vector3(-300, 0, 1.3), 0.08, Color(0.7, 0.75, 0.8)],
	[Vector3(-655, 0, 38.6), PI + 0.2, Color(1.5, 1.3, 0.5)],
	[Vector3(440, 0, -31.2), -0.06, Color(1.7, 0.6, 0.5)],
	[Vector3(612, 0, -28.8), PI / 2.0 - 0.5, Color(0.9, 0.95, 1.0)],
	[Vector3(-1334, 0, 54.2), 0.10, Color(1.20, 0.98, 1.25)],
	[Vector3(-1630, 0, 60.6), -0.33, Color(0.96, 0.95, 0.78)],
	[Vector3(-1984, 0, 65.9), 2.77, Color(1.40, 1.19, 1.03)],
	[Vector3(-2614, 0, 6.9), 2.97, Color(1.06, 1.10, 0.42)],
	[Vector3(-3033, 0, 3.4), 0.19, Color(1.08, 1.33, 0.95)],
	[Vector3(-3138, 0, 2.8), 0.26, Color(1.64, 0.75, 0.86)],
	[Vector3(-3335, 0, -13.5), -0.39, Color(1.60, 0.66, 0.71)],
	[Vector3(-3831, 0, 29.5), -0.03, Color(1.65, 1.36, 1.15)],
	[Vector3(1110, 0, 0.7), -0.01, Color(1.08, 0.67, 1.48)],
	[Vector3(1226, 0, -8.6), -0.32, Color(1.28, 0.98, 1.44)],
	[Vector3(1689, 0, -34.3), 3.22, Color(1.17, 0.60, 0.94)],
	[Vector3(1908, 0, -62.2), 3.12, Color(1.43, 0.96, 0.63)],
	[Vector3(2565, 0, -47.5), 3.36, Color(1.24, 1.20, 0.76)],
	[Vector3(3069, 0, -55.0), 0.23, Color(1.17, 0.67, 1.07)],
	[Vector3(3320, 0, -54.5), -0.02, Color(1.01, 0.93, 1.48)],
]
## Les hameaux : [début et fin du bout de route qu'ils bordent, graine, commerce].
const HAMEAUX := [
	[Vector2(-740, 40), Vector2(-560, 40), 11, "epicerie"],
	[Vector2(520, -30), Vector2(700, -30), 23, "cafe"],
	# Au-delà du premier kilomètre, de chaque côté : deux hameaux, un bourg plus long, un dernier hameau.
	[Vector2(1380, -9), Vector2(1560, -9), 31, "boulangerie"],
	[Vector2(2050, -60), Vector2(2330, -60), 37, "pharmacie"],
	[Vector2(2800, -60), Vector2(2980, -60), 41, "epicerie"],
	[Vector2(3450, -60), Vector2(3640, -60), 43, "cafe"],
	[Vector2(-1560, 52), Vector2(-1380, 52), 47, "cafe"],
	[Vector2(-2330, 60), Vector2(-2050, 60), 53, "boulangerie"],
	[Vector2(-2980, 5), Vector2(-2800, 5), 59, "pharmacie"],
	[Vector2(-3640, -7), Vector2(-3450, -7), 61, "epicerie"],
]
## Zombies isolés le long de la route, au-delà du premier kilomètre (abscisses).
const ROUTE_ZOMBIES := [-1099.0, -1186.0, -1767.0, -1845.0, -2432.0, -2467.0, -3264.0, 1851.0, 2387.0, 2695.0, 2761.0, 3197.0, 3708.0, 3869.0]
## Les villes : [numéro du hameau qui leur sert de grande rue, graine, rallonge, rangs]. La ville
## déborde du hameau de "rallonge" mètres à chaque bout ; de part et d'autre de la grande rue,
## "rangs" rues parallèles ; des rues en travers coupent le tout en pâtés de maisons mitoyennes.
const VILLES := [[3, 71, 100.0, 4], [5, 73, 60.0, 3], [7, 79, 100.0, 4], [9, 83, 60.0, 3]]
const ROUTE_NORD := 340.0     # autour de quel z passent les deux routes secondaires
const RUE_VILLE := 2.4        # demi-largeur de la chaussée d'une rue de ville
const PATE := 52.0            # d'une rue parallèle à la suivante
const COMMERCES := ["boulangerie", "cafe", "pharmacie", "epicerie"]
const ENSEIGNES := {"boulangerie": "BOULANGERIE", "cafe": "CAFÉ  -  TABAC", "pharmacie": "PHARMACIE", "epicerie": "ÉPICERIE", "mairie": "MAIRIE"}

static var _bats: Array = []
static var premier_campagne := -1       # premier bâtiment des villages et des fermes de campagne
static var fermes: Array = []            # numéros des maisons de ferme (on y trouve de quoi chasser)
static var premier_change := -1          # premier bâtiment dont le numéro a changé avec les grandes villes
static var _grille: Dictionary = {}   # case de 8 m -> bâtiments qui la touchent
static var _par_dalle: Dictionary = {}   # dalle -> numéros des bâtiments dont le centre s'y trouve


## Les bâtiments : [{index, genre, c, yaw, w, d, niveaux, h}]. "c" : centre au sol ; "yaw" :
## où regarde la façade (0 : vers +z) ; w, d : largeur de façade et profondeur ; niveaux : 1,
## 2 avec un étage, 3 ou 4 pour un immeuble (on ne visite pas encore les étages) ; h : hauteur sous plafond du rez-de-chaussée.
## genre : pavillon, maison, boulangerie, cafe, pharmacie, epicerie, mairie, eglise.
static func batiments() -> Array:
	if _bats.is_empty():
		# 0 à 5 : les pavillons d'origine, de part et d'autre de la route.
		for cz: float in [10.0, -10.0]:
			for cx: float in [-12.0, 0.0, 12.0]:
				_bat("pavillon", Vector3(cx, 0, cz), 0.0 if cz < 0.0 else PI, HOUSE_W, HOUSE_D, 1)
		# La Grande Rue, côté nord : mitoyennes et commerces, façades au ras du trottoir.
		var x := 96.0
		for m: Array in [["maison", 7.0, 8.0], ["boulangerie", 6.0, 9.0], ["maison", 8.0, 8.0], ["cafe", 6.0, 9.0], ["maison", 7.0, 8.0], ["maison", 6.0, 8.0], ["maison", 7.0, 8.0]]:
			_bat(m[0], Vector3(x + m[1] / 2.0, 0, 12.3 + m[2] / 2.0), PI, m[1], m[2], 2)
			x += m[1]
		# Le côté est de la place.
		var z := 3.0
		for m: Array in [["pharmacie", 7.0, 9.0], ["epicerie", 8.0, 9.0], ["maison", 7.0, 8.0]]:
			_bat(m[0], Vector3(131.0 + m[2] / 2.0, 0, z - m[1] / 2.0), -PI / 2.0, m[1], m[2], 2)
			z -= m[1]
		_bat("mairie", Vector3(99.0, 0, -8.0), PI / 2.0, 11.0, 8.0, 2)
		_bat("eglise", Vector3(117.0, 0, -31.5), 0.0, 9.0, 19.0, 1, 6.0)
		# La ruelle : trois maisons qui suivent ses tournants.
		_bat("maison", Vector3(90.4, 0, -25.8), 2.053, 7.0, 8.0, 2)
		_bat("maison", Vector3(79.2, 0, -39.6), 2.498, 7.0, 8.0, 1)
		_bat("maison", Vector3(83.8, 0, -56.2), -0.6435, 8.0, 8.0, 2)
		# À partir de 21 : les hameaux, tirés du plan de la carte.
		# Ceux qui servent de grande rue à une ville sont bâtis avec elle, plus bas.
		for k in HAMEAUX.size():
			if _ville_de(k).is_empty():
				var h: Array = HAMEAUX[k]
				_hameau(h[0], h[1], h[2], h[3])
			elif premier_change < 0:
				premier_change = _bats.size()
		_places.append(PLACE)
		for v: Array in VILLES:
			_ville(v)
		# En dernier (les numéros d'avant ne bougent pas) : la campagne, le long des routes secondaires.
		premier_campagne = _bats.size()
		for v: Array in VILLAGES:
			_hameau(Vector2(v[0], z_secondaire(v[0], v[2])), Vector2(v[1], z_secondaire(v[1], v[2])), v[3], v[4])
		for f: Array in FERMES:
			_ferme(f[0], f[1], f[2])
		for b: Dictionary in _bats:
			var dalle := dalle_de(b["c"].x, b["c"].z)
			if not _par_dalle.has(dalle):
				_par_dalle[dalle] = []
			_par_dalle[dalle].append(b["index"])
			var r := 0.75 * maxf(b["w"], b["d"])
			var c: Vector3 = b["c"]
			for gx in range(floori((c.x - r) / 8.0), floori((c.x + r) / 8.0) + 1):
				for gz in range(floori((c.z - r) / 8.0), floori((c.z + r) / 8.0) + 1):
					var cle := Vector2i(gx, gz)
					if not _grille.has(cle):
						_grille[cle] = []
					_grille[cle].append(b)
	return _bats


## "nom" : ce qu'annonce l'enseigne, quand ce n'est pas celle du genre (une école est bâtie comme
## une mairie, un hôpital comme une grande pharmacie, un supermarché comme une grande épicerie).
static func _bat(genre: String, c: Vector3, yaw: float, w: float, d: float, niveaux: int, h := HOUSE_H, nom := "") -> void:
	_bats.append({"index": _bats.size(), "genre": genre, "c": c, "yaw": yaw, "w": w, "d": d, "niveaux": niveaux, "h": h, "nom": nom})


## Ce qu'annonce l'enseigne de ce bâtiment ("" : il n'en a pas).
static func enseigne(b: Dictionary) -> String:
	return b["nom"] if b["nom"] != "" else ENSEIGNES.get(b["genre"], "")


## Un hameau : des maisons des deux côtés d'un bout de route, façade tournée vers elle, plus ou
## moins en retrait, avec des jardins entre elles. Un seul commerce, vers le milieu.
static func _hameau(a: Vector2, b: Vector2, graine: int, commerce: String) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = graine
	var le_long := (b - a).normalized()
	var longueur := (b - a).length()
	for cote: float in [1.0, -1.0]:
		var travers := Vector2(-le_long.y, le_long.x) * cote
		var u := r.randf_range(8.0, 20.0)
		var pose := false
		while u < longueur - 14.0:
			var w: float = [6.0, 7.0, 8.0][r.randi() % 3]
			var genre := "maison"
			if cote > 0.0 and not pose and u > longueur * 0.4:
				genre = commerce
				pose = true
			var d := 9.0 if genre != "maison" else 8.0
			var retrait := 4.6 if genre != "maison" else r.randf_range(4.8, 9.5)
			var c := a + le_long * (u + w / 2.0) + travers * (retrait + d / 2.0)
			_bat(genre, Vector3(c.x, 0, c.y), atan2(-travers.x, -travers.y), w, d, 1 + r.randi() % 2)
			u += w + r.randf_range(3.5, 16.0)


## La dalle qui contient ce point.
static func dalle_de(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / DALLE), floori(z / DALLE))


## Le carré que couvre une dalle (x, z).
static func rect_dalle(dalle: Vector2i) -> Rect2:
	return Rect2(float(dalle.x) * DALLE, float(dalle.y) * DALLE, DALLE, DALLE)


## Toutes les dalles de la vallée où l'on marche.
static func dalles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dx in range(floori(-LONG / DALLE), ceili(LONG / DALLE)):
		for dz in range(floori(-TERRAIN / DALLE), ceili(TERRAIN / DALLE)):
			out.append(Vector2i(dx, dz))
	return out


## Les dalles de la vallée à moins de "rayon" d'un de ces points (Vector3), sans doublon.
static func dalles_autour(points: Array, rayon: float) -> Dictionary:
	var out := {}
	for p: Vector3 in points:
		for dx in range(maxi(floori((p.x - rayon) / DALLE), floori(-LONG / DALLE)), mini(floori((p.x + rayon) / DALLE), ceili(LONG / DALLE) - 1) + 1):
			for dz in range(maxi(floori((p.z - rayon) / DALLE), floori(-TERRAIN / DALLE)), mini(floori((p.z + rayon) / DALLE), ceili(TERRAIN / DALLE) - 1) + 1):
				out[Vector2i(dx, dz)] = true
	return out


## Les numéros des bâtiments dont le centre est dans cette dalle.
static func batiments_dalle(dalle: Vector2i) -> Array:
	batiments()
	return _par_dalle.get(dalle, [])


## Les dalles qui portent au moins un bâtiment.
static func dalles_baties() -> Array:
	batiments()
	return _par_dalle.keys()


## Distance (x, z) d'un point à une dalle : 0 s'il est dedans.
static func distance_dalle(dalle: Vector2i, p: Vector3) -> float:
	var r := rect_dalle(dalle)
	return Vector2(maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0), maxf(maxf(r.position.y - p.z, p.z - r.end.y), 0.0)).length()


## Centres des bâtiments. Les six premiers sont les pavillons d'origine.
static func house_centers() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for b: Dictionary in batiments():
		out.append(b["c"])
	return out


## Le bâtiment qui contient ce point (avec une marge autour des murs), ou {}.
static func batiment_ici(x: float, z: float, marge := 0.0) -> Dictionary:
	batiments()
	var cle := Vector2i(floori(x / 8.0), floori(z / 8.0))
	if not _grille.has(cle):
		return {}
	for b: Dictionary in _grille[cle]:
		var p := repere_bat(b["index"]).affine_inverse() * Vector3(x, 0, z)
		if absf(p.x) < float(b["w"]) * 0.5 + marge and absf(p.z) < float(b["d"]) * 0.5 + marge:
			return b
	return {}


## Distance (en mètres) aux murs du bâtiment le plus proche de ce point, 99 s'il n'y en a pas près.
static func distance_murs(x: float, z: float) -> float:
	batiments()
	var best := 99.0
	var cle := Vector2i(floori(x / 8.0), floori(z / 8.0))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var voisine := cle + Vector2i(dx, dz)
			if not _grille.has(voisine):
				continue
			for b: Dictionary in _grille[voisine]:
				var p := repere_bat(b["index"]).affine_inverse() * Vector3(x, 0, z)
				var d := Vector2(maxf(absf(p.x) - float(b["w"]) * 0.5, 0.0), maxf(absf(p.z) - float(b["d"]) * 0.5, 0.0)).length()
				best = minf(best, d)
	return best


## Écart signé à l'axe de la rue la plus proche, ramené à la largeur de la route principale
## (une ruelle plus étroite compte comme si elle était aussi large : les mêmes seuils servent).
static func ecart_rue(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 1e9
	for seg: Array in _troncons(x):
		var a: Vector2 = seg[0]
		var ab: Vector2 = seg[1]
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var e := (p - (a + ab * t)).length() * float(seg[2])
		if e < absf(best):
			best = e if ab.cross(p - a) >= 0.0 else -e
	return best


static var _rues: Array = []


## Toutes les rues : celles du plan (RUES), les routes secondaires, puis les rues des villes.
static func rues() -> Array:
	if _rues.is_empty():
		var out: Array = RUES.duplicate()
		out.append_array(_routes())
		for v: Array in VILLES:
			out.append_array(_rues_ville(v))
		_rues = out
	return _rues


## Où passe (z) la route secondaire du nord (cote = 1) ou du sud (cote = -1) à cette abscisse.
static func z_secondaire(x: float, cote: float) -> float:
	return cote * (ROUTE_NORD + 28.0 * sin(x * 0.0021 + cote) + 12.0 * sin(x * 0.0057 + 2.0 * cote))


## Abscisses des routes de traverse hors des villes : elles relient la route principale aux deux
## routes secondaires, à l'écart des maisons.
const TRAVERSES := [-3180.0, -1620.0, -1050.0, -790.0, -140.0, 250.0, 480.0, 1340.0, 1700.0, 3250.0]


## Le réseau de campagne : une route secondaire au nord, une au sud, qui rejoignent la route
## principale aux deux bouts de la carte, et des traverses de l'une à l'autre.
static func _routes() -> Array:
	var out := []
	var bout := LONG - 240.0
	for cote: float in [1.0, -1.0]:
		var route: Array = [RUE_VILLE, Vector2(-bout - 120.0, z_route(-bout - 120.0))]
		var x := -bout
		while x <= bout + 1.0:
			route.append(Vector2(x, z_secondaire(x, cote)))
			x += 80.0
		route.append(Vector2(bout + 120.0, z_route(bout + 120.0)))
		out.append(route)
		for xt: float in TRAVERSES:
			out.append([RUE_VILLE, Vector2(xt, z_route(xt)), Vector2(xt, z_secondaire(xt, cote))])
	# Les rues du bout de chaque ville se prolongent jusqu'aux routes secondaires.
	for v: Array in VILLES:
		var e := _etendue(v)
		for x: float in [e[0], e[1]]:
			out.append([RUE_VILLE, Vector2(x, e[3]), Vector2(x, z_secondaire(x, 1.0))])
			out.append([RUE_VILLE, Vector2(x, e[2]), Vector2(x, z_secondaire(x, -1.0))])
	return out


## Vrai si ce point était dans l'emprise d'une ville d'avant les grandes villes (deux rues
## parallèles de chaque côté, sans rallonge).
static func dans_petite_ville(x: float, z: float) -> bool:
	for v: Array in VILLES:
		var a: Vector2 = HAMEAUX[v[0]][0]
		var b: Vector2 = HAMEAUX[v[0]][1]
		if x > a.x - 2.0 and x < b.x + 2.0 and absf(z - a.y) < PATE * 2.0 + 4.0:
			return true
	return false


## La ville bâtie autour de ce hameau ([] si ce n'en est pas une).
static func _ville_de(hameau: int) -> Array:
	for v: Array in VILLES:
		if int(v[0]) == hameau:
			return v
	return []


## L'emprise des rues d'une ville : [x de l'ouest, x de l'est, z du sud, z du nord, z de la grande rue].
static func _etendue(v: Array) -> Array:
	var a: Vector2 = HAMEAUX[v[0]][0]
	var b: Vector2 = HAMEAUX[v[0]][1]
	return [a.x - float(v[2]), b.x + float(v[2]), a.y - PATE * float(v[3]), a.y + PATE * float(v[3]), a.y]


## Les rues parallèles d'une ville : écarts (en z) à la grande rue, 0 exclu.
static func _rangs_ville(v: Array) -> Array:
	var out := []
	for rang in range(-int(v[3]), int(v[3]) + 1):
		if rang != 0:
			out.append(PATE * float(rang))
	return out


## Les rues d'une ville : les parallèles d'un bout à l'autre, et les rues en travers, qui vont de
## la plus au sud à la plus au nord en croisant la grande rue.
static func _rues_ville(v: Array) -> Array:
	var e := _etendue(v)
	var out := []
	for ecart: float in _rangs_ville(v):
		out.append([RUE_VILLE, Vector2(e[0], e[4] + ecart), Vector2(e[1], e[4] + ecart)])
	for x: float in _travers_ville(v):
		out.append([RUE_VILLE, Vector2(x, e[2]), Vector2(x, e[3])])
	return out


## Abscisses des rues en travers d'une ville, celles des deux bouts comprises : tous les 70 m environ.
static func _travers_ville(v: Array) -> Array:
	var e := _etendue(v)
	var n := maxi(1, roundi((e[1] - e[0]) / 70.0))
	var out := []
	for k in n + 1:
		out.append(e[0] + (e[1] - e[0]) * float(k) / n)
	return out


static var _places: Array = []   # les places : celle du village, puis une par ville (Rect2 en x, z)


## Les places (sol de terre stabilisée, pas d'herbe) : celle du village, puis celle de chaque ville.
static func places() -> Array:
	batiments()
	return _places


## Le pâté de la grande rue où se tient la place d'une ville : le numéro de la rue en travers
## qui le borde à l'ouest. C'est le plus central de ceux que longe l'ancien hameau.
static func _pate_place(v: Array) -> int:
	var a: Vector2 = HAMEAUX[v[0]][0]
	var b: Vector2 = HAMEAUX[v[0]][1]
	var travers := _travers_ville(v)
	var best := 0
	var ecart := 1e9
	for j in travers.size() - 1:
		var milieu: float = (travers[j] + travers[j + 1]) / 2.0
		if travers[j] >= a.x and travers[j + 1] <= b.x and absf(milieu - (a.x + b.x) / 2.0) < ecart:
			ecart = absf(milieu - (a.x + b.x) / 2.0)
			best = j
	return best


## Les maisons d'une ville : un rang mitoyen de chaque côté de chaque rue, façade au ras du
## trottoir, coupé par des passages et par les rues en travers ; des commerces. Sur la grande rue,
## au centre : la place, avec l'église, la mairie et l'école ; autour, l'hôpital, le supermarché
## et la gendarmerie.
static func _ville(v: Array) -> void:
	var a: Vector2 = HAMEAUX[v[0]][0]
	var b: Vector2 = HAMEAUX[v[0]][1]
	var e := _etendue(v)
	var r := RandomNumberGenerator.new()
	r.seed = int(v[1])
	var travers := _travers_ville(v)
	var rangs := _rangs_ville(v)
	rangs.append(0.0)
	var central := _pate_place(v)
	var marge := RUE_VILLE + 2.2
	for ecart: float in rangs:
		# La grande rue est plus large, et n'est droite que le long de l'ancien hameau.
		var grande := ecart == 0.0
		var demi := 3.0 if grande else RUE_VILLE
		for cote: float in [-1.0, 1.0]:
			var commerce_dans := r.randi_range(2, 5) if grande else r.randi_range(4, 12)
			for j in travers.size() - 1:
				var x: float = travers[j] + marge
				var fin: float = travers[j + 1] - marge
				if grande:
					x = maxf(x, a.x + marge)
					fin = minf(fin, b.x - marge)
					if j == central and cote > 0.0:
						continue   # la place
					# Les grands bâtiments, en tête des pâtés voisins de la place.
					var grand: Array = []
					if cote < 0.0 and j == central - 1:
						grand = ["pharmacie", 16.0, 11.0, 2, "HÔPITAL"]
					elif cote < 0.0 and j == central + 1:
						grand = ["epicerie", 16.0, 12.0, 1, "SUPERMARCHÉ"]
					elif cote > 0.0 and j == central + 1:
						grand = ["mairie", 12.0, 8.0, 2, "GENDARMERIE"]
					if not grand.is_empty() and x + float(grand[1]) < fin:
						var cg := Vector2(x + float(grand[1]) / 2.0, a.y + cote * (demi + 1.2 + float(grand[2]) / 2.0))
						_bat(grand[0], Vector3(cg.x, 0, cg.y), 0.0 if cote < 0.0 else PI, grand[1], grand[2], grand[3], HOUSE_H, grand[4])
						x += float(grand[1]) + 3.0
				while x < fin - 6.0:
					if r.randf() < (0.08 if grande else 0.16):
						x += r.randf_range(3.5, 8.0)    # un passage vers les jardins
						continue
					# Au centre, des immeubles : plus larges sur la grande rue, trois ou quatre niveaux.
					var centre := grande or (absf(ecart) < PATE * 1.5 and absi(j - central) <= 1)
					var w: float = ([7.0, 8.0, 9.0, 10.0] if grande else [6.0, 7.0, 7.0, 8.0])[r.randi() % 4]
					if x + w > fin:
						break
					var genre := "maison"
					commerce_dans -= 1
					if commerce_dans <= 0:
						genre = COMMERCES[r.randi() % COMMERCES.size()]
						commerce_dans = r.randi_range(3, 6) if grande else r.randi_range(9, 18)
					var d := 9.0 if genre != "maison" else 8.0
					var c := Vector2(x + w / 2.0, a.y + ecart + cote * (demi + 1.2 + d / 2.0))
					var niveaux := 2 if r.randf() < (0.95 if grande else 0.8) else 1
					var tirage := r.randf()
					if grande and absi(j - central) <= 1:
						niveaux = 4 if tirage < 0.35 else 3
					elif centre and tirage < 0.5:
						niveaux = 3
					_bat(genre, Vector3(c.x, 0, c.y), 0.0 if cote < 0.0 else PI, w, d, niveaux)
					x += w
	# La place, au nord de la grande rue : l'église au fond, face à la rue ; la mairie à l'ouest
	# et l'école à l'est, face à face.
	var x0: float = travers[central] + marge
	var x1: float = travers[central + 1] - marge
	var bord := a.y + 3.0 + 1.2
	_places.append(Rect2(x0, bord, x1 - x0, 31.0))
	_bat("eglise", Vector3((x0 + x1) / 2.0, 0, bord + 8.0 + 9.5), PI, 9.0, 19.0, 1, 6.0)
	_bat("mairie", Vector3(x0 + 4.0, 0, bord + 3.0 + 5.5), PI / 2.0, 11.0, 8.0, 2)
	_bat("mairie", Vector3(x1 - 4.0, 0, bord + 3.0 + 7.0), -PI / 2.0, 14.0, 8.0, 2, HOUSE_H, "ÉCOLE")


static var _epaves: Array = []
static var _epaves_dalle: Dictionary = {}   # dalle -> numéros (dans "epaves()") des épaves qui s'y trouvent


## Les épaves : [position au sol, cap, teinte]. Celles du plan (EPAVES, le long de la route),
## puis celles des rues des villes : garées le long du trottoir, ou abandonnées en travers.
static func epaves() -> Array:
	if _epaves.is_empty():
		var out: Array = EPAVES.duplicate()
		var r := RandomNumberGenerator.new()
		r.seed = 6161
		for v: Array in VILLES:
			var e := _etendue(v)
			var travers := _travers_ville(v)
			var zs: Array = [e[4]]
			for ecart: float in _rangs_ville(v):
				zs.append(e[4] + ecart)
			for rue: Array in _rues_ville(v):
				var a: Vector2 = rue[1]
				var b: Vector2 = rue[2]
				var le_long := (b - a).normalized()
				var u := r.randf_range(12.0, 40.0)
				while u < (b - a).length() - 10.0:
					var p := a + le_long * u
					u += r.randf_range(22.0, 70.0)
					# Pas dans un carrefour.
					var libre := true
					for xt: float in (travers if absf(le_long.x) > 0.5 else []):
						libre = libre and absf(p.x - xt) > 8.0
					for z: float in (zs if absf(le_long.y) > 0.5 else []):
						libre = libre and absf(p.y - z) > 12.0
					if not libre:
						continue
					var cap := atan2(-le_long.y, le_long.x) + (PI if r.randf() < 0.5 else 0.0)
					if r.randf() < 0.7:
						p += le_long.orthogonal() * (RUE_VILLE - 0.95) * (1.0 if r.randf() < 0.5 else -1.0)
						cap += r.randf_range(-0.04, 0.04)
					else:
						p += le_long.orthogonal() * r.randf_range(-0.6, 0.6)
						cap += r.randf_range(-0.9, 0.9)
					out.append([Vector3(p.x, 0, p.y), cap, Color(r.randf_range(0.6, 1.6), r.randf_range(0.6, 1.4), r.randf_range(0.6, 1.5))])
		for k in out.size():
			var dalle := dalle_de((out[k][0] as Vector3).x, (out[k][0] as Vector3).z)
			if not _epaves_dalle.has(dalle):
				_epaves_dalle[dalle] = []
			_epaves_dalle[dalle].append(k)
		_epaves = out
	return _epaves


## Les numéros des épaves de cette dalle.
static func epaves_dalle(dalle: Vector2i) -> Array:
	epaves()
	return _epaves_dalle.get(dalle, [])


## Le volume plein d'une épave : [taille, repère du centre].
static func volume_epave(epave: Array) -> Array:
	return [Vector3(4.2, 1.4, 1.8), Transform3D(Basis(Vector3.UP, epave[1]), (epave[0] as Vector3) + Vector3(0, 0.7, 0))]


## Vrai si ce point est sous une épave (ou tout contre).
static func sous_epave(x: float, z: float) -> bool:
	epaves()
	var ici := dalle_de(x, z)
	for dx in [-1, 0, 1] if fposmod(x, DALLE) < 3.0 or fposmod(x, DALLE) > DALLE - 3.0 else [0]:
		for dz in [-1, 0, 1] if fposmod(z, DALLE) < 3.0 or fposmod(z, DALLE) > DALLE - 3.0 else [0]:
			for k: int in _epaves_dalle.get(ici + Vector2i(dx, dz), []):
				var p: Vector3 = (volume_epave(_epaves[k])[1] as Transform3D).affine_inverse() * Vector3(x, 0.7, z)
				if absf(p.x) < 2.3 and absf(p.z) < 1.1:
					return true
	return false


# --- La campagne ---

## Villages de campagne, le long des routes secondaires : [x du début, x de la fin, côté (1 : route
## du nord, -1 : du sud), graine, commerce].
const VILLAGES := [
	[-2900.0, -2760.0, 1.0, 101, "cafe"], [-500.0, -380.0, 1.0, 107, "boulangerie"],
	[1420.0, 1540.0, 1.0, 113, "epicerie"], [2900.0, 3040.0, 1.0, 127, "cafe"],
	[-3100.0, -2980.0, -1.0, 131, "epicerie"], [-1250.0, -1130.0, -1.0, 103, "cafe"],
	[820.0, 960.0, -1.0, 109, "boulangerie"], [2620.0, 2740.0, -1.0, 137, "epicerie"],
]
## Fermes isolées, au bord des routes secondaires, du côté des bois : [x, côté, graine].
const FERMES := [
	[-3300.0, 1.0, 1], [-2150.0, 1.0, 2], [-1850.0, 1.0, 3], [-900.0, 1.0, 4], [-200.0, 1.0, 5],
	[350.0, 1.0, 6], [1100.0, 1.0, 7], [2000.0, 1.0, 8], [2500.0, 1.0, 9], [3550.0, 1.0, 10],
	[-3550.0, -1.0, 11], [-2600.0, -1.0, 12], [-1450.0, -1.0, 13], [-650.0, -1.0, 14], [100.0, -1.0, 15],
	[600.0, -1.0, 16], [1900.0, -1.0, 17], [2250.0, -1.0, 18], [3100.0, -1.0, 19],
]


## Une ferme : la maison face à la route, en retrait d'une cour ; une remise sur le côté, tournée
## vers la cour.
static func _ferme(x: float, cote: float, graine: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 900 + graine
	var zr := z_secondaire(x, cote)
	var recul := r.randf_range(9.0, 13.0)
	fermes.append(_bats.size())
	_bat("maison", Vector3(x, 0, zr + cote * (RUE_VILLE + recul + 4.0)), PI if cote > 0.0 else 0.0, [9.0, 10.0][r.randi() % 2], 8.0, 2)
	var sens := 1.0 if r.randf() < 0.5 else -1.0
	_bat("maison", Vector3(x + sens * r.randf_range(15.0, 18.0), 0, zr + cote * (RUE_VILLE + recul + r.randf_range(-1.0, 4.0))), -sens * PI / 2.0, 8.0, 8.0, 1)


## Les zombies de la campagne nouvelle à la création du monde : [position, genre]. Dans la rue
## des villages, un ou deux dans la cour de chaque ferme.
static func zombies_fermes() -> Array:
	var out := []
	var r := RandomNumberGenerator.new()
	r.seed = 7373
	for v: Array in VILLAGES:
		var a := Vector2(v[0], z_secondaire(v[0], v[2]))
		var b := Vector2(v[1], z_secondaire(v[1], v[2]))
		for i in roundi((b - a).length() / 20.0):
			var p := a.lerp(b, r.randf_range(0.05, 0.95)) + (b - a).normalized().orthogonal() * r.randf_range(-2.0, 2.0)
			out.append([Vector3(p.x, 0, p.y), "vif" if i % 5 == 4 else "rodeur"])
	for f: Array in FERMES:
		for i in r.randi_range(1, 2):
			var zr := z_secondaire(f[0], f[1])
			out.append([Vector3(float(f[0]) + r.randf_range(4.0, 10.0), 0, zr + float(f[1]) * r.randf_range(4.0, 9.0)), "rodeur"])
	return out


## À quel point ce coin de campagne est boisé (0 : prairie, 1 : bois dense). Les bois couvrent
## un bon tiers de la plaine et rejoignent la forêt des versants ; ni la route principale, ni les
## villes, ni le village de départ n'en ont.
static func boise(x: float, z: float) -> float:
	if absf(x) > LONG - 6.0 or absf(z) > TERRAIN - 3.0:
		return 0.0
	if absf(z - z_route(x)) < 46.0 or ZONE.grow(45.0).has_point(Vector2(x, z)):
		return 0.0
	for v: Array in VILLES:
		var e := _etendue(v)
		if x > e[0] - 40.0 and x < e[1] + 40.0 and z > e[2] - 40.0 and z < e[3] + 40.0:
			return 0.0
	var n := Relief.bruit(x, z, 0.0034) + 0.35 * Relief.bruit(x + 500.0, z, 0.011)
	var lisiere := smoothstep(TERRAIN - 75.0, TERRAIN - 20.0, absf(z))
	return clampf(maxf(smoothstep(0.1, 0.34, n), lisiere), 0.0, 1.0)


## Vrai dans un village, une ville, ou tout près d'une maison : le gibier n'y vit pas.
static func en_ville(x: float, z: float) -> bool:
	if ZONE.grow(30.0).has_point(Vector2(x, z)) or distance_murs(x, z) < 14.0:
		return true
	for v: Array in VILLES:
		var e := _etendue(v)
		if x > e[0] - 30.0 and x < e[1] + 30.0 and z > e[2] - 30.0 and z < e[3] + 30.0:
			return true
	return false


static var _arbres_dalle: Dictionary = {}
static var _verrou_arbres := Mutex.new()


## Les arbres de la campagne dans cette dalle : [x, z, hauteur, modèle (0 à 7), genre]. genre :
## "bois" (un arbre de futaie), "haie" (un petit arbre de haie) ou "buisson" (sans tronc : on le
## traverse). Tirés une fois pour toutes, les mêmes chez tous les joueurs.
static func arbres_dalle(dalle: Vector2i) -> Array:
	_verrou_arbres.lock()
	var connu: Variant = _arbres_dalle.get(dalle)
	_verrou_arbres.unlock()
	if connu != null:
		return connu
	var out := []
	var r := RandomNumberGenerator.new()
	r.seed = (dalle.x * 73856093) ^ (dalle.y * 19349663) ^ 0x51ab
	var rect := rect_dalle(dalle)
	# Les bois : un semis sur une grille de 8 m, plus ou moins clair selon la densité.
	var pas := 8.0
	for i in int(DALLE / pas):
		for j in int(DALLE / pas):
			var x := rect.position.x + (float(i) + r.randf()) * pas
			var z := rect.position.y + (float(j) + r.randf()) * pas
			var h := r.randf_range(9.0, 16.0)
			var k := r.randi() % 8
			if r.randf() < boise(x, z) * 0.92 and _libre_pour_arbre(x, z):
				out.append([x, z, h, k, "bois"])
	# Les haies : au bord des champs, de grands rectangles de 130 m sur 110 dont un côté sur deux,
	# à peu près, est planté. Un petit arbre tous les 6 m, des buissons entre eux.
	for axe in 2:
		var maille := 130.0 if axe == 0 else 110.0
		var debut := rect.position.x if axe == 0 else rect.position.y
		for n in range(ceili(debut / maille), floori((debut + DALLE - 0.001) / maille) + 1):
			var ligne := float(n) * maille
			var t := 0.0
			while t < DALLE:
				var le_long := (rect.position.y if axe == 0 else rect.position.x) + t
				t += 2.0
				var champ := floori(le_long / (110.0 if axe == 0 else 130.0))
				if posmod((axe * 7919 + n * 104729) ^ (champ * 15485863), 100) >= 55:
					continue
				var x := ligne if axe == 0 else le_long
				var z := le_long if axe == 0 else ligne
				x += Relief.bruit(x, z, 0.05) * 1.2 if axe == 0 else 0.0
				z += Relief.bruit(x, z, 0.05) * 1.2 if axe == 1 else 0.0
				var arbre := int(le_long / 2.0) % 3 == 0
				var h := r.randf_range(4.0, 7.5) if arbre else r.randf_range(1.3, 2.2)
				var k := r.randi() % 8
				if boise(x, z) > 0.25 or absf(z - z_route(x)) < 30.0 or not _libre_pour_arbre(x, z):
					continue
				# Un passage de temps en temps : une barrière ouverte, une trouée.
				if fposmod(le_long, 55.0) < 5.0:
					continue
				out.append([x, z, h, k, "haie" if arbre else "buisson"])
	_verrou_arbres.lock()
	_arbres_dalle[dalle] = out
	_verrou_arbres.unlock()
	return out


## Vrai si un arbre peut pousser ici : ni sur une rue, ni contre un mur, ni dans une ville.
static func _libre_pour_arbre(x: float, z: float) -> bool:
	if absf(x) > LONG - 4.0 or absf(z) > TERRAIN - 2.0 or absf(ecart_rue(x, z)) < 5.6:
		return false
	if ZONE.grow(30.0).has_point(Vector2(x, z)):
		return false
	batiments()
	var cle := Vector2i(floori(x / 8.0), floori(z / 8.0))
	for dx in [-2, -1, 0, 1, 2]:
		for dz in [-2, -1, 0, 1, 2]:
			if _grille.has(cle + Vector2i(dx, dz)):
				return false
	return true


## Le tronc d'un arbre de la campagne, pour les pas et les trajets : [taille, centre], ou [] pour
## un buisson.
static func tronc(arbre: Array) -> Array:
	if arbre[4] == "buisson":
		return []
	var d: float = maxf(0.25, float(arbre[2]) * 0.05)
	return [Vector3(d, 4.0, d), Vector3(arbre[0], 2.0, arbre[1])]


static var _par_bande: Dictionary = {}   # bande de 100 m (en x) -> tronçons de rue qui peuvent y compter
static var _verrou := Mutex.new()


## Les tronçons de rue proches de cette abscisse : [départ, vecteur, échelle]. La route fait 8 km :
## on ne regarde que ceux de la bande (et de ses voisines), pas toute la carte à chaque question.
static func _troncons(x: float) -> Array:
	if _par_bande.is_empty():
		_verrou.lock()
		if _par_bande.is_empty():
			var bandes := {}
			for rue: Array in rues():
				var echelle: float = 3.0 / float(rue[0])
				for i in range(1, rue.size() - 1):
					var a: Vector2 = rue[i]
					var b: Vector2 = rue[i + 1]
					for k in range(floori((minf(a.x, b.x) - 150.0) / 100.0), floori((maxf(a.x, b.x) + 150.0) / 100.0) + 1):
						if not bandes.has(k):
							bandes[k] = []
						bandes[k].append([a, b - a, echelle])
			_par_bande = bandes
		_verrou.unlock()
	return _par_bande.get(floori(x / 100.0), [])


## Où passe la route principale (z) à cette abscisse.
static func z_route(x: float) -> float:
	var rue: Array = RUES[0]
	for i in range(1, rue.size() - 1):
		var a: Vector2 = rue[i]
		var b: Vector2 = rue[i + 1]
		if x <= b.x:
			return lerpf(a.y, b.y, clampf((x - a.x) / (b.x - a.x), 0.0, 1.0))
	return (rue[rue.size() - 1] as Vector2).y


## Direction de la rue vue depuis le centre d'un pavillon d'origine (+1 ou -1 sur l'axe z).
static func street_dir(c: Vector3) -> float:
	return -signf(c.z)


## Où se tiennent les zombies à la création du monde. Le premier est celui d'origine, près du
## point de départ ; les autres sont dans le bourg.
static func zombie_spawns() -> Array[Vector3]:
	return [
		ZOMBIE_SPAWN,
		Vector3(75, 0, 3), Vector3(104, 0, 8), Vector3(124, 0, 9), Vector3(150, 0, 7),
		Vector3(110, 0, -5), Vector3(122, 0, -14), Vector3(117, 0, -20.5), Vector3(128, 0, 1),
		Vector3(96, 0, -32), Vector3(84, 0, -47), Vector3(62, 0, -50), Vector3(40, 0, -25),
	]


## Les zombies hors du village à la création du monde : [position, genre]. Dans la rue des
## hameaux, et quelques isolés le long de la route.
static func zombies_campagne() -> Array:
	var out := []
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	# D'abord le premier kilomètre de chaque côté (l'ordre ne change pas : les anciennes parties
	# s'y retrouvent), puis le reste de la carte.
	_zombies_hameaux(out, r, 0, 2)
	for x: float in [-900.0, -470.0, -430.0, -260.0, 280.0, 300.0, 410.0, 790.0, 930.0]:
		out.append([Vector3(x + r.randf_range(-8.0, 8.0), 0, z_route(x) + r.randf_range(-2.5, 2.5)), "rodeur"])
	_zombies_hameaux(out, r, 2, HAMEAUX.size())
	for x: float in ROUTE_ZOMBIES:
		out.append([Vector3(x + r.randf_range(-8.0, 8.0), 0, z_route(x) + r.randf_range(-2.5, 2.5)), "vif" if r.randf() < 0.15 else "rodeur"])
	return out


## Les zombies des villes à la création du monde : un tous les trente mètres de rue.
static func zombies_villes() -> Array:
	var out := []
	var r := RandomNumberGenerator.new()
	r.seed = 5151
	for v: Array in VILLES:
		for rue: Array in _rues_ville(v):
			var a: Vector2 = rue[1]
			var b: Vector2 = rue[2]
			for i in roundi((b - a).length() / 30.0):
				var p := a.lerp(b, r.randf_range(0.04, 0.96)) + (b - a).normalized().orthogonal() * r.randf_range(-1.8, 1.8)
				for essai in 4:
					if sous_epave(p.x, p.y):
						p += (b - a).normalized() * 3.0
				out.append([Vector3(p.x, 0, p.y), "vif" if r.randf() < 0.2 else "rodeur"])
	return out


## Les zombies dans la rue des hameaux numéro "de" à "a" (exclu) : un par vingt mètres de rue.
static func _zombies_hameaux(out: Array, r: RandomNumberGenerator, de: int, a_: int) -> void:
	for k in range(de, a_):
		var a: Vector2 = HAMEAUX[k][0]
		var b: Vector2 = HAMEAUX[k][1]
		var travers := Vector2(-(b - a).normalized().y, (b - a).normalized().x)
		for i in maxi(9, roundi((b - a).length() / 20.0)):
			var p := a.lerp(b, r.randf_range(0.05, 0.95)) + travers * r.randf_range(-2.6, 2.6)
			out.append([Vector3(p.x, 0, p.y), "vif" if i % 5 == 4 else "rodeur"])


# --- L'heure qu'il est ---
# Un jour de jeu dure une heure. Le monde commence à 14 h : quelques minutes de jour, un long
# crépuscule, puis la première nuit.

const HEURE_DEPART := 14.0
## Le déroulé d'une journée : [heure de début, lumière de départ, lumière d'arrivée, durée du passage en heures].
const JOURNEE := [
	[5.0, "nuit", "aube", 1.5],
	[6.5, "aube", "jour", 2.0],
	[17.5, "jour", "crepuscule", 2.0],
	[19.5, "crepuscule", "nuit", 2.0],
]


static func heure(age: float) -> float:
	return fposmod(HEURE_DEPART + age / 3600.0 * 24.0, 24.0)


## Vrai quand il fait nuit noire.
static func nuit(h: float) -> bool:
	return h >= 21.0 or h < 5.5


## La lumière à cette heure : [lumière a, lumière b, mélange de 0 à 1].
static func lumiere(h: float) -> Array:
	var avant := "nuit"   # avant 5 h : la nuit de la veille
	for etape: Array in JOURNEE:
		var debut: float = etape[0]
		if h < debut:
			break
		if h < debut + float(etape[3]):
			return [etape[1], etape[2], (h - debut) / float(etape[3])]
		avant = etape[2]
	return [avant, avant, 0.0]


## Par où arrivent les zombies en cours de partie : les bouts de route et de ruelle.
const ARRIVEES := [Vector3(-44, 0, 36), Vector3(170, 0, 1), Vector3(47, 0, -44), Vector3(150, 0, 30), Vector3(70, 0, -70)]


static func table_pos(c: Vector3) -> Vector3:
	return Vector3(c.x - 2.0, 0.4, c.z - street_dir(c) * 2.0)


static func shelf_pos(c: Vector3) -> Vector3:
	return Vector3(c.x + 1.5, 0.9, c.z - street_dir(c) * 3.6)


## Butin posé en vue à la création du monde, dans les pavillons : [{type, pos}].
## Dans le bourg, le butin est rangé dans les meubles (voir "meubles").
static func initial_items() -> Array:
	var out := []
	for index in 6:
		var c: Vector3 = batiments()[index]["c"]
		var table := table_pos(c)
		var shelf := shelf_pos(c)
		var spots: Array[Vector3] = [
			Vector3(table.x - 0.4, 0.8, table.z),
			Vector3(table.x + 0.4, 0.8, table.z),
			Vector3(shelf.x, 1.8, shelf.z),
			Vector3(c.x + 3.0, 0.0, c.z + street_dir(c) * 2.5),
		]
		for slot in spots.size():
			var type: String = LOOT_TYPES[(index * 3 + slot * 5) % LOOT_TYPES.size()]
			out.append({"type": type, "pos": _resting(type, spots[slot])})
	# Une lampe torche sur la table de cette même maison : la première nuit arrive vite.
	var c4: Vector3 = batiments()[4]["c"]
	out.append({"type": "lampe", "pos": _resting("lampe", Vector3(table_pos(c4).x, 0.8, table_pos(c4).z + 0.25))})
	# La batte : par terre, juste à droite en entrant dans la maison en face du point de départ.
	out.append({"type": "batte", "pos": _resting("batte", Vector3(1.3, 0.0, -6.7))})
	return out


# --- Murs, portes et fenêtres ---
# La place de chaque ouverture est la même chez tous les joueurs ; son état (ouverte,
# verrouillée, vitre cassée, planches) est tenu par l'hôte.
# Un mur a son repère : x le long du mur (u, à partir d'un coin), y vers le haut (v),
# z vers l'extérieur ; l'origine est au sol, au milieu de l'épaisseur. La "cloison" sépare
# la pièce de devant de celle du fond.

const PORTE_PV := 100          # ce qu'une porte encaisse avant de céder
const PLANCHES_MAX := 3


## Repère d'un bâtiment : centre au sol, façade vers +z.
static func repere_bat(index: int) -> Transform3D:
	var b: Dictionary = batiments()[index]
	return Transform3D(Basis(Vector3.UP, b["yaw"]), b["c"])


## Position de la cloison (z local) : la pièce de devant fait cette profondeur. 0 : pas de cloison.
static func profondeur_devant(b: Dictionary) -> float:
	match b["genre"]:
		"pavillon", "eglise":
			return 0.0
		"maison", "mairie":
			return 4.4
	return 5.2


## Les murs d'un bâtiment, dans l'ordre : façade, fond, est, ouest, puis la cloison s'il y en a une.
static func murs(index: int) -> Array[String]:
	var out: Array[String] = ["facade", "fond", "est", "ouest"]
	if profondeur_devant(batiments()[index]) > 0.0:
		out.append("cloison")
	return out


static func longueur_mur(index: int, mur: String) -> float:
	var b: Dictionary = batiments()[index]
	match mur:
		"facade", "fond":
			return float(b["w"]) + WALL
		"cloison":
			return float(b["w"]) - WALL
	return float(b["d"]) - WALL


static func repere_mur(index: int, mur: String) -> Transform3D:
	var b: Dictionary = batiments()[index]
	var w: float = b["w"]
	var d: float = b["d"]
	var lf := w + WALL
	var ls := d - WALL
	var o := repere_bat(index)
	match mur:
		"facade":
			return o * Transform3D(Basis.IDENTITY, Vector3(-lf / 2.0, 0, d / 2.0))
		"fond":
			return o * Transform3D(Basis(Vector3.UP, PI), Vector3(lf / 2.0, 0, -d / 2.0))
		"est":
			return o * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(w / 2.0, 0, ls / 2.0))
		"cloison":
			return o * Transform3D(Basis.IDENTITY, Vector3(-(w - WALL) / 2.0, 0, d / 2.0 - profondeur_devant(b)))
	return o * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(-w / 2.0, 0, -ls / 2.0))


static func _ouv(type: String, mur: String, u0: float, u1: float, v0 := -1.0, v1 := -1.0) -> Dictionary:
	if v0 < 0.0:
		v0 = 0.0 if type == "porte" else 0.95
	if v1 < 0.0:
		v1 = DOOR_H if type == "porte" else 2.15
	return {"type": type, "mur": mur, "u0": u0, "u1": u1, "v0": v0, "v1": v1}


## Les ouvertures d'un bâtiment : [{id, type, maison, mur, u0, u1, v0, v1}], rangées par mur
## dans le sens des u croissants. type : "porte" ou "fenetre".
static func ouvertures(index: int) -> Array:
	var b: Dictionary = batiments()[index]
	var lf: float = float(b["w"]) + WALL
	var ls: float = float(b["d"]) - WALL
	var lc: float = float(b["w"]) - WALL
	var out := []
	match b["genre"]:
		"pavillon":
			var c: Vector3 = b["c"]
			var etagere := repere_bat(index).affine_inverse() * shelf_pos(c)
			# La fenêtre du fond évite l'étagère ; celles des côtés varient d'une maison à l'autre.
			var u_fond := lf / 2.0 + signf(etagere.x) * 2.1 - 0.5
			var u_est := ls / 2.0 - 0.5 + (float((index * 37 + 11) % 21) / 10.0 - 1.0)
			var u_ouest := ls / 2.0 - 0.5 + (float((index * 53 + 5) % 21) / 10.0 - 1.0)
			out = [
				_ouv("fenetre", "facade", 1.25, 2.35),
				_ouv("porte", "facade", lf / 2.0 - DOOR_W / 2.0, lf / 2.0 + DOOR_W / 2.0),
				_ouv("fenetre", "facade", lf - 2.35, lf - 1.25),
				_ouv("fenetre", "fond", u_fond, u_fond + 1.0),
				_ouv("fenetre", "est", u_est, u_est + 1.0),
				_ouv("fenetre", "ouest", u_ouest, u_ouest + 1.0),
			]
		"maison":
			out = [
				_ouv("porte", "facade", 0.8, 0.8 + DOOR_W),
				_ouv("fenetre", "facade", lf - 2.7, lf - 1.5),
				_ouv("porte", "fond", 1.0, 1.0 + DOOR_W),
				_ouv("fenetre", "fond", lf - 2.5, lf - 1.5),
				_ouv("porte", "cloison", lc / 2.0 - 0.5, lc / 2.0 + 0.5),
			]
		"mairie":
			out = [
				_ouv("fenetre", "facade", 1.4, 2.6),
				_ouv("porte", "facade", lf / 2.0 - 0.8, lf / 2.0 + 0.8, 0.0, 2.3),
				_ouv("fenetre", "facade", lf - 2.6, lf - 1.4),
				_ouv("fenetre", "fond", 2.0, 3.0),
				_ouv("porte", "cloison", lc / 2.0 - 0.5, lc / 2.0 + 0.5),
			]
		"eglise":
			out = [
				_ouv("porte", "facade", lf / 2.0 - 0.9, lf / 2.0 + 0.9, 0.0, 2.6),
				_ouv("porte", "est", ls - 3.2, ls - 2.2),
			]
		_:
			# Un commerce : une vitrine et une porte sur la rue, une réserve derrière.
			out = [
				_ouv("fenetre", "facade", 0.7, lf - 2.3, 0.7, 2.3),
				_ouv("porte", "facade", lf - 1.9, lf - 1.9 + DOOR_W),
				_ouv("porte", "fond", 1.0, 1.0 + DOOR_W),
				_ouv("porte", "cloison", lc / 2.0 - 0.5, lc / 2.0 + 0.5),
			]
	for k in out.size():
		var o: Dictionary = out[k]
		o["id"] = index * 10 + k
		o["maison"] = index
	return out


static func toutes_ouvertures() -> Array:
	var out := []
	for index in batiments().size():
		out.append_array(ouvertures(index))
	return out


## Milieu d'une ouverture, dans le monde (au milieu de l'épaisseur du mur, à mi-hauteur).
static func centre_ouverture(o: Dictionary) -> Vector3:
	return repere_mur(int(o["maison"]), o["mur"]) * Vector3((float(o["u0"]) + float(o["u1"])) / 2.0, (float(o["v0"]) + float(o["v1"])) / 2.0, 0.0)


## Direction qui sort par cette ouverture (pour une cloison : vers la pièce de devant).
static func dehors(o: Dictionary) -> Vector3:
	return repere_mur(int(o["maison"]), o["mur"]).basis.z


## État d'une ouverture à la création du monde.
##   porte : {ouverte, verrou, pv, grince} ; pv à 0 : défoncée, elle ne ferme plus
##   fenêtre : {vitre, planches}
static func etat_initial(o: Dictionary) -> Dictionary:
	var index := int(o["maison"])
	var id := int(o["id"])
	if o["type"] == "porte":
		# "grince" : le caractère de la porte, de 0 (jamais) à 1 (souvent), fixé une fois pour toutes.
		var grince := float((id * 29 + 7) % 10) / 10.0
		if index < 6:
			grince = float((index * 29 + 7) % 10) / 10.0
			return {"ouverte": index == 1 or index == 4 or index == 5, "verrou": index == 0, "pv": PORTE_PV, "grince": grince}
		if o["mur"] == "cloison":
			return {"ouverte": id % 3 == 0, "verrou": false, "pv": 60, "grince": grince}
		# Dans le bourg : une porte sur trois est ouverte, une sur quatre est verrouillée.
		var ouverte := (id * 7 + 3) % 3 == 0
		return {"ouverte": ouverte, "verrou": not ouverte and (id * 5 + 1) % 4 == 0, "pv": PORTE_PV, "grince": grince}
	var condamnee := (id * 7) % 10 < 3 and float(o["u1"]) - float(o["u0"]) < 1.5
	return {"vitre": true, "planches": PLANCHES_MAX if condamnee else 0}


# --- Meubles ---
# Dans le bourg, le butin est rangé : il faut fouiller un meuble pour voir ce qu'il contient.

## Ce qu'on peut trouver dans un meuble, selon ce qu'il est : [objets possibles, minimum, maximum].
const BUTINS := {
	"salon": [["piles", "allumettes", "bandage", "planche", "marteau", "biscuits", "cartouches", "lampe"], 0, 2],
	"cuisine": [["conserve", "biscuits", "pain", "couteau", "allumettes", "bouteille_vide", "fruits"], 1, 3],
	"frigo": [["eau", "fruits", "fruits", "conserve"], 0, 2],
	"reserve": [["conserve", "eau", "planche", "piles", "pied_de_biche", "marteau", "planche", "lampe"], 1, 3],
	"pain": [["pain", "pain", "biscuits", "pain"], 1, 3],
	"pharmacie": [["bandage", "desinfectant", "antibiotiques", "attelle", "bandage", "pastilles"], 2, 4],
	"epicerie": [["conserve", "eau", "biscuits", "eau", "piles", "allumettes", "fruits", "pastilles"], 2, 4],
	"bar": [["eau", "eau", "allumettes", "biscuits", "bouteille_vide"], 1, 3],
	"bureau": [["piles", "allumettes", "bandage", "pastilles", "cartouches"], 0, 2],
	"sacristie": [["allumettes", "bandage", "eau"], 1, 2],
}


static func _meuble(genre: String, x: float, z: float, taille: Vector3, butin := "", yaw := 0.0) -> Dictionary:
	return {"genre": genre, "pos": Vector3(x, 0, z), "taille": taille, "butin": butin, "yaw": yaw}


## Les meubles d'un bâtiment du bourg : [{id, maison, genre, pos, taille, butin, yaw, monde}].
## "pos" : pied du meuble, dans le repère du bâtiment ; "taille" : largeur, hauteur, profondeur ;
## "butin" : ce qu'il peut contenir ("" : rien à fouiller) ; "monde" : son repère dans le monde.
static func meubles(index: int) -> Array:
	var b: Dictionary = batiments()[index]
	var w: float = b["w"]
	var d: float = b["d"]
	var zc: float = d / 2.0 - profondeur_devant(b)
	var out := []
	match b["genre"]:
		"pavillon":
			return out
		"maison":
			out = [
				_meuble("table", w / 2.0 - 1.7, d / 2.0 - 1.5, Vector3(1.4, 0.8, 0.8)),
				_meuble("buffet", w / 2.0 - 1.5, zc + 0.42, Vector3(1.6, 1.0, 0.45), "salon"),
				_meuble("placard", -w / 2.0 + 0.42, -d / 2.0 + 1.3, Vector3(1.8, 2.0, 0.45), "cuisine", PI / 2.0),
				_meuble("frigo", -w / 2.0 + 0.55, zc - 0.55, Vector3(0.7, 1.8, 0.7), "frigo"),
				_meuble("evier", -w / 2.0 + 1.9, -d / 2.0 + 0.4, Vector3(1.0, 0.9, 0.55)),
				_meuble("lit", w / 2.0 - 0.75, zc - 1.2, Vector3(1.0, 0.5, 2.0)),
			]
		"mairie":
			out = [
				_meuble("table", 2.6, d / 2.0 - 2.2, Vector3(1.8, 0.8, 0.9)),
				_meuble("armoire", -w / 2.0 + 1.3, zc + 0.42, Vector3(1.6, 2.0, 0.45), "bureau"),
				_meuble("armoire", -w / 2.0 + 1.3, -d / 2.0 + 0.42, Vector3(1.6, 2.0, 0.45), "bureau"),
			]
		"eglise":
			for rang in 6:
				for cote: float in [-1.0, 1.0]:
					out.append(_meuble("banc", cote * 2.3, 4.0 - float(rang) * 1.7, Vector3(3.0, 0.9, 0.5)))
			out.append(_meuble("armoire", -w / 2.0 + 1.2, -d / 2.0 + 0.45, Vector3(1.6, 2.0, 0.45), "sacristie"))
		_:
			var genre: String = b["genre"]
			var rayon := {"boulangerie": "pain", "cafe": "bar", "pharmacie": "pharmacie", "epicerie": "epicerie"}[genre] as String
			out = [
				_meuble("comptoir", -w / 2.0 + 1.5, zc + 1.6, Vector3(2.0, 1.0, 0.6), "bar" if genre == "cafe" else ""),
				_meuble("rayon", -w / 2.0 + 0.45, zc + 3.7, Vector3(1.8, 1.9, 0.45), rayon, PI / 2.0),
				_meuble("rayon", w / 2.0 - 1.0, zc + 0.42, Vector3(1.4, 1.9, 0.45), rayon),
				_meuble("placard", -w / 2.0 + 1.3, -d / 2.0 + 0.42, Vector3(1.6, 2.0, 0.45), "reserve"),
			]
	var repere := repere_bat(index)
	for k in out.size():
		var m: Dictionary = out[k]
		m["id"] = index * 20 + k
		m["maison"] = index
		m["monde"] = repere * Transform3D(Basis(Vector3.UP, m["yaw"]), m["pos"])
	return out


static func tous_meubles() -> Array:
	var out := []
	for index in batiments().size():
		out.append_array(meubles(index))
	return out


## Où revient un joueur mort : en nouveau survivant, par la route, à l'ouest du village.
static func respawn_point(id: int) -> Vector3:
	return Vector3(-52.0, 0.2, float(id % 5) * 1.2 - 2.4)


static func player_spawn(id: int) -> Vector3:
	return Vector3(float(id % 5) * 1.5 - 3.0, 0.2, 0.0)


## Position du centre d'un objet posé sur une surface.
static func _resting(type: String, surface: Vector3) -> Vector3:
	var size: Vector3 = Items.TYPES[type]["taille"]
	return surface + Vector3(0, size.y / 2.0, 0)
