extends RefCounted
## Le courant chez soi : le groupe électrogène portable, ce qu'il boit, ce qu'il use, le bruit
## qu'il fait, et ses gaz. Ici seulement les règles ; l'hôte les applique (scripts/autonomie.gd).
##
## L'état d'un groupe (etat de l'objet "groupe") :
##   q       : essence dans le réservoir, en unités (un bidon plein en contient deux)
##   marche  : vrai s'il tourne
##   usure   : de 0 (révisé) à 1 (bon pour la casse) ; elle monte à chaque heure de marche
##   chaleur : de 0 (froid) à 1 (il cale) ; elle monte en marche, retombe à l'arrêt
##   panne   : vrai s'il a calé sur une panne ; il ne repart qu'après une vidange

const RESERVOIR := 6.0            # unités d'essence dans un réservoir plein
const HEURES_PAR_UNITE := 8.0     # une unité fait tourner huit heures : un plein, deux jours
const PORTEE := 7.0               # distance (m) au mur du bâtiment qu'il alimente
const BRUIT := 42.0               # distance (m) à laquelle on l'entend tourner
const BRUIT_PERIODE := 6.0        # secondes réelles entre deux rappels du bruit
const USURE_HEURES := 150.0       # heures de marche d'une vidange à la casse
const USURE_SURE := 0.6           # en dessous, il ne tombe jamais en panne
const PANNE_PAR_HEURE := 0.5      # chance de panne par heure, pour chaque point d'usure au-delà
const VIDANGE := 0.7              # ce qu'une vidange retire d'usure
const CHAUFFE_HEURES := 10.0      # heures de marche d'affilée avant de caler de chaud
const CHAUFFE_DEDANS := 3.0       # enfermé, il chauffe d'autant plus vite
const REFROIDIT_HEURES := 2.0     # heures d'arrêt pour redevenir froid
const CHAUD := 0.8                # au-delà, il s'use quatre fois plus vite
const REPART := 0.5               # un groupe qui a calé de chaud ne repart qu'en dessous

# Les gaz : la dose respirée va de 0 à 1. Dans le bâtiment où tourne un groupe, elle monte ;
# au grand air, elle retombe.
const GAZ_PAR_HEURE := 2.0        # une demi-heure enfermé avec lui : on n'en sort pas
const FUMEE_PAR_HEURE := 0.6      # un feu à même le sol, porte et fenêtres closes
const VENTILE := 0.2              # ce qui reste des gaz, une porte ou une fenêtre ouverte
const AIR_PAR_HEURE := 0.25       # il faut quatre heures dehors pour tout évacuer
const GAZ_TETE := 0.2
const GAZ_VERTIGE := 0.45
const GAZ_NAUSEE := 0.7
const GAZ_MORTEL := 1.0
const GAZ_PV_PAR_HEURE := 80.0    # ce que la vie perd par heure une fois la dose mortelle atteinte
const GAZ_MOTS := {
	"gaz_tete": "Tu as mal à la tête.",
	"gaz_vertige": "La tête te tourne, tes jambes sont molles.",
	"gaz_nausee": "Tu as envie de vomir. Tu ne sais plus très bien ce que tu fais là.",
}


static func new_state() -> Dictionary:
	return {"q": 0.0, "marche": false, "usure": 0.1, "chaleur": 0.0, "panne": false}


## Complète l'état d'un groupe trouvé (il peut n'avoir que "q").
static func repair(etat: Dictionary) -> Dictionary:
	for cle: String in ["q", "marche", "usure", "chaleur", "panne"]:
		if not etat.has(cle):
			etat[cle] = new_state()[cle]
	etat["q"] = float(etat["q"])
	return etat


## Verse de l'essence. Renvoie le nombre d'unités entrées (0 si le réservoir est plein).
static func refuel(etat: Dictionary, unites: int) -> int:
	repair(etat)
	var place := int(floor(RESERVOIR - float(etat["q"]) + 0.001))
	var verse := clampi(unites, 0, maxi(0, place))
	etat["q"] = float(etat["q"]) + float(verse)
	return verse


## Tente de le lancer. Renvoie "" s'il démarre, sinon la raison : "vide", "panne", "chaud".
static func start(etat: Dictionary) -> String:
	repair(etat)
	if etat["panne"]:
		return "panne"
	if float(etat["q"]) <= 0.0:
		return "vide"
	if float(etat["chaleur"]) > REPART and etat.get("cale", false):
		return "chaud"
	etat["marche"] = true
	etat.erase("cale")
	return ""


static func stop(etat: Dictionary) -> void:
	etat["marche"] = false


## La vidange : de l'huile neuve. Elle retire l'essentiel de l'usure et lève la panne.
static func service(etat: Dictionary) -> void:
	repair(etat)
	etat["usure"] = maxf(0.0, float(etat["usure"]) - VIDANGE)
	etat["panne"] = false


