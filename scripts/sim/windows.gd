extends RefCounted
## Les fenêtres du rez-de-chaussée : où elles sont (les mêmes chez tous les joueurs, au
## centimètre), dans quel état, et ce que cet état laisse passer. Rien ici ne dépend de
## l'affichage : le monde (world.gd) perce les murs et pose les vitres d'après cette liste,
## l'habillage (decor_ville.gd, decor_maison.gd) dessine les cadres aux mêmes endroits.
##
## Une fenêtre : {id, building, pos (au sol, au milieu de l'ouverture, dans l'axe du mur),
##   n (vers le dehors), le_long ("x" ou "z" : le sens du mur), l (largeur), y0 (appui), h}
## Son état, partagé comme celui d'une porte : {etat, planches, eclats, rideau}
##   etat     : "intacte" (fermée), "ouverte", "brisee"
##   planches : 0 à 3 planches clouées en travers
##   eclats   : du verre reste dans le cadre (on s'y coupe en passant)
##   rideau   : tiré, on ne voit plus au travers
## Seules les fenêtres qui ont changé sont gardées en mémoire, envoyées et sauvegardées.

const Layout := preload("res://scripts/layout.gd")
const Towns := preload("res://scripts/towns.gd")
const Items := preload("res://scripts/items.gd")

const PAR_BATIMENT := 32       # numéro d'une fenêtre : bâtiment * PAR_BATIMENT + rang
const PLANCHES_MAX := 3
const VITRE_HP := 15.0         # deux coups de poing d'un mort
const RECUL := 0.75            # où l'on se tient, de part et d'autre, pour l'enjamber
const BRUIT_BRIS := 30.0       # une vitre qui casse s'entend de loin
const CASE := 16.0

static var _all: Array = []
static var _by_id: Dictionary = {}
static var _by_building: Dictionary = {}
static var _cases: Dictionary = {}


# --- Où elles sont ---

static func all() -> Array:
	if _all.is_empty():
		_build()
	return _all


static func get_window(id: int) -> Dictionary:
	all()
	return _by_id.get(id, {})


static func of_building(building_id: int) -> Array:
	all()
	return _by_building.get(building_id, [])


## Les fenêtres à moins de "rayon" mètres (à plat) d'un point.
static func near(pos: Vector3, rayon: float) -> Array:
	all()
	var out := []
	var x0 := int(floor((pos.x - rayon) / CASE))
	var x1 := int(floor((pos.x + rayon) / CASE))
	var z0 := int(floor((pos.z - rayon) / CASE))
	var z1 := int(floor((pos.z + rayon) / CASE))
	for cx in range(x0, x1 + 1):
		for cz in range(z0, z1 + 1):
			for w: Dictionary in _cases.get(Vector2i(cx, cz), []):
				var p: Vector3 = w["pos"]
				if Vector2(p.x - pos.x, p.z - pos.z).length() <= rayon:
					out.append(w)
	return out


## La fenêtre la plus proche d'un point, à moins de "rayon" mètres, ou {}.
static func nearest(pos: Vector3, rayon: float) -> Dictionary:
	var best := {}
	var dmin := INF
	for w: Dictionary in near(pos, rayon):
		var p: Vector3 = w["pos"]
		var d := Vector2(p.x - pos.x, p.z - pos.z).length_squared()
		if d < dmin:
			dmin = d
			best = w
	return best


## La fenêtre dont l'ouverture est traversée par le trajet (à plat) de "a" à "b", ou {}.
## S'il y en a plusieurs, la plus proche de "a".
static func between(a: Vector3, b: Vector3) -> Dictionary:
	var milieu := (a + b) / 2.0
	var best := {}
	var tmin := INF
	for w: Dictionary in near(milieu, Vector2(b.x - a.x, b.z - a.z).length() / 2.0 + 2.0):
		var t := _crossing(w, a, b)
		if t >= 0.0 and t < tmin:
			tmin = t
			best = w
	return best


## Part du trajet (0 à 1) où il traverse l'ouverture, ou -1.
static func _crossing(w: Dictionary, a: Vector3, b: Vector3) -> float:
	var p: Vector3 = w["pos"]
	var n: Vector3 = w["n"]
	var da := (a.x - p.x) * n.x + (a.z - p.z) * n.z
	var db := (b.x - p.x) * n.x + (b.z - p.z) * n.z
	if da * db >= 0.0:
		return -1.0
	var t := da / (da - db)
	var x := lerpf(a.x, b.x, t)
	var z := lerpf(a.z, b.z, t)
	var ecart := absf(x - p.x) if w["le_long"] == "x" else absf(z - p.z)
	return t if ecart <= float(w["l"]) / 2.0 else -1.0


