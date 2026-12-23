extends RefCounted
## La faune sauvage : chevreuils et lapins dans la forêt, rats autour des maisons, corbeaux qui
## se posent sur les morts. Règles pures, sans nœud : ce qu'est chaque bête, où elle vit, ce qui
## l'effraie et où elle fuit. La population (sim/population.gd) les fait vivre, l'hôte
## (server.gd) les fait mourir sous les balles et les coups ; l'habillage est dans bete.gd.
##
## Une bête ne se bat pas et ne mord pas : elle fuit. Tuée, elle devient un objet (« depouille ») :
## un lapin, un rat, un corbeau se ramassent et se dépècent ; un chevreuil, trop lourd, se
## dépèce sur place. Les morts ne s'en prennent pas aux bêtes.
##
## Fiche d'une bête (en plus de celle de tout personnage) :
##   gite   : le coin où elle vit et revient (un carcasse pour un corbeau)
##   attente: secondes de jeu avant de bouger de nouveau ; peur : comme un animal de compagnie
##   effroi : d'où venait le dernier coup de feu (fuir à l'opposé)

const Forest := preload("res://scripts/sim/forest.gd")
const Layout := preload("res://scripts/layout.gd")
const Clock := preload("res://scripts/sim/clock.gd")

const KINDS := ["chevreuil", "lapin", "rat", "corbeau"]

## hp : points de vie ; pas : allure tranquille (m/s) ; fuite : allure de fuite ; alerte : distance
## à laquelle un vivant debout la fait fuir (accroupi : alerte_bas) ; morts : distance à laquelle un
## mort la fait fuir (0 : elle ne les craint pas) ; loin : jusqu'où elle fuit ; erre : rayon autour
## de son gîte ; rayon, haut : sa taille pour les balles ; depouille : l'objet qu'elle devient.
const ESPECES := {
	"chevreuil": {"hp": 45.0, "pas": 1.0, "fuite": 9.0, "alerte": 32.0, "alerte_bas": 15.0, "morts": 16.0,
		"loin": 55.0, "erre": 22.0, "rayon": 0.35, "haut": 1.05, "depouille": "chevreuil"},
	"lapin": {"hp": 8.0, "pas": 0.6, "fuite": 7.0, "alerte": 11.0, "alerte_bas": 5.0, "morts": 7.0,
		"loin": 16.0, "erre": 7.0, "rayon": 0.16, "haut": 0.3, "depouille": "lapin"},
	"rat": {"hp": 4.0, "pas": 0.5, "fuite": 3.5, "alerte": 4.5, "alerte_bas": 2.2, "morts": 0.0,
		"loin": 7.0, "erre": 5.0, "rayon": 0.12, "haut": 0.12, "depouille": "rat"},
	"corbeau": {"hp": 5.0, "pas": 0.35, "fuite": 8.0, "alerte": 14.0, "alerte_bas": 8.0, "morts": 5.0,
		"loin": 40.0, "erre": 4.0, "rayon": 0.2, "haut": 0.45, "depouille": "corbeau"},
}

## Combien la vallée en porte. Les rats prolifèrent après la chute (on ne ramasse plus rien, les
## morts traînent dehors) ; les corbeaux viennent avec les morts.
const CHEVREUILS := 24
const LAPINS := 36
const RATS_AVANT := 14
const RATS_PAR_JOUR := 6
const RATS_MAX := 44
const CORBEAUX_AVANT := 4
const CORBEAUX_PAR_CORPS := 0.5
const CORBEAUX_MAX := 18
const LOIN_DES_JOUEURS := 75.0   # une bête qui arrive (naissance, nouvelle bande) le fait hors de vue
const PENSE_PRES := 15.0          # près d'un joueur, elle guette toutes les demi-secondes (temps de jeu)
const PENSE_LOIN := 300.0
const PRES := 90.0
const PERCHE := 6.0               # hauteur de vol d'un corbeau
const VIANDE_CHEVREUIL := 6       # morceaux qu'on tire d'un chevreuil
const NEZ := {"chevreuil": 38.0, "lapin": 9.0}   # distance à laquelle le vent lui porte une odeur d'homme
const GOUTTE := 3.5              # blessée, elle laisse une goutte de sang tous les trois ou quatre mètres
const SAIGNE := 0.03              # une bête blessée perd, par seconde réelle, cette part des dégâts reçus


