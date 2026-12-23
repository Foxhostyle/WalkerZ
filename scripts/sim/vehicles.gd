extends RefCounted
## Les voitures garées, quand on les conduit. Ici seulement les règles ; l'hôte les applique
## (server.gd), déplace la voiture dans le monde (world.gd) et décide seul de sa position.
##
## La fiche d'une voiture (seulement celles auxquelles on a touché) :
##   pos, yaw  : le centre de son volume et son cap (l'avant regarde vers -z, tourné de "yaw")
##   v         : sa vitesse (m/s, négative en marche arrière)
##   etat      : la mécanique, de 1 (saine) à 0 (morte)
##   batterie  : de 1 (pleine) à 0 (à plat)
##   marche    : vrai si le moteur tourne ; fils : vrai si les fils du contact ont été dénudés
##   occ       : {siège (0 : volant, 1 à 3 : passagers) -> id réseau}
##   alarme    : heure du jeu à laquelle son alarme se taira ; sonne : elle a déjà été déclenchée
##   jauge     : ce que dit l'aiguille d'essence (0 à 4), pour ceux qui sont à bord
## L'essence est celle qu'on siphonne (autonomie.reservoirs, en unités : un bidon en contient deux).
## Rien de tout cela ne se montre en chiffres : describe() le dit en mots.

const Locks := preload("res://scripts/sim/locks.gd")

const LONG := 4.2
const LARGE := 1.8
const HAUT := 1.4
const SIEGES := [Vector3(-0.4, 0.0, -0.25), Vector3(0.4, 0.0, -0.25), Vector3(-0.4, 0.0, 0.75), Vector3(0.4, 0.0, 0.75)]
const PLANCHER := 0.12         # hauteur des pieds de celui qui est assis
const PORTEE := 1.6            # distance à la carrosserie pour monter, faire le plein

const V_MAX := 14.0            # m/s sur la chaussée, mécanique saine (50 km/h)
const V_ARRIERE := 4.0
const V_HORS_ROUTE := 0.4      # part de l'allure qui reste dans l'herbe et sous les arbres
const ACCEL := 3.2
const FREIN := 9.0
const ROULE := 1.4             # ce que la voiture perd d'elle-même, pied levé (m/s²)
const EMPATTEMENT := 2.6
const BRAQUAGE := 0.5          # angle des roues, volant à fond (rad)

const RESERVOIR := 6.0         # unités : trois bidons
const PAR_METRE := 1.0 / 800.0 # une unité fait huit cents mètres : la vallée en fait deux mille
const RALENTI := 1.0 / (4.0 * 3600.0)   # … ou quatre heures de jeu au ralenti (par seconde de jeu)
const BRUIT_RALENTI := 28.0    # un moteur qui tourne s'entend à cette distance
const BRUIT_PAR_MS := 2.5      # … et de plus loin à mesure qu'il va vite (63 m à fond)
const BATTERIE_HEURES := 2.0   # heures de jeu de route pour recharger une batterie à plat

const DEMARREUR := 0.03        # ce qu'un coup de démarreur prend à la batterie
const BATTERIE_MIN := 0.06     # en dessous, pas même un clic
const PANNE := 0.12            # en dessous, le moteur est mort
const PANNES := 0.12           # part des voitures garées dont le moteur est mort
const A_PLAT := 0.15           # part des voitures garées dont la batterie est à plat
const FILS_BASE := 0.04        # chance de réussir à dénuder les bons fils, sans rien y connaître
const FILS_SAVOIR := 0.6       # … ajoutée à pleine maîtrise de la mécanique
const FILS_SECONDES := 3.0     # secondes (réelles) par essai
const FILS_BRUIT := 3.0

const CHOC_SEUIL := 2.5        # m/s : en dessous, un pare-chocs encaisse
const CHOC_ETAT := 0.08        # mécanique perdue par m/s au-delà du seuil
const CHOC_CORPS := 6.0        # m/s : au-delà, ceux qui sont à bord sont blessés
const CHOC_BLESSURE := 5.0     # points de vie perdus par m/s au-delà
const HEURT_SEUIL := 3.0       # m/s : en dessous, un mort arrête la voiture
const HEURT_DEGATS := 13.0     # dégâts à un mort par m/s
const HEURT_ETAT := 0.03       # mécanique perdue par mort heurté
const HEURT_FREIN := 0.92      # part de la vitesse qui reste après en avoir heurté un

