extends RefCounted
## Le potager : une parcelle bêchée, ce qu'on y sème, l'eau, le froid, les maladies, la récolte.
## Ici seulement les règles ; l'hôte les applique (scripts/autonomie.gd).
##
## L'état d'une parcelle (etat de l'objet "parcelle") :
##   plante : ce qui y pousse ("" : terre nue), voir PLANTES
##   pousse : de 0 (semé) à 1 (mûr) ; au-delà de MONTE, la plante est montée en graine
##   eau    : humidité de la terre, de 0 (poussière) à 1 (détrempée)
##   sante  : de 1 (belle) à 0 (morte)
##   malade : vrai si la maladie s'y est mise

const Layout := preload("res://scripts/layout.gd")
const Towns := preload("res://scripts/towns.gd")
const Forest := preload("res://scripts/sim/forest.gd")

const DAY := 86400.0
const HOUR := 3600.0

## Ce qui se cultive.
##   jours    : jours de jeu du semis à la récolte, par temps doux et terre arrosée
##   semence  : ce qu'on met en terre ; recolte : ce qu'on en tire, [au moins, au plus]
##   gel      : ce que la plante perd de santé par heure de gel (une frileuse meurt en une nuit)
##   graines  : ce qu'on tire d'un pied monté en graine ("" : la récolte elle-même se replante)
const PLANTES := {
	"pomme_de_terre": {"nom": "pommes de terre", "jours": 6.0, "semence": "pomme_de_terre", "recolte": [3, 5], "gel": 0.03, "graines": ""},
	"carotte": {"nom": "carottes", "jours": 5.0, "semence": "graines_carotte", "recolte": [3, 5], "gel": 0.01, "graines": "graines_carotte"},
	"chou": {"nom": "choux", "jours": 7.0, "semence": "graines_chou", "recolte": [1, 2], "gel": 0.005, "graines": "graines_chou"},
	"haricot": {"nom": "haricots", "jours": 4.0, "semence": "haricots", "recolte": [2, 4], "gel": 0.3, "graines": ""},
	"tomate": {"nom": "tomates", "jours": 6.0, "semence": "graines_tomate", "recolte": [3, 5], "gel": 0.3, "graines": "graines_tomate"},
}
## Le légume que donne chaque plante.
const LEGUMES := {"pomme_de_terre": "pomme_de_terre", "carotte": "carotte", "chou": "chou", "haricot": "haricots", "tomate": "tomate"}

const SECHE_HEURES := 36.0     # une terre arrosée met un jour et demi à sécher
const PLUIE_HEURES := 2.0      # deux heures de pluie la détrempent
const ARROSAGE := 0.25         # ce qu'apporte une gorgée d'eau versée (quatre pour une terre sèche)
const EAU_BONNE := 0.3         # au-dessus, la plante boit à sa soif
const EAU_BASSE := 0.05        # en dessous, elle ne pousse plus et se fane
const SOIF_PAR_HEURE := 0.02   # santé perdue par heure en terre sèche : deux jours et elle est morte
const TEMP_NULLE := 2.0        # à cette température, plus rien ne pousse
const TEMP_DOUCE := 12.0       # à celle-ci, tout pousse à plein
const POUSSE_MIN := 0.15       # ce qui pousse quand même par grand froid
const MALADIE_PAR_JOUR := 0.04 # chance par jour qu'une maladie s'installe ; le triple en terre détrempée
const MALADIE_PAR_HEURE := 0.004   # santé perdue par heure une fois malade : un dixième par jour
const MONTE := 1.4             # pousse au-delà de laquelle la plante monte en graine
const VERS := 0.6              # chance de trouver des vers en bêchant
const ECART := 1.4             # distance minimale entre deux parcelles


static func new_state() -> Dictionary:
	return {"plante": "", "pousse": 0.0, "eau": 0.3, "sante": 1.0}


## La plante que donne cette semence ("" si ce n'en est pas une).
static func plant_of(semence: String) -> String:
	for p: String in PLANTES:
		if PLANTES[p]["semence"] == semence:
			return p
	return ""


static func is_seed(type: String) -> bool:
	return plant_of(type) != ""


## Sème. Renvoie faux si la parcelle porte déjà quelque chose ou si ce n'est pas une semence.
static func sow(etat: Dictionary, semence: String) -> bool:
	var p := plant_of(semence)
	if p == "" or str(etat.get("plante", "")) != "":
		return false
	etat["plante"] = p
	etat["pousse"] = 0.0
	etat["sante"] = 1.0
	etat.erase("malade")
	return true


## Arrose de "gorgees" gorgées. Renvoie faux si la terre est déjà détrempée.
static func water(etat: Dictionary, gorgees: int) -> bool:
	if float(etat.get("eau", 0.0)) >= 0.95:
		return false
	etat["eau"] = minf(1.0, float(etat.get("eau", 0.0)) + ARROSAGE * float(gorgees))
	return true


## Part de sa vitesse à laquelle une plante pousse à cette température.
static func warmth(temp: float) -> float:
	return clampf((temp - TEMP_NULLE) / (TEMP_DOUCE - TEMP_NULLE), POUSSE_MIN, 1.0)