## Hauteur visée sur le mur de la fenêtre par un regard parti de "oeil" (cap "yaw", "pitch"
## vers le haut), si ce regard passe dans l'ouverture à moins de "portee" mètres ; -1 sinon.
static func aimed_height(w: Dictionary, oeil: Vector3, yaw: float, pitch: float, portee: float) -> float:
	var devant := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var t := _crossing(w, oeil, oeil + devant * portee)
	if t < 0.0:
		return -1.0
	var y := oeil.y + tan(pitch) * portee * t
	return y if y >= float(w["y0"]) - 0.15 and y <= float(w["y0"]) + float(w["h"]) + 0.15 else -1.0


## Où l'on pose les pieds pour l'enjamber : dehors (cote = 1) ou dedans (cote = -1).
static func landing(w: Dictionary, cote: float) -> Vector3:
	return (w["pos"] as Vector3) + (w["n"] as Vector3) * (cote * RECUL)


## De quel côté de la fenêtre est ce point : 1 dehors, -1 dedans.
static func side(w: Dictionary, pos: Vector3) -> float:
	var p: Vector3 = w["pos"]
	var n: Vector3 = w["n"]
	return 1.0 if (pos.x - p.x) * n.x + (pos.z - p.z) * n.z >= 0.0 else -1.0


# --- Barricader, déclouer ---

const CLOUS_PAR_PLANCHE := 3   # ce qu'on enfonce pour faire tenir une planche
const CLOU_REDRESSE := 0.5     # chance qu'un clou arraché serve encore
const BRUIT_DECLOUE := 7.0     # chaque clou arraché grince : bien moins fort que le marteau
const BRUIT_POSE := 2.0        # appuyer une planche contre le cadre
const BRUIT_CLOU := 16.0       # chaque coup de marteau s'entend de la rue
const CLOU_DELAI := 0.9        # secondes entre deux coups de marteau (un coup, un clou)
const CLOU_TORDU := 0.15       # chance qu'un clou se torde sous le marteau d'un débutant : il est perdu
## Ce qui arrache un clou, et les secondes que prend chacun avec cet outil.
## Le pied-de-biche est fait pour ça : il va plus de deux fois plus vite que le dos du marteau.
const ARRACHE := {"marteau": 1.5, "pied_de_biche": 0.65}


## Parmi des points au sol, le rang de celui qui est le plus en face de qui regarde vers "yaw"
## depuis "pos" ; -1 s'il n'y en a aucun. Près d'une porte et d'une fenêtre, on barricade celle
## qu'on vise.
static func most_aimed(pos: Vector3, yaw: float, points: Array) -> int:
	var devant := Vector2(-sin(yaw), -cos(yaw))
	var best := -1
	var mieux := -INF
	for i in points.size():
		var p: Vector3 = points[i]
		var vers := Vector2(p.x - pos.x, p.z - pos.z)
		# Collé dessus, la direction ne veut plus rien dire : on le tient pour visé.
		var face := 1.0 if vers.length() < 0.05 else devant.dot(vers.normalized())
		if face > mieux:
			mieux = face
			best = i
	return best


# Barricader se fait en deux temps, les mains étant ce qu'elles sont : la planche (deux mains)
# se pose d'abord contre la porte ou la fenêtre, puis on la cloue, marteau en main, clou après
# clou. L'état d'une porte ou d'une fenêtre porte pour cela trois valeurs facultatives :
#   posees  : planches appuyées, pas encore clouées (elles ne retiennent rien)
#   clous   : clous déjà enfoncés dans la planche qu'on est en train de fixer
#   arrache : clous déjà arrachés de la planche qu'on est en train de retirer

## Planches appuyées contre elle, pas encore clouées.
static func leaning(s: Dictionary) -> int:
	return int(s.get("posees", 0))


## Vrai s'il reste la place d'une planche de plus (clouées et posées réunies).
static func can_lean(s: Dictionary) -> bool:
	return int(s.get("planches", 0)) + leaning(s) < PLANCHES_MAX


## Appuie une planche contre elle. Renvoie faux s'il n'y a plus de place.
static func lean(s: Dictionary) -> bool:
	if not can_lean(s):
		return false
	s["posees"] = leaning(s) + 1
	return true