## Fait passer "dt" secondes de jeu. "dedans" : il tourne dans un bâtiment.
## Renvoie ce qui s'est passé : "seche" (plus d'essence), "panne", "surchauffe".
static func step(etat: Dictionary, dt: float, dedans: bool, rng: RandomNumberGenerator) -> Array:
	repair(etat)
	var heures := dt / 3600.0
	if not etat["marche"]:
		etat["chaleur"] = maxf(0.0, float(etat["chaleur"]) - heures / REFROIDIT_HEURES)
		return []
	var events: Array = []
	etat["q"] = float(etat["q"]) - heures / HEURES_PAR_UNITE
	etat["chaleur"] = minf(1.0, float(etat["chaleur"]) + heures / CHAUFFE_HEURES * (CHAUFFE_DEDANS if dedans else 1.0))
	etat["usure"] = minf(1.0, float(etat["usure"]) + heures / USURE_HEURES * (4.0 if float(etat["chaleur"]) > CHAUD else 1.0))
	if float(etat["q"]) <= 0.0:
		etat["q"] = 0.0
		etat["marche"] = false
		events.append("seche")
	elif float(etat["chaleur"]) >= 1.0:
		etat["marche"] = false
		etat["cale"] = true
		events.append("surchauffe")
	elif rng.randf() < breakdown_chance(float(etat["usure"])) * heures:
		etat["marche"] = false
		etat["panne"] = true
		events.append("panne")
	return events


## Chance de tomber en panne pendant une heure de marche.
static func breakdown_chance(usure: float) -> float:
	return maxf(0.0, usure - USURE_SURE) * PANNE_PAR_HEURE


## Heures de marche que promet ce qu'il reste dans le réservoir.
static func hours_left(etat: Dictionary) -> float:
	return float(etat.get("q", 0.0)) * HEURES_PAR_UNITE


## Ce qu'on en voit et ce qu'on en entend, en mots.
static func describe(etat: Dictionary) -> String:
	var e := repair(etat.duplicate())
	var mots: Array = []
	if e["marche"]:
		mots.append("il tourne")
	elif e["panne"]:
		mots.append("il ne veut plus rien savoir")
	else:
		mots.append("à l'arrêt")
	var q := float(e["q"])
	if q <= 0.0:
		mots.append("réservoir à sec")
	elif q < 1.0:
		mots.append("un fond d'essence")
	elif q < RESERVOIR * 0.6:
		mots.append("réservoir à moitié")
	else:
		mots.append("réservoir bien rempli")
	if float(e["chaleur"]) > CHAUD:
		mots.append("brûlant")
	elif float(e["chaleur"]) > 0.4:
		mots.append("chaud")
	if float(e["usure"]) > USURE_SURE:
		mots.append("il cogne et fume noir")
	elif float(e["usure"]) > 0.4:
		mots.append("l'huile est noire")
	return ", ".join(mots)


# --- Quel bâtiment il alimente ---

## Distance (au sol) d'un point au pourtour d'un bâtiment (0 s'il est dedans).
static func distance_to_building(b: Dictionary, pos: Vector3) -> float:
	var c: Vector3 = b["c"]
	var dx := maxf(0.0, absf(pos.x - c.x) - float(b["w"]) / 2.0)
	var dz := maxf(0.0, absf(pos.z - c.z) - float(b["d"]) / 2.0)
	return Vector2(dx, dz).length()


## Le bâtiment qu'alimente un groupe posé là : le plus proche à moins de PORTEE, ou -1.
static func building_fed(pos: Vector3, buildings: Array) -> int:
	var best := -1
	var dmin := PORTEE
	for b: Dictionary in buildings:
		if absf(pos.x - (b["c"] as Vector3).x) > float(b["w"]) / 2.0 + PORTEE:
			continue
		var d := distance_to_building(b, pos)
		if d < dmin or (d == 0.0 and best < 0):
			dmin = d
			best = int(b["id"])
	return best


## Vrai si ce bâtiment a du courant : celui du réseau, ou celui d'un groupe qui tourne.
## "alimentes" : les numéros des bâtiments branchés sur un groupe en marche.
static func has_power(reseau: bool, building_id: int, alimentes: Array, en_ruine := false) -> bool:
	if en_ruine or building_id < 0:
		return false
	return reseau or alimentes.has(building_id)


# --- Les gaz ---

## Fait respirer "dt" secondes de jeu. "expose" : on est dans le bâtiment où tourne un groupe.
## La dose est gardée dans body["gaz"]. Renvoie {perte (points de vie), events}.
static func gas(body: Dictionary, dt: float, expose: bool, rythme := GAZ_PAR_HEURE) -> Dictionary:
	var avant := float(body.get("gaz", 0.0))
	var heures := dt / 3600.0
	var apres := avant
	if expose:
		apres = minf(GAZ_MORTEL, avant + heures * rythme)
	else:
		apres = maxf(0.0, avant - heures * AIR_PAR_HEURE)
	if apres > 0.0:
		body["gaz"] = apres
	else:
		body.erase("gaz")
	var events: Array = []
	for seuil: Array in [[GAZ_TETE, "gaz_tete"], [GAZ_VERTIGE, "gaz_vertige"], [GAZ_NAUSEE, "gaz_nausee"]]:
		if avant < float(seuil[0]) and apres >= float(seuil[0]):
			events.append(seuil[1])
	var perte := GAZ_PV_PAR_HEURE * heures if apres >= GAZ_MORTEL else 0.0
	return {"perte": perte, "events": events}


## Les mots de l'état du corps qui viennent des gaz ("" s'il n'y a rien à dire).
static func gas_word(body: Dictionary) -> String:
	var g := float(body.get("gaz", 0.0))
	if g >= GAZ_NAUSEE:
		return "Tu as la nausée, la tête dans un étau"
	if g >= GAZ_VERTIGE:
		return "La tête te tourne"
	if g >= GAZ_TETE:
		return "Tu as mal à la tête"
	return ""