const ALARME_PART := 0.4       # part des voitures fermées à clé qui ont une alarme
const ALARME_MINUTES := 20.0   # minutes de jeu avant qu'elle se taise
const ALARME_BATTERIE := 0.2   # ce qu'elle prend à la batterie si on la laisse hurler jusqu'au bout
const ALARME_BRUIT := 100.0
const ANCIENNES := 0.3        # part des voitures d'avant l'antidémarrage : celles que les fils font partir

const JAUGE := ["L'aiguille d'essence est au fond.", "L'aiguille d'essence est dans le rouge.", "Il reste un quart du réservoir.",
	"Le réservoir est à moitié.", "Le réservoir est presque plein."]


## Ce qu'est une voiture garée à laquelle personne n'a touché. "f" : sa place dans le plan
## (Layout.vehicles : pos, yaw). Une partie ne démarrera jamais : moteur mort ou batterie à plat.
static func initial(key: int, f: Dictionary, graine: int) -> Dictionary:
	var meca := Locks.chance(key, graine, 101)
	var batterie := Locks.chance(key, graine, 103)
	return {
		"pos": f["pos"], "yaw": float(f.get("yaw", 0.0)), "v": 0.0,
		"etat": 0.0 if meca < PANNES else lerpf(0.55, 1.0, Locks.chance(key, graine, 107)),
		"batterie": 0.0 if batterie < A_PLAT else lerpf(0.5, 1.0, Locks.chance(key, graine, 109)),
		"marche": false, "fils": false, "occ": {}, "ancienne": Locks.chance(key, graine, 139) < ANCIENNES,
	}


## Seules les voitures garées se conduisent : les épaves ont brûlé, l'ambulance est restée là.
static func drivable(genre: String) -> bool:
	return genre == "voiture"