## Reprend une planche posée, à la main. Les clous à demi enfoncés y restent : ils sont perdus.
static func take_back(s: Dictionary) -> bool:
	if leaning(s) <= 0:
		return false
	s["posees"] = leaning(s) - 1
	s["clous"] = 0
	return true


## Les planches posées tombent (la porte s'ouvre ou cède). Renvoie combien.
static func drop_leaning(s: Dictionary) -> int:
	var n := leaning(s)
	s["posees"] = 0
	s["clous"] = 0
	return n


## Un coup de marteau sur la planche posée : un clou y passe. "adresse" : facteur de celui qui
## cloue (moins de 1 : il a la main). Renvoie "" (rien à clouer : aucun clou n'est pris),
## "tordu" (le clou est perdu), "clou" (un de plus tient) ou "fixee" (le dernier : la planche
## est clouée, elle compte désormais).
static func drive_nail(s: Dictionary, rng: RandomNumberGenerator, adresse := 1.0) -> String:
	if leaning(s) <= 0:
		return ""
	if rng.randf() < CLOU_TORDU * adresse:
		return "tordu"
	s["clous"] = int(s.get("clous", 0)) + 1
	if int(s["clous"]) < CLOUS_PAR_PLANCHE:
		return "clou"
	s["clous"] = 0
	s["posees"] = leaning(s) - 1
	s["planches"] = int(s.get("planches", 0)) + 1
	return "fixee"


## Vrai si cet objet arrache les clous.
static func pries(type: String) -> bool:
	return ARRACHE.has(type)


## Secondes entre deux coups de marteau, et entre deux clous arrachés avec cet outil.
static func nail_delay(adresse := 1.0) -> float:
	return CLOU_DELAI * clampf(adresse, 0.5, 1.6)


static func pry_delay(outil: String, adresse := 1.0) -> float:
	return float(ARRACHE.get(outil, 1.5)) * clampf(adresse, 0.5, 1.6)