## Fait passer "dt" secondes de jeu. ctx : {temp (°C de l'air), pluie (vrai s'il pleut)}.
static func step(etat: Dictionary, dt: float, ctx: Dictionary, rng: RandomNumberGenerator) -> void:
	var heures := dt / HOUR
	var eau := float(etat.get("eau", 0.0))
	if ctx.get("pluie", false):
		eau = minf(1.0, eau + heures / PLUIE_HEURES)
	else:
		eau = maxf(0.0, eau - heures / SECHE_HEURES)
	etat["eau"] = eau
	var plante: String = etat.get("plante", "")
	if plante == "" or not PLANTES.has(plante) or float(etat.get("sante", 0.0)) <= 0.0:
		return
	var info: Dictionary = PLANTES[plante]
	var sante := float(etat["sante"])
	var temp := float(ctx.get("temp", 10.0))
	var boit := 1.0
	if eau < EAU_BASSE:
		boit = 0.0
		sante -= SOIF_PAR_HEURE * heures
	elif eau < EAU_BONNE:
		boit = 0.3
	if temp < 0.0:
		sante -= float(info["gel"]) * heures
	if etat.get("malade", false):
		sante -= MALADIE_PAR_HEURE * heures
	elif rng.randf() < MALADIE_PAR_JOUR * (3.0 if eau > 0.9 else 1.0) * heures / 24.0:
		etat["malade"] = true
	etat["sante"] = clampf(sante, 0.0, 1.0)
	if sante > 0.0:
		etat["pousse"] = float(etat.get("pousse", 0.0)) + dt / (float(info["jours"]) * DAY) * warmth(temp) * boit


static func is_dead(etat: Dictionary) -> bool:
	return str(etat.get("plante", "")) != "" and float(etat.get("sante", 0.0)) <= 0.0


static func is_ripe(etat: Dictionary) -> bool:
	return str(etat.get("plante", "")) != "" and not is_dead(etat) and float(etat.get("pousse", 0.0)) >= 1.0


static func is_bolted(etat: Dictionary) -> bool:
	return is_ripe(etat) and float(etat.get("pousse", 0.0)) >= MONTE


## Où en est la parcelle : "nue", "semis", "pousse", "mur", "graine", "morte". Sert au dessin.
static func stage(etat: Dictionary) -> String:
	if str(etat.get("plante", "")) == "":
		return "nue"
	if is_dead(etat):
		return "morte"
	var p := float(etat.get("pousse", 0.0))
	if p >= MONTE:
		return "graine"
	if p >= 1.0:
		return "mur"
	return "pousse" if p >= 0.3 else "semis"


## Récolte. Renvoie les objets obtenus et remet la terre à nu. Une plante morte ne donne rien ;
## une plante malade ou assoiffée donne moins ; montée en graine, elle donne ses semences.
static func harvest(etat: Dictionary, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var plante: String = etat.get("plante", "")
	if plante != "" and PLANTES.has(plante) and is_ripe(etat):
		var info: Dictionary = PLANTES[plante]
		var n := int(round(rng.randi_range(int(info["recolte"][0]), int(info["recolte"][1])) * float(etat["sante"])))
		var graines: String = info["graines"]
		if is_bolted(etat) and graines != "":
			# Le pied est monté : dur, creux, mais chargé de graines.
			n = int(n / 3)
			out.append(graines)
			out.append(graines)
		for i in maxi(n, 1):
			out.append(LEGUMES[plante])
	etat["plante"] = ""
	etat["pousse"] = 0.0
	etat["sante"] = 1.0
	etat.erase("malade")
	return out


## Ce qu'on lit en regardant la parcelle : des mots, jamais de chiffre.
static func describe(etat: Dictionary) -> String:
	var terre := "terre détrempée" if float(etat.get("eau", 0.0)) > 0.9 else ("terre humide" if float(etat.get("eau", 0.0)) >= EAU_BONNE \
		else ("terre sèche" if float(etat.get("eau", 0.0)) >= EAU_BASSE else "terre craquelée"))
	var plante: String = etat.get("plante", "")
	if plante == "" or not PLANTES.has(plante):
		return "Terre retournée, %s" % terre
	var nom: String = PLANTES[plante]["nom"]
	var masc: bool = plante in ["chou", "haricot"]     # « des choux crevés », « des carottes crevées »
	var texte := ""
	match stage(etat):
		"morte":
			return "Des %s %s, %s" % [nom, "crevés" if masc else "crevées", terre]
		"semis":
			texte = "Rien ne sort encore" if float(etat.get("pousse", 0.0)) < 0.1 else "De petites pousses"
		"pousse":
			texte = "Des %s qui viennent bien" % nom if float(etat.get("pousse", 0.0)) < 0.7 else "Des %s presque %s" % [nom, "bons" if masc else "bonnes"]
		"mur":
			texte = "Des %s %s à prendre" % [nom, "bons" if masc else "bonnes"]
		"graine":
			texte = "Des %s %s en graine" % [nom, "montés" if masc else "montées"]
	if etat.get("malade", false):
		texte += ", les feuilles tachées"
	elif float(etat.get("sante", 1.0)) < 0.6:
		texte += ", l'air souffreteux"
	return "%s, %s" % [texte, terre]


## Vrai si l'on peut bêcher là : dehors, sur de la terre (ni chaussée, ni rue, ni lit de rivière),
## et pas contre une autre parcelle. "parcelles" : positions de celles qui existent.
static func can_dig(pos: Vector3, parcelles: Array = []) -> bool:
	if not Layout.building_at(pos).is_empty() or Forest.in_water(pos) or Forest.near_water(pos, 0.5):
		return false
	if absf(pos.z) < Towns.TROTTOIR + 0.5:
		return false
	var zone := Layout.zone_at(pos)
	if not zone.is_empty() and Towns.est_ville(zone["id"]) and absf(pos.z) > Towns.RUE_Z0 - 0.5 and absf(pos.z) < Towns.RUE_Z1 + 0.5:
		return false
	for p: Vector3 in parcelles:
		if Vector2(p.x - pos.x, p.z - pos.z).length() < ECART:
			return false
	return true