static func is_wild(kind: String) -> bool:
	return ESPECES.has(kind)


static func spec(kind: String) -> Dictionary:
	return ESPECES.get(kind, {})


## Une bête blessée qui a fui saigne : elle va tomber plus loin, dans la direction de sa fuite.
## "dt" en secondes de jeu. Rend vrai quand elle en meurt.
static func bleed(a: Dictionary, dt: float) -> bool:
	var s := float(a.get("saigne", 0.0))
	if s <= 0.0 or a["mode"] == "dead":
		return false
	a["hp"] = float(a["hp"]) - s * dt / Clock.SCALE
	return float(a["hp"]) <= 0.0


# --- Où elles vivent ---

## Un coin de forêt (ni route, ni rivière, ni lieu habité), tiré par « rng ». Vector3.INF si
## rien ne convient après quelques essais. "loin_de" : positions à éviter (les joueurs).
static func forest_spot(rng: RandomNumberGenerator, loin_de: Array = [], pres_de := Vector3.INF, rayon := 0.0) -> Vector3:
	for essai in 40:
		var p: Vector3
		if pres_de != Vector3.INF:
			p = pres_de + Vector3(rng.randf_range(-rayon, rayon), 0.0, rng.randf_range(-rayon, rayon))
		else:
			var cote := -1.0 if rng.randf() < 0.5 else 1.0
			p = Vector3(rng.randf_range(-Layout.WORLD_X + 15.0, Layout.WORLD_X - 15.0), 0.0,
				cote * rng.randf_range(Forest.VERGE + 10.0, Forest.LIMIT_Z - 6.0))
		if not Forest.in_valley(p.x, p.z) or absf(p.z) > Forest.LIMIT_Z - 4.0 or absf(p.z) < Forest.VERGE + 2.0:
			continue
		if not Forest.in_forest(p) or Forest.in_water(p) or Forest.near_water(p, 1.0):
			continue
		if _trop_pres(p, loin_de, LOIN_DES_JOUEURS):
			continue
		return Forest.free_spot(p, 0.4)
	return Vector3.INF


## Le pas de porte d'un bâtiment, un peu de côté : là où traînent les rats.
static func rat_spot(rng: RandomNumberGenerator, loin_de: Array = []) -> Vector3:
	var bats := Layout.buildings()
	for essai in 20:
		var b: Dictionary = bats[rng.randi() % bats.size()]
		var p := Layout.doorstep(b, rng.randf_range(0.8, 2.5))
		p.x += rng.randf_range(-2.5, 2.5)
		if not Layout.building_at(p).is_empty() or _trop_pres(p, loin_de, LOIN_DES_JOUEURS * 0.6):
			continue
		return p
	return Vector3.INF


static func _trop_pres(p: Vector3, loin_de: Array, d: float) -> bool:
	for q: Vector3 in loin_de:
		if absf(q.x - p.x) < d and absf(q.z - p.z) < d:
			return true
	return false