## Arrache un clou d'une planche clouée. Renvoie {} s'il n'y en a pas, sinon {droit (le clou
## ressert), vient (c'était le dernier : la planche est libre)}.
static func pull_nail(s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if int(s.get("planches", 0)) <= 0:
		return {}
	var out := {"droit": rng.randf() < CLOU_REDRESSE, "vient": false}
	s["arrache"] = int(s.get("arrache", 0)) + 1
	if int(s["arrache"]) >= CLOUS_PAR_PLANCHE:
		s["arrache"] = 0
		s["planches"] = int(s["planches"]) - 1
		out["vient"] = true
	return out


## Un coup (d'un mort, d'un joueur) fait sauter une planche clouée. Les clous déjà arrachés
## l'étaient de celle-là : la suivante a encore tous les siens. Renvoie faux s'il n'y en a pas.
static func knock_plank(s: Dictionary) -> bool:
	if int(s.get("planches", 0)) <= 0:
		return false
	s["planches"] = int(s["planches"]) - 1
	s.erase("arrache")
	return true


## Ce que fait la touche d'ouvrage devant une porte fermée ou une fenêtre, d'après son état et
## ce qu'on tient dans les mains ("inv" : l'inventaire, on n'y regarde que les mains) :
##   "poser"     une planche en main, et de la place : on l'appuie contre
##   "clouer"    une planche posée, de quoi frapper en main
##   "reprendre" une planche posée, sans marteau : on la reprend
##   "arracher"  des planches clouées, un outil qui arrache les clous en main
##   ""          rien à y faire avec ça
static func work(s: Dictionary, inv: Array) -> String:
	var planche := false
	var frappe := false
	var arrache := false
	for it: Dictionary in inv:
		if it.get("slot", "") in ["main", "main2"]:
			planche = planche or it["type"] == "planche"
			frappe = frappe or Items.has_tool(it["type"], "frappe")
			arrache = arrache or pries(it["type"])
	if planche and can_lean(s):
		return "poser"
	if leaning(s) > 0:
		return "clouer" if frappe else "reprendre"
	if int(s.get("planches", 0)) > 0 and arrache:
		return "arracher"
	return ""


## Ce qu'on lit pour ce geste (rien de chiffré).
static func work_prompt(geste: String) -> String:
	return {"poser": "[F] Poser la planche contre", "clouer": "[F] Clouer (tenir)", "reprendre": "[F] Reprendre la planche",
		"arracher": "[F] Arracher les clous (tenir)"}.get(geste, "")


## Les mots d'une barricade en cours, à ajouter à ce qu'on lit en la visant ("" s'il n'y a rien).
static func leaning_words(s: Dictionary) -> String:
	match leaning(s):
		0:
			return ""
		1:
			return "une planche posée contre, à clouer"
	return "des planches posées contre, à clouer"


# --- Leur état ---

static func default_state() -> Dictionary:
	return {"etat": "intacte", "planches": 0, "eclats": false, "rideau": false}


## L'état d'une fenêtre : celui retenu dans "etats" si elle a changé, sinon intacte.
static func state(etats: Dictionary, id: int) -> Dictionary:
	return etats[id] if etats.has(id) else default_state()


## Vrai si un corps peut y passer : ouverte ou brisée, et sans planche.
static func passable(s: Dictionary) -> bool:
	return s["etat"] != "intacte" and int(s["planches"]) == 0


## Vrai si le regard est arrêté : rideau tiré, ou trois planches jointives.
static func blocks_sight(s: Dictionary) -> bool:
	return bool(s["rideau"]) or int(s["planches"]) >= PLANCHES_MAX


## Vrai s'il reste une vitre entière qui arrête les coups (fermée, non brisée).
static func has_glass(s: Dictionary) -> bool:
	return s["etat"] == "intacte"


## La vitre casse. Renvoie faux si elle l'était déjà.
static func smash(s: Dictionary) -> bool:
	if s["etat"] == "brisee":
		return false
	s["etat"] = "brisee"
	s["eclats"] = true
	return true


## Les mots qui la décrivent (pour l'invite à l'écran : rien de chiffré).
static func describe(s: Dictionary) -> String:
	var mots := "Fenêtre"
	match s["etat"]:
		"ouverte":
			mots = "Fenêtre ouverte"
		"brisee":
			mots = "Fenêtre brisée, hérissée de verre" if s["eclats"] else "Fenêtre brisée"
	match int(s["planches"]):
		0:
			pass
		1:
			mots += ", une planche en travers"
		2:
			mots += ", deux planches en travers"
		_:
			mots += ", barricadée"
	if leaning(s) > 0:
		mots += ", " + leaning_words(s)
	if s["rideau"]:
		mots += ", rideau tiré"
	return mots


# --- Murs percés ---

## Découpe un mur [taille, centre] autour des fenêtres qui s'y trouvent : ce qui reste de mur
## (pleins, allèges sous les fenêtres, linteaux au-dessus), en volumes [taille, centre].
## "ecart" : distance tolérée entre l'axe du volume et celui du mur (un enduit posé contre le mur).
static func split_wall(size: Vector3, centre: Vector3, fenetres: Array, ecart := 0.05) -> Array:
	var le_long := "x" if size.x >= size.z else "z"
	var demi := (size.x if le_long == "x" else size.z) / 2.0
	var t0 := (centre.x if le_long == "x" else centre.z) - demi
	var t1 := t0 + demi * 2.0
	var trous := []
	for w: Dictionary in fenetres:
		if w["le_long"] != le_long:
			continue
		var p: Vector3 = w["pos"]
		var travers := absf(p.z - centre.z) if le_long == "x" else absf(p.x - centre.x)
		var t := p.x if le_long == "x" else p.z
		var l := float(w["l"]) / 2.0
		if travers < ecart and t - l >= t0 - 0.001 and t + l <= t1 + 0.001:
			trous.append([t - l, t + l, float(w["y0"]), float(w["y0"]) + float(w["h"])])
	if trous.is_empty():
		return [[size, centre]]
	trous.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out := []
	var bas := centre.y - size.y / 2.0
	var haut := centre.y + size.y / 2.0
	var t := t0
	for trou: Array in trous:
		_piece(out, size, centre, le_long, t, trou[0], bas, haut)
		_piece(out, size, centre, le_long, trou[0], trou[1], bas, trou[2])
		_piece(out, size, centre, le_long, trou[0], trou[1], trou[3], haut)
		t = trou[1]
	_piece(out, size, centre, le_long, t, t1, bas, haut)
	return out


static func _piece(out: Array, size: Vector3, centre: Vector3, le_long: String, a: float, b: float, y0: float, y1: float) -> void:
	if b - a < 0.01 or y1 - y0 < 0.01:
		return
	if le_long == "x":
		out.append([Vector3(b - a, y1 - y0, size.z), Vector3((a + b) / 2.0, (y0 + y1) / 2.0, centre.z)])
	else:
		out.append([Vector3(size.x, y1 - y0, b - a), Vector3(centre.x, (y0 + y1) / 2.0, (a + b) / 2.0)])


# --- Construction de la liste ---

static func _build() -> void:
	var out := []
	_by_id = {}
	_by_building = {}
	_cases = {}
	var rues := {}
	for b: Dictionary in Layout.buildings():
		var zone: String = b["zone"]
		if not rues.has(zone):
			rues[zone] = _rects(Layout.street_solids(zone))
		var gene_dedans := _rects(Layout.partitions(b))
		for f: Dictionary in Layout.furniture(b):
			gene_dedans.append(_rect(f["size"], f["pos"]))
		var liste := []
		var prises := []
		var rang := 0
		for cand: Array in _candidates(b):
			var id := int(b["id"]) * PAR_BATIMENT + rang
			rang += 1
			var w := _fit(b, cand, gene_dedans, rues[zone], prises)
			if w.is_empty():
				continue
			w["id"] = id
			w["building"] = int(b["id"])
			liste.append(w)
			out.append(w)
			_by_id[id] = w
			var p: Vector3 = w["pos"]
			var cle := Vector2i(int(floor(p.x / CASE)), int(floor(p.z / CASE)))
			if not _cases.has(cle):
				_cases[cle] = []
			_cases[cle].append(w)
		_by_building[int(b["id"])] = liste
	_all = out


## Les fenêtres prévues pour un bâtiment, là où l'habillage les dessinait : [mur, t, l, y0, h].
## "mur" : 0 façade, 1 fond, 2 côté ouest (x petit), 3 côté est ; "t" : x ou z dans le monde.
static func _candidates(b: Dictionary) -> Array:
	var c: Vector3 = b["c"]
	var w: float = b["w"]
	var d: float = b["d"]
	var out := []
	if b.has("plan"):
		var genre: String = b["kind"]
		if genre in ["entrepot", "usine"]:
			return out    # des impostes sous le toit : personne n'y passe
		var vitrine: bool = genre in ["magasin", "superette", "pharmacie", "quincaillerie", "bar", "garage"]
		var porte: float = Towns.PLANS[b["plan"]]["porte"]
		var n := maxi(1, int(w / (3.6 if vitrine else 3.0)))
		for i in n:
			var u := w * (float(i) + 0.5) / float(n)
			if absf(u - porte) < (2.0 if vitrine else 1.5):
				continue
			var x := Towns.monde(b, u, 0.0).x
			out.append([0, x, 2.2, 0.6, 1.5] if vitrine else [0, x, 1.0, 1.0, 1.2])
		n = maxi(1, int(w / 3.4))
		for i in n:
			# Un commerce a souvent un fond aveugle (réserve) : une fenêtre sur deux, sans hasard.
			if vitrine and (int(b["id"]) + i) % 2 == 0:
				continue
			out.append([1, Towns.monde(b, w * (float(i) + 0.5) / float(n), 0.0).x, 1.0, 1.0, 1.2])
		var m := maxi(1, int(d / 4.0))
		for i in m:
			var z := Towns.monde(b, 0.0, d * (float(i) + 0.5) / float(m)).z
			out.append([2, z, 1.0, 1.0, 1.2])
			out.append([3, z, 1.0, 1.0, 1.2])
		return out
	if int(b["id"]) < 6:
		# Une maison du lotissement : deux fenêtres en façade, une au fond, une par pignon.
		out.append([0, c.x - 2.3, 1.1, 0.95, 1.2])
		out.append([0, c.x + 2.3, 1.1, 0.95, 1.2])
		out.append([1, c.x - 2.1, 1.0, 0.95, 1.2])
		out.append([2, c.z + _offset(int(b["id"]), 2), 1.0, 0.95, 1.2])
		out.append([3, c.z + _offset(int(b["id"]), 3), 1.0, 0.95, 1.2])
		return out
	# Les bâtiments simples (station des eaux, épicerie du lotissement).
	var n := maxi(1, int(w / 3.5))
	for i in n:
		var x := c.x - w / 2.0 + w * (float(i) + 0.5) / float(n)
		out.append([1, x, 1.1, 1.05, 1.1])
		if absf(x - c.x) > Layout.DOOR_W / 2.0 + 0.9:
			out.append([0, x, 1.1, 1.05, 1.1])
	var m := maxi(1, int(d / 3.5))
	for i in m:
		var z := c.z - d / 2.0 + d * (float(i) + 0.5) / float(m)
		out.append([2, z, 1.1, 1.05, 1.1])
		out.append([3, z, 1.1, 1.05, 1.1])
	return out


## Un décalage fixe entre -1 et 1 m, propre à chaque maison et à chaque mur.
static func _offset(building_id: int, mur: int) -> float:
	return float((building_id * 7 + mur * 13) % 9) * 0.25 - 1.0


## Place une fenêtre prévue : là où elle est dessinée si rien ne gêne, sinon un peu plus loin
## le long du mur. {} si elle ne tient nulle part (meuble, cloison, porte, clôture, voisin).
static func _fit(b: Dictionary, cand: Array, gene_dedans: Array, gene_dehors: Array, prises: Array) -> Dictionary:
	var c: Vector3 = b["c"]
	var dir: float = b["dir"]
	var w: float = b["w"]
	var d: float = b["d"]
	var mur := int(cand[0])
	var l: float = cand[2]
	var le_long := "x" if mur < 2 else "z"
	var n := Vector3(0, 0, dir)
	var fixe := c.z + dir * d / 2.0
	match mur:
		1:
			n = Vector3(0, 0, -dir)
			fixe = c.z - dir * d / 2.0
		2:
			n = Vector3(-1, 0, 0)
			fixe = c.x - w / 2.0
		3:
			n = Vector3(1, 0, 0)
			fixe = c.x + w / 2.0
	var milieu := c.x if le_long == "x" else c.z
	var demi := (w if le_long == "x" else d) / 2.0 - l / 2.0 - 0.45
	var porte_x := c.x + float(b.get("px", 0.0))
	for decalage: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6]:
		var t: float = snappedf(float(cand[1]) + decalage, 0.01)
		if absf(t - milieu) > demi:
			continue
		if mur == 0 and absf(t - porte_x) < l / 2.0 + Layout.DOOR_W / 2.0 + 0.3:
			continue
		var pos := Vector3(t, 0.0, fixe) if le_long == "x" else Vector3(fixe, 0.0, t)
		var libre := true
		for autre: Array in prises:
			if int(autre[0]) == mur and absf(float(autre[1]) - t) < (l + float(autre[2])) / 2.0 + 0.5:
				libre = false
		if not libre:
			continue
		# Dedans, la place de poser les pieds ; dehors aussi.
		var dedans := _zone_libre(pos, n, le_long, l, -1.0)
		var dehors := _zone_libre(pos, n, le_long, l, 1.0)
		if _touche(dedans, gene_dedans) or _touche(dehors, gene_dehors):
			continue
		var voisin := false
		for autre: Dictionary in Layout.buildings():
			if int(autre["id"]) != int(b["id"]) and autre["zone"] == b["zone"] and Layout.inside(autre, pos + n * 0.7, 0.45):
				voisin = true
				break
		if voisin:
			continue
		prises.append([mur, t, l])
		return {"pos": pos, "n": n, "le_long": le_long, "l": l, "y0": float(cand[3]), "h": float(cand[4])}
	return {}


## Le rectangle (x, z) où l'on se tient devant la fenêtre, d'un côté du mur.
static func _zone_libre(pos: Vector3, n: Vector3, le_long: String, l: float, cote: float) -> Rect2:
	var a := pos + n * (cote * (Layout.WALL / 2.0 + 0.02))
	var b := pos + n * (cote * (RECUL + 0.35))
	if le_long == "x":
		return Rect2(pos.x - l / 2.0 - 0.05, minf(a.z, b.z), l + 0.1, absf(b.z - a.z))
	return Rect2(minf(a.x, b.x), pos.z - l / 2.0 - 0.05, absf(b.x - a.x), l + 0.1)


static func _rect(size: Vector3, pos: Vector3) -> Rect2:
	return Rect2(pos.x - size.x / 2.0, pos.z - size.z / 2.0, size.x, size.z)


static func _rects(boites: Array) -> Array:
	var out := []
	for s: Array in boites:
		out.append(_rect(s[0], s[1]))
	return out


static func _touche(zone: Rect2, rects: Array) -> bool:
	for r: Rect2 in rects:
		if zone.intersects(r):
			return true
	return false