static func forward(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


## Le volume qu'elle occupe au sol, aligné sur les axes du monde, pour ce cap.
static func footprint(yaw: float) -> Vector3:
	var c := absf(cos(yaw))
	var s := absf(sin(yaw))
	return Vector3(LARGE * c + LONG * s, HAUT, LARGE * s + LONG * c)


## Ce qu'on en vise et fouille, là où elle est : {type, size, pos}.
static func volume(car: Dictionary, genre := "voiture") -> Dictionary:
	return {"type": genre, "size": footprint(float(car["yaw"])), "pos": car["pos"]}


## Là où se tiennent les pieds de celui qui occupe ce siège.
static func seat_pos(car: Dictionary, siege: int) -> Vector3:
	var p: Vector3 = car["pos"]
	var o: Vector3 = SIEGES[clampi(siege, 0, SIEGES.size() - 1)]
	return Vector3(p.x, PLANCHER, p.z) + Basis(Vector3.UP, float(car["yaw"])) * o


## Là où l'on pose le pied en descendant : à côté de sa portière.
static func exit_pos(car: Dictionary, siege: int) -> Vector3:
	var p: Vector3 = car["pos"]
	var o: Vector3 = SIEGES[clampi(siege, 0, SIEGES.size() - 1)]
	return Vector3(p.x, 0.2, p.z) + Basis(Vector3.UP, float(car["yaw"])) * Vector3(signf(o.x) * (LARGE / 2.0 + 0.6), 0.0, o.z)


## Le siège de ce joueur, ou -1.
static func seat_of(car: Dictionary, peer: int) -> int:
	var occ: Dictionary = car.get("occ", {})
	for siege in occ:
		if int(occ[siege]) == peer:
			return int(siege)
	return -1


## Le premier siège libre (le volant d'abord), ou -1 : on monte à quatre au plus.
static func free_seat(car: Dictionary) -> int:
	var occ: Dictionary = car.get("occ", {})
	for siege in SIEGES.size():
		if not occ.has(siege):
			return siege
	return -1


## Vrai si ce point (au sol) est sous la carrosserie, élargie de "marge".
static func covers(car: Dictionary, point: Vector3, marge := 0.0) -> bool:
	var p: Vector3 = car["pos"]
	var loc := Basis(Vector3.UP, -float(car["yaw"])) * Vector3(point.x - p.x, 0.0, point.z - p.z)
	return absf(loc.x) <= LARGE / 2.0 + marge and absf(loc.z) <= LONG / 2.0 + marge


## Distance (à plat) d'un point à la carrosserie.
static func distance(car: Dictionary, point: Vector3) -> float:
	var p: Vector3 = car["pos"]
	var loc := Basis(Vector3.UP, -float(car["yaw"])) * Vector3(point.x - p.x, 0.0, point.z - p.z)
	return Vector2(maxf(0.0, absf(loc.x) - LARGE / 2.0), maxf(0.0, absf(loc.z) - LONG / 2.0)).length()


# --- Le contact ---

## Tourner la clé (ou frotter les fils dénudés). Chaque essai tire sur la batterie.
## Renvoie {ok, mot}. "essence" : ce qu'il reste dans le réservoir.
static func ignite(car: Dictionary, essence: float, rng: RandomNumberGenerator) -> Dictionary:
	if float(car["batterie"]) < BATTERIE_MIN:
		return {"ok": false, "mot": "Rien. Pas même un clic : la batterie est à plat."}
	car["batterie"] = maxf(0.0, float(car["batterie"]) - DEMARREUR)
	if float(car["etat"]) < PANNE:
		return {"ok": false, "mot": "Le démarreur tourne dans le vide. Ce moteur-là ne repartira pas."}
	if essence <= 0.0:
		return {"ok": false, "mot": "Le démarreur tourne, le moteur ne prend pas. L'aiguille d'essence est au fond."}
	# Une mécanique fatiguée, une batterie faible : il faut parfois s'y reprendre.
	var chance := clampf(0.35 + 0.65 * float(car["etat"]), 0.0, 1.0) * clampf(0.5 + float(car["batterie"]), 0.0, 1.0)
	if rng.randf() >= chance:
		return {"ok": false, "mot": "Le moteur tousse et cale."}
	car["marche"] = true
	return {"ok": true, "mot": "Le moteur démarre."}


## Dénuder les fils sous le volant et chercher les bons : sans rien y connaître, on y passe
## la nuit. "niveau" : le savoir-faire « mécanique », de 0 à 1. Renvoie {ok, mot}.
static func hotwire(car: Dictionary, niveau: float, rng: RandomNumberGenerator) -> Dictionary:
	if not car.get("ancienne", true):
		return {"ok": false, "mot": "Un voyant en forme de clé clignote : l'antidémarrage. Celle-ci ne partira jamais sans la sienne."}
	if rng.randf() >= hotwire_chance(niveau):
		return {"ok": false, "mot": ["Une étincelle, rien de plus.", "Ce ne sont pas les bons fils.", "Le tableau de bord clignote, puis plus rien."][rng.randi() % 3]}
	car["fils"] = true
	return {"ok": true, "mot": "Deux fils se touchent : le tableau de bord s'allume."}


static func hotwire_chance(niveau: float) -> float:
	return clampf(FILS_BASE + FILS_SAVOIR * clampf(niveau, 0.0, 1.0), 0.0, 0.9)


# --- Rouler ---

## L'allure qu'elle peut atteindre : la mécanique abîmée la bride, hors de la chaussée aussi.
static func top_speed(car: Dictionary, route := true) -> float:
	return V_MAX * lerpf(0.45, 1.0, clampf(float(car["etat"]), 0.0, 1.0)) * (1.0 if route else V_HORS_ROUTE)


## Fait avancer la voiture de "dt" secondes (réelles). "gaz" : de -1 (reculer) à 1 ; "volant" :
## de -1 (gauche) à 1 (droite) ; "frein" : le frein à main. Met à jour sa vitesse et son cap, et
## renvoie {pas (le déplacement voulu), conso (unités d'essence brûlées)}. L'hôte déplace le
## volume, et dit s'il a heurté quelque chose.
static func step(car: Dictionary, gaz: float, volant: float, frein: bool, dt: float, route := true, temps := 30.0) -> Dictionary:
	var v := float(car.get("v", 0.0))
	gaz = clampf(gaz, -1.0, 1.0) if car.get("marche", false) else 0.0
	volant = clampf(volant, -1.0, 1.0)
	var vmax := top_speed(car, route)
	if frein:
		v = move_toward(v, 0.0, FREIN * dt)
	elif gaz > 0.0:
		v = move_toward(v, 0.0, FREIN * gaz * dt) if v < -0.05 else minf(vmax, v + ACCEL * gaz * dt)
	elif gaz < 0.0:
		v = move_toward(v, 0.0, FREIN * -gaz * dt) if v > 0.05 else maxf(-V_ARRIERE, v + ACCEL * gaz * dt)
	else:
		v = move_toward(v, 0.0, ROULE * dt)
	if absf(v) > vmax:
		v = move_toward(v, signf(v) * vmax, FREIN * dt)    # on quitte la chaussée : l'herbe retient
	# Les roues avant tournent : le cap change d'autant plus vite qu'on avance (à l'arrêt, rien).
	var yaw := float(car["yaw"]) - volant * v / EMPATTEMENT * tan(BRAQUAGE) * dt
	var pas := forward((float(car["yaw"]) + yaw) / 2.0) * v * dt
	car["v"] = v
	car["yaw"] = wrapf(yaw, -PI, PI)
	var conso := absf(v) * dt * PAR_METRE
	if car.get("marche", false):
		car["batterie"] = minf(1.0, float(car.get("batterie", 1.0)) + dt * temps / (BATTERIE_HEURES * 3600.0) * (1.0 if absf(v) > 2.0 else 0.3))
		conso += RALENTI * dt * temps    # "temps" : secondes de jeu par seconde réelle
	return {"pas": pas, "conso": conso}


## Distance à laquelle on l'entend : rien moteur coupé, de plus en plus loin avec la vitesse.
static func noise(car: Dictionary) -> float:
	if not car.get("marche", false):
		return 0.0
	return BRUIT_RALENTI + BRUIT_PAR_MS * absf(float(car.get("v", 0.0)))


## Elle heurte un mur, un arbre, une autre voiture à cette vitesse (m/s). La mécanique en
## prend un coup, ceux qui sont à bord aussi au-delà d'une certaine allure ; le moteur peut y
## rester. Renvoie {etat (ce qu'elle a perdu), blessure (points de vie par occupant), cale}.
static func crash(car: Dictionary, vitesse: float) -> Dictionary:
	vitesse = absf(vitesse)
	var perdu := maxf(0.0, vitesse - CHOC_SEUIL) * CHOC_ETAT
	car["etat"] = maxf(0.0, float(car["etat"]) - perdu)
	car["v"] = 0.0
	var cale := perdu > 0.0 and float(car["etat"]) < PANNE and bool(car.get("marche", false))
	if cale:
		car["marche"] = false
	return {"etat": perdu, "blessure": maxf(0.0, vitesse - CHOC_CORPS) * CHOC_BLESSURE, "cale": cale}


## Elle heurte un mort (ou un vivant) à cette vitesse. Trop lentement, c'est lui qui l'arrête.
## Renvoie {passe (elle continue), degats (ce qu'il encaisse), recul (secondes à terre)}.
static func run_over(car: Dictionary, vitesse: float) -> Dictionary:
	vitesse = absf(vitesse)
	if vitesse < HEURT_SEUIL:
		car["v"] = 0.0
		return {"passe": false, "degats": 0.0, "recul": 0.0}
	car["etat"] = maxf(0.0, float(car["etat"]) - HEURT_ETAT)
	car["v"] = float(car.get("v", 0.0)) * HEURT_FREIN
	if float(car["etat"]) < PANNE:
		car["marche"] = false
	return {"passe": true, "degats": vitesse * HEURT_DEGATS, "recul": 0.6 + vitesse * 0.15}


# --- Les morts contre la voiture ---

const VITRES := 60.0           # ce que les vitres encaissent avant de voler en éclats (trois coups d'un mort)
const ASSAUT_PORTEE := 0.9     # distance à la carrosserie d'où un mort atteint les vitres
const ASSAUT_PARTIES := ["tete", "cou", "torse", "bras_g", "bras_d", "main_g", "main_d"]   # ce qui dépasse d'un siège

## Un mort à cet endroit peut-il s'en prendre à ceux qui sont à bord ? Il lui faut être contre
## la carrosserie, et qu'elle n'aille pas plus vite que lui : lancée, elle le laisse sur place.
static func assailable(car: Dictionary, pos: Vector3) -> bool:
	return distance(car, pos) <= ASSAUT_PORTEE and absf(float(car.get("v", 0.0))) < HEURT_SEUIL


## Le coup d'un mort contre une voiture occupée. Les vitres d'abord : tant qu'elles tiennent,
## ceux qui sont dedans sont à l'abri, mais pas pour longtemps. Brisées, les bras passent : le
## coup porte sur le haut du corps. Renvoie {porte (il atteint l'occupant), brise (les vitres
## viennent de céder), part (où il touche)}. "vitres" n'est dans la fiche qu'une fois entamées.
static func assault(car: Dictionary, degats: float, rng: RandomNumberGenerator) -> Dictionary:
	var vitres := float(car.get("vitres", VITRES))
	if vitres > 0.0:
		vitres = maxf(0.0, vitres - maxf(0.0, degats))
		car["vitres"] = vitres
		return {"porte": false, "brise": vitres <= 0.0, "part": ""}
	return {"porte": true, "brise": false, "part": ASSAUT_PARTIES[rng.randi() % ASSAUT_PARTIES.size()]}


# --- L'essence ---

## Ce que dit l'aiguille, de 0 (au fond) à 4 (presque plein).
static func gauge(essence: float) -> int:
	if essence <= 0.0:
		return 0
	return clampi(1 + int(floor(essence / RESERVOIR * 3.999)), 1, 4)


## Verser un bidon (deux unités au plus) : ce qui entre. Le réservoir ne déborde pas.
static func pour(essence: float, unites: float) -> float:
	return clampf(RESERVOIR - essence, 0.0, unites)


# --- L'alarme ---

static func has_alarm(key: int, graine: int) -> bool:
	return Locks.chance(key, graine, 113) < ALARME_PART


## On vient de l'ouvrir de force (vitre brisée, portière forcée). L'alarme part-elle ? Une
## seule fois, s'il reste de la batterie. Si oui, la fiche retient jusqu'à quand.
static func trip(car: Dictionary, key: int, graine: int, t: float) -> bool:
	if car.get("sonne", false) or float(car["batterie"]) < BATTERIE_MIN or not has_alarm(key, graine):
		return false
	car["sonne"] = true
	car["alarme"] = t + ALARME_MINUTES * 60.0
	return true


## Vrai si elle hurle encore. Chaque seconde de jeu tire sur la batterie ; à plat, ou le
## contact mis, elle se tait.
static func rings(car: Dictionary, t: float, dt := 0.0) -> bool:
	if not car.has("alarme"):
		return false
	car["batterie"] = maxf(0.0, float(car["batterie"]) - ALARME_BATTERIE * dt / (ALARME_MINUTES * 60.0))
	if t >= float(car["alarme"]) or float(car["batterie"]) < BATTERIE_MIN or car.get("marche", false):
		car.erase("alarme")
		return false
	return true


# --- Ce qu'on lit ---

## Ce que voit et entend celui qui est au volant, en mots.
static func describe(car: Dictionary) -> String:
	var mots: Array[String] = []
	if car.get("marche", false):
		var etat := float(car.get("etat", 1.0))
		mots.append("Le moteur tourne rond." if etat > 0.6 else ("Le moteur cogne." if etat > 0.3 else "Le moteur fume et cogne."))
	else:
		mots.append("Moteur coupé.")
	mots.append(JAUGE[clampi(int(car.get("jauge", 0)), 0, 4)])
	return " ".join(mots)


## L'invite de celui qui est à bord. Des gestes seulement : rien n'explique comment démarrer.
static func seat_prompt(car: Dictionary, siege: int) -> String:
	if siege != 0:
		return "[E] Descendre"
	return "[E] Descendre    [F] %s  —  %s" % ["Couper le contact" if car.get("marche", false) else "Contact (tenir)", describe(car)]


## L'invite devant une voiture garée qui se conduit.
static func door_prompt() -> String:
	return "[F] Monter"