## Les bêtes du premier jour : [{kind, pos}], toujours les mêmes pour une graine.
static func plan(graine: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = graine ^ 0x5A17FA
	var out := []
	# Les chevreuils vont par deux ou trois.
	var n := 0
	while n < CHEVREUILS:
		var centre := forest_spot(rng)
		if centre == Vector3.INF:
			break
		for i in mini(rng.randi_range(1, 3), CHEVREUILS - n):
			var p := forest_spot(rng, [], centre, 6.0)
			if p != Vector3.INF:
				out.append({"kind": "chevreuil", "pos": p})
				n += 1
	for i in LAPINS:
		var p := forest_spot(rng)
		if p != Vector3.INF:
			out.append({"kind": "lapin", "pos": p})
	for i in RATS_AVANT:
		var p := rat_spot(rng)
		if p != Vector3.INF:
			out.append({"kind": "rat", "pos": p})
	for i in CORBEAUX_AVANT:
		var p := forest_spot(rng)
		if p != Vector3.INF:
			out.append({"kind": "corbeau", "pos": p})
	return out


## Combien la vallée devrait en porter aujourd'hui. "jours" : jours depuis l'annonce (0 avant) ;
## "corps" : morts qui gisent dehors.
static func target(kind: String, jours: float, corps: int) -> int:
	match kind:
		"chevreuil":
			return CHEVREUILS
		"lapin":
			return LAPINS
		"rat":
			return mini(RATS_MAX, RATS_AVANT + int(jours * RATS_PAR_JOUR))
		"corbeau":
			return mini(CORBEAUX_MAX, CORBEAUX_AVANT + int(corps * CORBEAUX_PAR_CORPS))
	return 0


## Heures de jeu entre deux arrivées quand une espèce manque : les lapins et les rats se
## refont vite, les chevreuils lentement, les corbeaux viennent dès qu'il y a à manger.
static func renouvelle(kind: String) -> float:
	return {"chevreuil": 30.0, "lapin": 8.0, "rat": 3.0, "corbeau": 1.5}.get(kind, 24.0)


# --- Ce qu'elles font ---

## Ce qui l'effraie, à cette distance au plus : rend {pos, d} du plus proche, ou {}.
## "vivants" : [{pos, bas}] (bas : accroupi) ; "morts" : positions des morts debout alentour.
## "vent" : vers où il souffle. Un vivant immobile ("vite", en m/s) passe pour une souche, celui
## qui court s'entend ; et de sous le vent, on le sent avant de le voir.
static func threat(a: Dictionary, vivants: Array, morts: Array, vent := Vector2.ZERO) -> Dictionary:
	var s := spec(a["kind"])
	var pos: Vector3 = a["pos"]
	var best := {}
	var dmin := INF
	for v: Dictionary in vivants:
		var p: Vector3 = v["pos"]
		var d := Vector2(p.x - pos.x, p.z - pos.z).length()
		var portee: float = s["alerte_bas"] if v.get("bas", false) else s["alerte"]
		portee *= gait(float(v.get("vite", 1.5)))
		if NEZ.has(a["kind"]) and vent != Vector2.ZERO and d > 0.1:
			var porte := vent.dot(Vector2(pos.x - p.x, pos.z - p.z) / d)    # 1 : son odeur va droit sur elle
			if porte > 0.5:
				portee = maxf(portee, float(NEZ[a["kind"]]) * porte)
			elif porte < -0.5:
				portee *= 0.8
		if d < portee and d < dmin:
			dmin = d
			best = {"pos": p, "d": d}
	var pm := float(s["morts"])
	if pm > 0.0:
		for p: Vector3 in morts:
			var d := Vector2(p.x - pos.x, p.z - pos.z).length()
			if d < pm and d < dmin:
				dmin = d
				best = {"pos": p, "d": d}
	return best


static func gait(vite: float) -> float:
	if vite < 0.3:
		return 0.5
	return 1.0 if vite < 2.8 else (1.15 if vite < 4.5 else 1.35)


## Combien elle bouge à cette heure : chevreuils et lapins sortent à l'aube et au crépuscule,
## et restent couchés sous le couvert au milieu du jour.
static func activity(kind: String, heure: float) -> float:
	if kind == "rat":
		return 1.0 if heure < 7.0 or heure > 18.0 else 0.4
	if kind == "corbeau":
		return 0.1 if heure < 6.5 or heure > 19.5 else 1.0
	if (heure >= 5.5 and heure < 9.5) or (heure >= 16.5 and heure < 21.0):
		return 1.0
	return 0.25 if heure >= 9.5 and heure < 16.5 else 0.6


## Décide ce qu'elle fait maintenant : fuir, errer autour de son gîte, brouter. Change "mode",
## "but", "allure" ; rend "fuit" si elle vient de détaler (pour le bruit), sinon "".
static func decide(a: Dictionary, menace: Dictionary, rng: RandomNumberGenerator, dt: float, heure := 8.0) -> String:
	var s := spec(a["kind"])
	var pos: Vector3 = a["pos"]
	var corbeau: bool = a["kind"] == "corbeau"
	var fuyait: bool = a["mode"] in ["flee", "fly"]
	# Un coup de feu entendu : elle fuit à l'opposé, même sans rien voir.
	if menace.is_empty() and float(a.get("peur", 0.0)) > 40.0 and a.has("effroi"):
		menace = {"pos": a["effroi"], "d": 0.0}
		a["peur"] = 0.0
	if not menace.is_empty():
		var loin := pos - (menace["pos"] as Vector3)
		loin.y = 0.0
		if loin.length() < 0.05:
			loin = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
		# Un peu de travers, comme un vrai lièvre : pas toujours tout droit.
		var dir := loin.normalized().rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
		a["but"] = keep_home(a, pos + dir * float(s["loin"]))
		a["mode"] = "fly" if corbeau else "flee"
		a["allure"] = "course"
		a["attente"] = rng.randf_range(20.0, 60.0)
		return "" if fuyait else "fuit"
	var arrive := Vector2(pos.x - (a["but"] as Vector3).x, pos.z - (a["but"] as Vector3).z).length() < 0.6
	if fuyait and not arrive:
		return ""
	if fuyait and arrive and corbeau:
		# Posé plus loin : il y reste un moment, puis revient vers son gîte (sa carcasse).
		a["mode"] = "idle"
		a["attente"] = rng.randf_range(300.0, 900.0)
		return ""
	a["attente"] = float(a.get("attente", 0.0)) - dt
	if a["mode"] == "walk" and not arrive:
		return ""
	if a["mode"] in ["walk", "flee"]:
		a["mode"] = "idle"    # arrivée : elle broute, flaire, picore
	if float(a["attente"]) > 0.0:
		return ""
	var gite: Vector3 = a.get("gite", pos)
	var erre := float(s["erre"])
	if corbeau and Vector2(pos.x - gite.x, pos.z - gite.z).length() > erre * 3.0:
		a["but"] = gite + Vector3(rng.randf_range(-1.5, 1.5), 0.0, rng.randf_range(-1.5, 1.5))
		a["mode"] = "fly"
		a["allure"] = "course"
		a["attente"] = rng.randf_range(60.0, 240.0)
		return ""
	var p := gite + Vector3(rng.randf_range(-erre, erre), 0.0, rng.randf_range(-erre, erre))
	a["but"] = keep_home(a, p)
	a["mode"] = "walk"
	a["allure"] = "marche"
	a["attente"] = (rng.randf_range(60.0, 400.0) if a["kind"] != "rat" else rng.randf_range(20.0, 120.0)) / activity(a["kind"], heure)
	return ""


## Garde un but là où l'espèce peut aller : dans la vallée, hors de l'eau ; les bêtes des bois
## ne traversent pas la route et ne s'aventurent pas dans les lieux habités, les rats restent
## dehors, au pied des murs.
static func keep_home(a: Dictionary, p: Vector3) -> Vector3:
	var pos: Vector3 = a["pos"]
	var lim := Forest.LIMIT_Z - 5.0
	p = Vector3(clampf(p.x, -Layout.WORLD_X + 5.0, Layout.WORLD_X - 5.0), 0.0, clampf(p.z, -lim, lim))
	match a["kind"]:
		"chevreuil", "lapin":
			# Du même côté de la route qu'elle, à l'écart des maisons et de l'eau.
			var cote := signf(pos.z) if absf(pos.z) > 0.5 else 1.0
			p.z = cote * clampf(absf(p.z), Forest.VERGE + 3.0, lim)
			if Forest.in_water(p) or Forest.near_water(p, 1.0) or not Forest.in_forest(p):
				return Vector3(pos.x, 0.0, pos.z)
		"rat":
			if not Layout.building_at(p).is_empty():
				return Vector3(pos.x, 0.0, pos.z)
	return p


## Vitesse en mètres par seconde (réelles) dans ce mode.
static func speed(a: Dictionary) -> float:
	var s := spec(a["kind"])
	if a["mode"] in ["flee", "fly"]:
		return float(s["fuite"])
	if a["mode"] == "walk":
		return float(s["pas"])
	return 0.0
