extends RefCounted
## Les armes à feu : rares, bruyantes, et moins sûres qu'on ne croit. Ici seulement les règles ;
## l'hôte les applique (server.gd). Ce qu'est chaque arme est dans items.gd, sous "feu" :
##   munition : le type d'objet qu'elle tire ; chargeur : ce qu'elle contient
##   degats, plombs (projectiles par coup), portee (m), ecart (dispersion de l'arme, rad)
##   bruit (m), delai (s entre deux coups), recharge (s), par_coup (vrai : on glisse les
##   cartouches une à une), enraye (risque par coup, arme neuve)
## L'état d'un exemplaire : charge (ce qu'il reste dedans), enraye (vrai : il faut la dégager),
## usure (elle s'encrasse à chaque coup et s'enraye de plus en plus).
## Les munitions se comptent : une boîte est un objet à quantité, comme les clous.

const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")
const Locks := preload("res://scripts/sim/locks.gd")
const Containers := preload("res://scripts/sim/containers.gd")
const Horde := preload("res://scripts/sim/horde.gd")

const PANIQUE := 2.5           # la dispersion est multipliée par (1 + ça) en pleine panique
const FATIGUE := 1.2           # … épuisé
const DOULEUR := 1.5           # … quand la douleur est à son comble
const EN_MARCHE := 0.8         # … en courant (à proportion de l'allure)
const ACCROUPI := 0.7          # accroupi, on tient mieux son arme
const DEBUTANT := 0.035        # tremblement de celui qui n'a jamais tiré (rad), en plus de l'arme
const MAITRISE := 0.85         # part de ce tremblement qu'efface la pleine maîtrise
const ENCRASSE := 4.0          # une arme usée s'enraye (1 + ça) fois plus
const SOIN := 0.6              # part du risque d'enrayement qu'efface la pleine maîtrise
const USURE_PAR_COUP := 1.0 / 400.0
const DEGAGER := 3.0           # secondes pour dégager une arme enrayée
const VITE := 0.4              # part du temps de rechargement que gagne la pleine maîtrise
const LOIN := 0.5              # part des dégâts qui reste en bout de portée
const CORPS_RAYON := 0.3       # demi-largeur d'un corps debout
const CORPS_HAUT := 1.85
const TETE_RAYON := 0.13       # demi-largeur d'une tête : à côté, la balle passe
const TETE_BAS := 1.5
const A_TERRE_RAYON := 0.55
const A_TERRE_HAUT := 0.45
const GAIN_TIR := 0.3          # pratique que rapporte un coup tiré
const GAIN_TOUCHE := 0.5       # … de plus s'il porte
const BRUIT_CLIC := 2.0

const MAISON_FUSIL := 0.07     # part des maisons où dort un fusil de chasse
const MAISON_PISTOLET := 0.03  # … un pistolet


static func is_gun(type: String) -> bool:
	return Items.TYPES.has(type) and Items.TYPES[type].has("feu")


static func spec(type: String) -> Dictionary:
	return Items.TYPES[type]["feu"] if is_gun(type) else {}


static func new_state(type: String, charge := -1) -> Dictionary:
	var s := spec(type)
	return {"charge": int(s["chargeur"]) if charge < 0 else mini(charge, int(s["chargeur"])), "usure": 0.0}


## La dispersion d'un coup (rad), selon l'arme et celui qui la tient.
## ctx : panique (0 à 100), fatigue (0 à 100), douleur (0 à 1), niveau (savoir-faire « tir »,
## 0 à 1), accroupi, allure (m/s).
static func spread(s: Dictionary, ctx: Dictionary) -> float:
	var niveau := clampf(float(ctx.get("niveau", 0.0)), 0.0, 1.0)
	var main := DEBUTANT * (1.0 - MAITRISE * niveau)
	var trouble := 1.0 + PANIQUE * clampf(float(ctx.get("panique", 0.0)) / 100.0, 0.0, 1.0) \
		+ FATIGUE * clampf((float(ctx.get("fatigue", 0.0)) - 40.0) / 60.0, 0.0, 1.0) \
		+ DOULEUR * clampf(float(ctx.get("douleur", 0.0)), 0.0, 1.0) \
		+ EN_MARCHE * clampf(float(ctx.get("allure", 0.0)) / 6.0, 0.0, 1.0)
	if ctx.get("accroupi", false):
		trouble *= ACCROUPI
	return float(s.get("ecart", 0.0)) + main * trouble


## Le risque que ce coup-ci ne parte pas : l'arme s'encrasse, la main qui sait l'entretient.
static func jam_chance(s: Dictionary, usure: float, niveau := 0.0) -> float:
	return float(s.get("enraye", 0.0)) * (1.0 + ENCRASSE * clampf(usure, 0.0, 1.0)) * (1.0 - SOIN * clampf(niveau, 0.0, 1.0))


## Presser la détente. Renvoie "tir" (le coup part, une munition de moins), "vide" (clic),
## "enraye" (elle était enrayée, ou elle s'enraye : la munition reste coincée).
static func pull(etat: Dictionary, s: Dictionary, rng: RandomNumberGenerator, niveau := 0.0) -> String:
	if etat.get("enraye", false):
		return "enraye"
	if int(etat.get("charge", 0)) <= 0:
		return "vide"
	if rng.randf() < jam_chance(s, float(etat.get("usure", 0.0)), niveau):
		etat["enraye"] = true
		return "enraye"
	etat["charge"] = int(etat["charge"]) - 1
	etat["usure"] = minf(1.0, float(etat.get("usure", 0.0)) + USURE_PAR_COUP)
	return "tir"


## Recharger, ou dégager l'arme si elle est enrayée (la munition coincée est perdue).
## "munitions" : ce qu'on a sur soi du bon calibre. Renvoie {pris (munitions consommées),
## secondes (temps pendant lequel l'arme ne tire pas), mot}.
static func refill(etat: Dictionary, s: Dictionary, munitions: int, niveau := 0.0, au_plus := 99) -> Dictionary:
	etat.erase("clic")
	var allure := 1.0 - VITE * clampf(niveau, 0.0, 1.0)
	if etat.get("enraye", false):
		etat.erase("enraye")
		etat["charge"] = maxi(0, int(etat.get("charge", 0)) - 1)
		return {"pris": 0, "secondes": DEGAGER * allure, "mot": "Tu dégages la munition coincée."}
	var manque := int(s["chargeur"]) - int(etat.get("charge", 0))
	if manque <= 0:
		return {"pris": 0, "secondes": 0.0, "mot": "Elle est chargée."}
	if munitions <= 0:
		return {"pris": 0, "secondes": 0.0, "mot": "Tu n'as plus de munitions pour elle."}
	var pris := mini(mini(manque, munitions), au_plus)
	etat["charge"] = int(etat.get("charge", 0)) + pris
	var secondes := float(s["recharge"]) * (float(pris) if s.get("par_coup", false) else 1.0) * allure
	return {"pris": pris, "secondes": secondes, "mot": "Tu recharges."}


## Les directions des projectiles d'un coup, autour de "devant" (normalisé).
static func directions(devant: Vector3, s: Dictionary, ecart: float, rng: RandomNumberGenerator) -> Array:
	var out := []
	var cote := devant.cross(Vector3.UP)
	if cote.length() < 0.01:
		cote = Vector3.RIGHT
	cote = cote.normalized()
	var haut := cote.cross(devant).normalized()
	# La gerbe d'un fusil de chasse s'ouvre autour d'un axe qui, lui, tremble avec la main.
	var axe := (devant + cote * rng.randfn(0.0, ecart) + haut * rng.randfn(0.0, ecart)).normalized()
	var gerbe := float(s.get("gerbe", 0.0))
	for i in int(s.get("plombs", 1)):
		out.append((axe + cote * rng.randfn(0.0, gerbe) + haut * rng.randfn(0.0, gerbe)).normalized())
	return out


## Ce qu'un projectile touche en premier : {id, dist, zone, point}, ou {}. "cibles" :
## [{id, pos (pieds), terre (vrai s'il est couché)}]. La zone se lit à la hauteur de l'impact.
static func trace(origine: Vector3, dir: Vector3, cibles: Array, portee: float) -> Dictionary:
	var best := {}
	var plat := Vector2(dir.x, dir.z)
	var horizontal := plat.length()
	for c: Dictionary in cibles:
		var p: Vector3 = c["pos"]
		var couche: bool = c.get("terre", false)
		var rayon: float = c.get("rayon", A_TERRE_RAYON if couche else CORPS_RAYON)
		var haut: float = c.get("haut", A_TERRE_HAUT if couche else CORPS_HAUT)
		var vers := Vector2(p.x - origine.x, p.z - origine.z)
		var t := 0.0
		var lateral := 0.0
		if horizontal > 0.001:
			# Le point de la trajectoire le plus proche de l'axe du corps, vu de dessus.
			var le_long := vers.dot(plat) / horizontal
			if le_long <= 0.0 or absf(vers.cross(plat)) / horizontal > rayon:
				continue
			t = le_long / horizontal
			lateral = absf(vers.cross(plat)) / horizontal
		elif vers.length() > rayon:
			continue
		var point := origine + dir * t
		if t > portee or point.y < p.y or point.y > p.y + haut:
			continue
		var homme := not couche and not c.has("haut")    # une bête a ses propres mesures
		if homme and point.y - p.y >= TETE_BAS and lateral > TETE_RAYON:
			continue    # à hauteur de tête, mais à côté
		if best.is_empty() or t < float(best["dist"]):
			var h := point.y - p.y
			var zone := "sol" if couche else ("tete" if h >= (TETE_BAS if homme else Horde.HEAD_LOW) else ("jambes" if h < Horde.LEGS_HIGH else "torse"))
			best = {"id": c["id"], "dist": t, "zone": zone, "point": point}
	return best


## Vrai si ce projectile, reçu dans la tête, tue net.
static func kills(s: Dictionary, zone: String, rng: RandomNumberGenerator) -> bool:
	return zone == "tete" and rng.randf() < float(s.get("tete", 0.0))


## Les dégâts d'un projectile à cette distance : ils faiblissent jusqu'au bout de la portée.
static func damage(s: Dictionary, dist: float) -> float:
	return float(s["degats"]) * lerpf(1.0, LOIN, clampf(dist / float(s["portee"]), 0.0, 1.0))


## Les armes et leurs munitions rangées à la création du monde : [{type, etat, meubles}].
## Le poste de police et la caserne en gardent ; quelques maisons cachent un fusil de chasse
## dans une armoire, plus rarement un pistolet dans un tiroir.
static func loot_plan(graine: int) -> Array:
	var out := []
	for b: Dictionary in Layout.buildings():
		var id := int(b["id"])
		var ou := _spots(b)
		if ou.is_empty():
			continue
		match b["kind"]:
			"police":
				for i in 2:
					out.append({"type": "pistolet", "etat": new_state("pistolet", 8 if i == 0 else 0), "meubles": ou})
				for i in 3:
					out.append({"type": "balles", "meubles": ou})
			"caserne":
				out.append({"type": "pistolet", "etat": new_state("pistolet", 0), "meubles": ou})
				out.append({"type": "fusil", "etat": new_state("fusil", 0), "meubles": ou})
				for i in 2:
					out.append({"type": "balles", "meubles": ou})
					out.append({"type": "cartouches", "meubles": ou})
			"maison":
				if id == Layout.PLAYER_HOME:
					continue
				if Locks.chance(id, graine, 127) < MAISON_FUSIL:
					out.append({"type": "fusil", "etat": new_state("fusil", 2), "meubles": ou})
					out.append({"type": "cartouches", "meubles": ou})
				elif Locks.chance(id, graine, 131) < MAISON_PISTOLET:
					out.append({"type": "pistolet", "etat": new_state("pistolet", 5), "meubles": ou})
					out.append({"type": "balles", "meubles": ou})
	return out


## Les meubles d'un bâtiment où l'on range une arme : armoires, casiers et caisses d'abord.
static func _spots(b: Dictionary) -> Array:
	var devant := []
	var ensuite := []
	var meubles := Layout.furniture(b)
	for i in meubles.size():
		var g := Containers.genre(meubles[i])
		if g == "" or g in ["frigo", "cuisiniere", "evier", "lit", "voiture"]:
			continue
		if g in ["armoire", "casier", "caisse", "etabli"]:
			devant.append(Layout.store_key(int(b["id"]), i))
		else:
			ensuite.append(Layout.store_key(int(b["id"]), i))
	devant.append_array(ensuite)
	return devant
