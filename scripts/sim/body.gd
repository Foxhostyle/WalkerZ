extends RefCounted
## Le corps d'un joueur : faim, soif, fatigue, température, blessures, maladies, infection.
## Fonctions pures sur un dictionnaire, pour que l'hôte (et les tests) les fassent avancer
## sans rien d'autre. Les durées sont en secondes de jeu.
##
## Le corps :
##   faim, soif    : 100 = rassasié, 0 = à bout
##   fatigue       : 0 = reposé, 100 = épuisé
##   temp          : température du corps (°C)
##   mouille       : 0 à 1
##   sang          : saignement qu'aucune blessure ne porte (anciennes sauvegardes), en points de vie par heure
##   plaies        : les blessures, chacune à sa place sur le corps (voir wounds.gd) ; plaie_id les numérote
##   antidouleur   : secondes pendant lesquelles la douleur est étouffée
##   infection     : -1 = sain, sinon avancée de 0 à 100 (mort à 100)
##   expo          : morsures et griffures pas encore déclarées [{reste, chance, plaie, genre}]
##   antibio       : secondes pendant lesquelles l'infection n'avance plus
##   intox, rhume  : secondes de maladie restantes
##   toux          : secondes avant la prochaine quinte
##   cause         : ce qui a fait perdre de la vie en dernier (pour dire de quoi on est mort)
##   panique, peine, ennui, endurci… : le moral (voir mood.gd)

const Traits := preload("res://scripts/traits.gd")
const Wounds := preload("res://scripts/sim/wounds.gd")
const Mood := preload("res://scripts/sim/mood.gd")
const Hygiene := preload("res://scripts/sim/hygiene.gd")

const HOUR := 3600.0
const MAX_HP := 100.0
const RATION := 0.55               # ce que cale vraiment un repas : les portions sont maigres, le corps en veut deux ou trois par jour
const FROID := 0.1                 # degrés que le corps perd par degré qui manque à l'air qu'on ressent…
const FROID_FORT := 0.0125         # … et par degré au carré : un peu de froid se compense, un grand froid non
const THIRST_PER_HOUR := 3.3       # à vide en 30 h
const HUNGER_PER_HOUR := 1.7       # à vide en 2 jours et demi
const FATIGUE_PER_HOUR := 5.0      # épuisé après 20 h debout
const SLEEP_PER_HOUR := 12.5       # reposé en 8 h
const SOMMEIL := 28.0              # en dessous de cette fatigue, on ne trouve pas le sommeil
## Où l'on dort compte : ce que vaut une heure de sommeil selon l'endroit.
const COUCHAGE := {"lit": 1.0, "canape": 0.8, "voiture": 0.65, "sol": 0.55, "dehors": 0.4}
const INFECTION_HOURS := 36.0      # de la morsure à la mort, sans traitement
const EXPOSURE_WINDOW := HOUR      # temps pour désinfecter une morsure
const BITE_CHANCE := 0.6           # une morsure non soignée s'infecte 6 fois sur 10
const SCRATCH_CHANCE := 0.07       # une griffure, bien plus rarement
const DISINFECT_FACTOR := 0.25     # désinfectée à temps : 4 fois moins (même valeur dans wounds.gd)
const ANTIBIO_HOURS := 12.0        # une dose bloque l'infection une demi-journée
const COMFORT := 16.0              # en dessous de cette température ressentie, le corps se refroidit
const HYPOTHERMIE := 33.0          # sous cette température du corps on ne frissonne plus : mains gourdes, tête embrouillée
const GESTES_GOURDS := 1.6         # les gestes de fabrication sont allongés d'autant


static func new_body() -> Dictionary:
	var corps := {
		"faim": 85.0, "soif": 85.0, "fatigue": 10.0, "temp": 37.0, "mouille": 0.0,
		"sang": 0.0, "infection": -1.0, "expo": [], "antibio": 0.0,
		"intox": 0.0, "rhume": 0.0, "toux": 1800.0, "cause": "",
		"plaies": [], "plaie_id": 0, "antidouleur": 0.0,
	}
	corps.merge(Mood.new_mood())
	return corps


## Complète un corps venu d'une ancienne sauvegarde.
static func repair(body: Dictionary) -> Dictionary:
	var neuf := new_body()
	for cle: String in neuf:
		if not body.has(cle):
			body[cle] = neuf[cle]
	Wounds.repair(body)
	return body


## Fait avancer le corps de "dt" secondes de jeu. Renvoie {hp, events}.
## ctx : air (°C là où il se trouve), abri, feu, pluie, isolation (°C apportés par les vêtements),
##       effort (0 au repos, 1 en pleine course), dort, lit, profile, rng.
static func update(body: Dictionary, hp: float, dt: float, ctx: Dictionary) -> Dictionary:
	var events: Array = []
	var h := dt / HOUR
	var profile: Dictionary = ctx.get("profile", {})
	var rng: RandomNumberGenerator = ctx.get("rng", null)
	var effort: float = ctx.get("effort", 0.0)
	var dort: bool = ctx.get("dort", false)
	var repos := 0.6 if dort else 1.0
	var stade := stage(body)
	# Les blessures : elles saignent, s'infectent, guérissent ; la douleur use et gâche le sommeil.
	var douleur := Wounds.pain(body)
	var plaies: Dictionary = Wounds.update(body, dt, {
		"dort": dort, "profile": profile, "rng": rng, "mouille": body["mouille"], "effort": effort,
		"affaibli": float(body["faim"]) < 20.0 or float(body["soif"]) < 20.0,
		"antibio": float(body["antibio"]) > 0.0, "salete": Hygiene.infection_factor(body)})
	events.append_array(plaies["events"])
	body["antidouleur"] = maxf(0.0, float(body.get("antidouleur", 0.0)) - dt)
	var fievre: bool = stade >= 1 or float(body["rhume"]) > 0.0 or plaies["fievre"]

	# Soif et faim.
	var soif := THIRST_PER_HOUR * (1.0 + effort * 0.8) * repos
	if fievre:
		soif *= 1.5
	var faim := HUNGER_PER_HOUR * Traits.factor(profile, "faim") * (1.0 + effort * 0.5) * repos
	if float(body["temp"]) < 36.0:
		faim *= 1.25   # le corps brûle davantage pour se réchauffer
	if float(body["intox"]) > 0.0:
		body["intox"] = maxf(0.0, float(body["intox"]) - dt)
		soif += 8.0
		faim += 6.0
		if rng != null and rng.randf() < h * 1.5:
			events.append("vomit")
	body["soif"] = maxf(0.0, float(body["soif"]) - soif * h)
	body["faim"] = maxf(0.0, float(body["faim"]) - faim * h)

	# Fatigue.
	if dort:
		var qualite := Traits.factor(profile, "sommeil") * (1.0 if ctx.get("lit", false) else float(COUCHAGE.get(ctx.get("couche", ""), 0.7))) * (1.0 - 0.5 * douleur) * Mood.sleep_factor(body)
		if float(body["temp"]) < 35.5 or float(body["mouille"]) > 0.5:
			qualite *= 0.4    # transi ou trempé, on grelotte plus qu'on ne dort
		body["fatigue"] = maxf(0.0, float(body["fatigue"]) - SLEEP_PER_HOUR * qualite * h)
	else:
		var f := FATIGUE_PER_HOUR * Traits.factor(profile, "fatigue") * (1.0 + effort * 0.6) * (1.0 + 0.6 * douleur)
		if float(body["rhume"]) > 0.0:
			f *= 1.3
		body["fatigue"] = minf(100.0, float(body["fatigue"]) + f * h)

	# Humidité.
	if ctx.get("pluie", false) and not ctx.get("abri", false):
		body["mouille"] = minf(1.0, float(body["mouille"]) + 2.0 * h)
	elif float(ctx.get("eau", 0.0)) > 0.05:
		# Il patauge : trempé jusqu'aux genoux, ou jusqu'à la taille.
		body["mouille"] = maxf(float(body["mouille"]), 0.45 if float(ctx["eau"]) < 0.2 else 0.8)
	else:
		body["mouille"] = maxf(0.0, float(body["mouille"]) - (2.5 if ctx.get("feu", false) else 0.5) * h)

	# Température du corps : elle tend vers une cible qui dépend de ce qu'on ressent.
	var ressenti := felt_temperature(body, ctx)
	var cible := 37.0
	if ressenti < COMFORT:
		var manque := COMFORT - ressenti
		cible -= manque * FROID + manque * manque * FROID_FORT
	if stade >= 1:
		cible += 1.9 if stade == 1 else 2.6
	elif plaies["fievre"]:
		cible += 1.3
	elif float(body["rhume"]) > 0.0:
		cible += 0.8
	body["temp"] = lerpf(float(body["temp"]), cible, 1.0 - exp(-h * 0.9))
	if float(body["rhume"]) > 0.0:
		body["rhume"] = maxf(0.0, float(body["rhume"]) - dt)
	elif float(body["temp"]) < 35.6 and rng != null and rng.randf() < h * 0.08:
		body["rhume"] = 30.0 * HOUR
		events.append("rhume")

	# Morsures : passé le délai, on sait (sans le dire) si l'infection a pris.
	var expo: Array = body["expo"]
	for i in range(expo.size() - 1, -1, -1):
		var e: Dictionary = expo[i]
		e["reste"] = float(e["reste"]) - dt
		if float(e["reste"]) <= 0.0:
			expo.remove_at(i)
			var chance := float(e["chance"]) * Traits.factor(profile, "infection")
			if float(body["infection"]) < 0.0 and rng != null and rng.randf() < chance:
				body["infection"] = 0.0
	if float(body["infection"]) >= 0.0:
		if float(body["antibio"]) > 0.0:
			body["antibio"] = maxf(0.0, float(body["antibio"]) - dt)
		else:
			body["infection"] = float(body["infection"]) + 100.0 / INFECTION_HOURS * Traits.factor(profile, "progression") * h
	else:
		body["antibio"] = maxf(0.0, float(body["antibio"]) - dt)

	# Toux : la fièvre, un rhume ou le tabac. Elle s'entend.
	var tousse := fievre or Traits.has(profile, "toux")
	if tousse and not dort:
		body["toux"] = float(body["toux"]) - dt
		if float(body["toux"]) <= 0.0:
			events.append("toux")
			var attente := 30.0 * 60.0 if fievre else 3.0 * HOUR
			body["toux"] = attente * (rng.randf_range(0.6, 1.6) if rng != null else 1.0)

	# Ce qui fait perdre de la vie. On retient la cause qui pèse le plus.
	var pertes := {"hemorragie": float(plaies["sang"]), "soif": 0.0, "faim": 0.0, "froid": 0.0, "infection": 0.0,
		"septicemie": float(plaies["poison"])}
	if float(body["sang"]) > 0.0:
		pertes["hemorragie"] = float(plaies["sang"]) + float(body["sang"])
		if float(body["sang"]) <= 4.0:
			body["sang"] = maxf(0.0, float(body["sang"]) - 0.5 * h)   # une petite plaie finit par se fermer
	if float(body["soif"]) <= 0.0:
		pertes["soif"] = 4.0
	if float(body["faim"]) <= 0.0:
		pertes["faim"] = 0.6    # le ventre vide, on tient encore une semaine
	if float(body["temp"]) < 32.0:
		pertes["froid"] = 20.0
	elif float(body["temp"]) < 34.0:
		pertes["froid"] = 5.0
	if stade >= 2:
		pertes["infection"] = 3.0
	pertes["poison"] = _slow_poison(body, dt, rng, events)
	var perte := 0.0
	var cause: String = body["cause"]
	var pire := 0.0
	for nom: String in pertes:
		perte += float(pertes[nom]) * h
		if float(pertes[nom]) > pire:
			pire = pertes[nom]
			cause = nom
	if perte > 0.0:
		hp -= perte
		body["cause"] = cause
	elif float(body["faim"]) > 40.0 and float(body["soif"]) > 40.0 and float(body["temp"]) > 35.5 and stade < 1 and not plaies["fievre"]:
		hp = minf(MAX_HP, hp + (3.0 if dort else 1.5) * h)
	if float(body["infection"]) >= 100.0:
		hp = 0.0
		body["cause"] = "infection"
	return {"hp": maxf(0.0, hp), "events": events}


## Vrai si l'on peut s'endormir : fatigué, ou assez mal en point pour ne vouloir que s'allonger.
static func sleepy(body: Dictionary, hp: float) -> bool:
	return float(body["fatigue"]) >= SOMMEIL or unwell(body, hp)


## Vrai si le corps réclame le lit même reposé : blessé, fiévreux, empoisonné.
static func unwell(body: Dictionary, hp: float) -> bool:
	return hp < 60.0 or stage(body) >= 1 or float(body["intox"]) > 0.0 or float(body["rhume"]) > 0.0


## Température ressentie (°C) : l'air, les vêtements, l'effort, l'humidité, un feu.
static func felt_temperature(body: Dictionary, ctx: Dictionary) -> float:
	var profile: Dictionary = ctx.get("profile", {})
	var t: float = ctx.get("air", 12.0)
	t += float(ctx.get("isolation", 0.0)) + Traits.bonus(profile, "froid")
	t += float(ctx.get("effort", 0.0)) * 9.0
	t -= float(body["mouille"]) * 8.0
	if ctx.get("feu", false):
		t += 15.0
	if ctx.get("dort", false) and ctx.get("lit", false):
		t += 5.0
	return t


## Stade de l'infection : -1 sain, 0 incubation (rien ne se voit), 1 fièvre, 2 grave.
static func stage(body: Dictionary) -> int:
	var inf: float = body["infection"]
	if inf < 0.0:
		return -1
	if inf < 33.0:
		return 0
	if inf < 66.0:
		return 1
	return 2


## Vrai si ce corps, une fois mort, se relèvera : le mal des morts l'avait pris, ou une morsure
## encore fraîche allait le lui donner (le sort se tire ici, comme il se serait tiré plus tard).
## Mort de faim, de froid ou vidé de son sang sans être atteint, on reste mort.
static func turns(body: Dictionary, profile: Dictionary, rng: RandomNumberGenerator) -> bool:
	if stage(body) >= 0:
		return true
	for e: Dictionary in body.get("expo", []):
		if rng != null and rng.randf() < float(e["chance"]) * Traits.factor(profile, "infection"):
			return true
	return false


# --- Ce qui arrive au corps ---

## Un zombie touche le joueur, à la partie du corps "part" (tirée au hasard si elle n'est pas
## dite). "protege" : ce que les vêtements arrêtent à cet endroit, de 0 à 1 (Wounds.cover).
## Renvoie {hp, mordu, part, genre, pare}. Une morsure peut s'infecter, une griffure rarement ;
## ce que le vêtement arrête ne laisse qu'un bleu.
static func zombie_hit(body: Dictionary, hp: float, damage: float, profile: Dictionary, rng: RandomNumberGenerator, part := "", protege := 0.0, mord := 0.35) -> Dictionary:
	body["cause"] = "zombie"
	var mordu := rng.randf() < mord
	var griffe := not mordu and rng.randf() < 0.4
	if part == "" or not Wounds.PARTIES.has(part):
		part = Wounds.random_part(rng)
	var pare := (mordu or griffe) and protege > 0.0 and rng.randf() < protege
	if pare:
		damage *= 0.6
	hp -= damage * Traits.factor(profile, "degats")
	var genre := "contusion"
	if mordu and not pare:
		genre = "morsure"
		var w := Wounds.add(body, part, genre, rng.randf_range(0.4, 0.9), profile)
		body["expo"].append({"reste": EXPOSURE_WINDOW, "chance": BITE_CHANCE, "plaie": int(w["id"])})
		Wounds.artery(w, 0.15 if part == "cou" else 0.04, rng)
	elif griffe and not pare:
		genre = "griffure"
		var w := Wounds.add(body, part, genre, rng.randf_range(0.3, 0.7), profile)
		body["expo"].append({"reste": EXPOSURE_WINDOW, "chance": SCRATCH_CHANCE, "plaie": int(w["id"]), "genre": "griffure"})
	else:
		Wounds.add(body, part, genre, clampf(damage / 40.0, 0.15, 0.8), profile)
	return {"hp": maxf(0.0, hp), "mordu": mordu and not pare, "part": part, "genre": genre, "pare": pare}


## Une coupure en bricolant : la lame ripe sur la main qui tient l'ouvrage.
static func cut(body: Dictionary, hp: float, profile: Dictionary, part := "main_g") -> float:
	Wounds.add(body, part, "coupure", 0.5, profile)
	body["cause"] = "hemorragie"
	return maxf(0.0, hp - 3.0)


## Tout le sang qu'on perd, en points de vie par heure.
static func bleeding(body: Dictionary) -> float:
	return float(body["sang"]) + Wounds.bleeding(body)


## Poser un pansement sans dire où : sur un saignement qu'aucune blessure ne porte (ancienne
## sauvegarde), sinon sur la blessure qui en a le plus besoin. Renvoie faux s'il n'y avait rien
## à panser. Pour panser un endroit précis : Wounds.treat.
static func bandage(body: Dictionary, profile: Dictionary, strength := 6.0) -> bool:
	if float(body["sang"]) > 0.0:
		body["sang"] = maxf(0.0, float(body["sang"]) - strength * Traits.factor(profile, "soin"))
		return true
	var soin := {"action": "panser", "pans": "bandage", "force": strength}
	var part := Wounds.best_part(body, soin)
	if part == "":
		return false
	return Wounds.treat(body, part, soin, {"soigneur": profile})["ok"]


## Désinfecter sans dire où : divise le risque de toutes les morsures encore fraîches, et
## nettoie les plaies nues qui les portent. Renvoie vrai s'il y en avait.
static func disinfect(body: Dictionary, profile: Dictionary) -> bool:
	var utile := false
	for w: Dictionary in body.get("plaies", []):
		if w["genre"] in ["morsure", "griffure"] and w["pans"] == "" and float(w["age"]) <= EXPOSURE_WINDOW:
			w["sale"] = float(w["sale"]) * 0.1
	for e: Dictionary in body["expo"]:
		if not e.get("soignee", false):
			e["chance"] = float(e["chance"]) * DISINFECT_FACTOR / Traits.factor(profile, "desinfection")
			e["soignee"] = true
			utile = true
	return utile


## Une dose d'antibiotiques : l'infection cesse d'avancer pendant une demi-journée, sans guérir.
static func antibiotics(body: Dictionary) -> void:
	body["antibio"] = minf(float(body["antibio"]) + ANTIBIO_HOURS * HOUR, 2.0 * ANTIBIO_HOURS * HOUR)
	if float(body["rhume"]) > 0.0:
		body["rhume"] = float(body["rhume"]) * 0.5


## Le remède : il guérit pour de bon.
static func cure(body: Dictionary) -> void:
	body["infection"] = -1.0
	body["expo"] = []


## Boire. "source" : "sure", "robinet", "riviere", "pluie". "risque" : chance que l'eau du robinet contamine.
static func drink(body: Dictionary, amount: float, source: String, risque: float, profile: Dictionary, rng: RandomNumberGenerator) -> Array:
	var events: Array = []
	body["soif"] = minf(100.0, float(body["soif"]) + amount)
	if source == "robinet" and rng.randf() < risque * Traits.factor(profile, "infection"):
		if float(body["infection"]) < 0.0:
			body["infection"] = 0.0
	elif source == "riviere" and rng.randf() < 0.3 * Traits.factor(profile, "intox"):
		body["intox"] = maxf(float(body["intox"]), 10.0 * HOUR)
		events.append("intox")
	return events


## Manger. "avarie" : vrai si l'aliment est gâté.
static func eat(body: Dictionary, amount: float, water: float, avarie: bool, profile: Dictionary, rng: RandomNumberGenerator) -> Array:
	var events: Array = []
	# Abattu, on n'a plus d'appétit : le même repas cale moins.
	body["faim"] = minf(100.0, float(body["faim"]) + amount * RATION * Traits.factor(profile, "cuisine") * Mood.appetite(body))
	body["soif"] = clampf(float(body["soif"]) + water, 0.0, 100.0)
	if avarie and rng.randf() < 0.7 * Traits.factor(profile, "intox"):
		body["intox"] = maxf(float(body["intox"]), 12.0 * HOUR)
		events.append("intox")
	return events


## Un poison avalé (champignon) : malade à coup sûr, pendant "heures" heures.
static func poison(body: Dictionary, heures: float) -> Array:
	body["intox"] = maxf(float(body["intox"]), heures * HOUR)
	return ["intox"]


## Les poisons qui ne préviennent pas. Avalés, rien ne se passe pendant des heures ; quand le mal
## se montre, il est trop tard pour vomir. "quoi" : "amanite" ou "botulisme".
##   amanite   : dix heures sans rien, un jour à vomir, un jour où l'on se croit guéri, puis le foie
##   botulisme : un jour sans rien, puis la vue se trouble et les forces s'en vont
const LENTS := {
	"amanite": {"debut": [8.0, 14.0], "mal": 24.0, "repit": 24.0, "fin": 60.0, "tue": 0.7},
	"botulisme": {"debut": [18.0, 36.0], "mal": 0.0, "repit": 0.0, "fin": 72.0, "tue": 0.45},
}

static func slow_poison(body: Dictionary, quoi: String, rng: RandomNumberGenerator) -> void:
	if body.has("lent"):
		return
	var p: Dictionary = LENTS[quoi]
	body["lent"] = {"quoi": quoi, "t": 0.0, "debut": rng.randf_range(float(p["debut"][0]), float(p["debut"][1])), "tue": rng.randf() < float(p["tue"])}


## Où en est ce poison : "" (rien ne se voit), "mal" (on vomit), "repit", "fin".
static func poison_phase(body: Dictionary) -> String:
	if not body.has("lent"):
		return ""
	var l: Dictionary = body["lent"]
	var p: Dictionary = LENTS[l["quoi"]]
	var h := float(l["t"]) - float(l["debut"])
	if h < 0.0:
		return ""
	if h < float(p["mal"]):
		return "mal"
	return "repit" if h < float(p["mal"]) + float(p["repit"]) else "fin"


## Le fait avancer ; renvoie la vie qu'il prend (points par heure).
static func _slow_poison(body: Dictionary, dt: float, rng: RandomNumberGenerator, events: Array) -> float:
	if not body.has("lent"):
		return 0.0
	var l: Dictionary = body["lent"]
	var p: Dictionary = LENTS[l["quoi"]]
	var avant := poison_phase(body)
	l["t"] = float(l["t"]) + dt / HOUR
	var ici := poison_phase(body)
	if ici == "mal":
		if avant != "mal":
			events.append("intox")
		body["intox"] = maxf(float(body["intox"]), 2.0 * dt)
		return 0.8
	if ici != "fin":
		return 0.0
	if float(l["t"]) - float(l["debut"]) > float(p["mal"]) + float(p["repit"]) + float(p["fin"]):
		body.erase("lent")    # le corps a tenu
		return 0.0
	return 160.0 / float(p["fin"]) if l["tue"] else 60.0 / float(p["fin"])


# --- Ce que le joueur en perçoit ---

## Effets sur le jeu : {vitesse, endurance, flou, tremble}, plus ceux des blessures
## (boite, course, coup, coup_lent, gestes, portage, douleur : voir Wounds.apply) et ceux du
## moral (tunnel, abattu : voir Mood.apply).
static func effects(body: Dictionary, hp: float, profile: Dictionary) -> Dictionary:
	var vitesse := 1.0
	var endurance := Traits.factor(profile, "endurance")
	var flou := 0.0
	var tremble := 0.0
	var faim: float = body["faim"]
	var soif: float = body["soif"]
	var fatigue: float = body["fatigue"]
	var temp: float = body["temp"]
	if faim < 30.0:
		endurance *= lerpf(0.5, 1.0, faim / 30.0)
	if faim < 10.0:
		vitesse *= 0.85
	if soif < 30.0:
		endurance *= lerpf(0.4, 1.0, soif / 30.0)
	if soif < 12.0:
		vitesse *= 0.85
		flou = maxf(flou, 0.35)
	if fatigue > 70.0:
		endurance *= lerpf(1.0, 0.4, (fatigue - 70.0) / 30.0)
		flou = maxf(flou, (fatigue - 70.0) / 30.0 * 0.5)
	# Le frisson monte avec le froid, puis cesse : en hypothermie profonde le corps ne lutte
	# plus. Restent des mains gourdes et une tête qui s'embrouille (voir plus bas).
	var engourdi := temp < HYPOTHERMIE
	if temp < 36.0 and not engourdi:
		tremble = maxf(tremble, clampf((36.0 - temp) / 2.0, 0.0, 1.0))
	if engourdi:
		flou = maxf(flou, 0.5)
	if temp < 35.0:
		vitesse *= 0.85
		endurance *= 0.7
	match stage(body):
		1:
			endurance *= 0.7
			flou = maxf(flou, 0.2)
		2:
			endurance *= 0.4
			vitesse *= 0.75
			flou = maxf(flou, 0.6)
	if float(body["intox"]) > 0.0:
		endurance *= 0.6
	if poison_phase(body) == "fin":
		vitesse *= 0.75
		endurance *= 0.4
		if body["lent"]["quoi"] == "botulisme":
			flou = maxf(flou, 0.6)
	if hp < 30.0:
		vitesse *= 0.85
		flou = maxf(flou, 0.3)
	# Les blessures : boiterie, bras qui lâche, vue trouble, douleur.
	var effets := Mood.apply(Wounds.apply({"vitesse": vitesse, "endurance": endurance, "flou": flou, "tremble": tremble}, body), body)
	if engourdi:
		effets["gestes"] = float(effets.get("gestes", 1.0)) * GESTES_GOURDS
		effets["engourdi"] = true
	return effets


# --- La charge : ce qu'on porte pèse sur les jambes et sur le souffle ---

## Kilos ressentis qu'on porte sans y penser, et kilos au-delà desquels on n'avance presque plus.
const CHARGE_LIBRE := 6.0
const CHARGE_MAX := 32.0


## Encombrement de 0 (on ne sent rien) à 1 (on ploie) et un peu au-delà, selon les kilos
## ressentis (Grid.felt_weight) et la carrure du personnage (trait « portage »).
## "portage" : ce qu'il reste de force avec un bras ou des côtes blessés (effets["portage"]).
static func burden(kilos: float, profile: Dictionary, portage := 1.0) -> float:
	var carrure := Traits.factor(profile, "portage") * maxf(0.2, portage)
	return clampf((kilos - CHARGE_LIBRE * carrure) / ((CHARGE_MAX - CHARGE_LIBRE) * carrure), 0.0, 1.3)


## Ajoute l'effet de la charge aux effets du corps : on ralentit et on s'essouffle peu à peu.
## Jamais de mur : même écrasé de poids, on avance encore.
static func apply_burden(effets: Dictionary, charge: float) -> Dictionary:
	var lent := 1.0 - 0.45 * minf(charge, 1.0) - 0.8 * maxf(charge - 1.0, 0.0)
	effets["vitesse"] = float(effets.get("vitesse", 1.0)) * lent
	effets["endurance"] = float(effets.get("endurance", 1.0)) / (1.0 + 1.6 * charge)
	effets["charge"] = charge
	return effets


## La charge dite en mots ("" tant qu'on ne la sent pas). "sac" : on a un sac sur le dos.
static func burden_words(charge: float, sac: bool) -> String:
	if charge < 0.15:
		return ""
	if charge < 0.4:
		return "Tu sens le poids de ton sac" if sac else "Tu es encombré"
	if charge < 0.7:
		return "Ton sac te scie les épaules" if sac else "Ce que tu portes te tire sur les bras"
	if charge < 1.0:
		return "Tu ploies sous la charge"
	return "Tu peux à peine avancer sous ce poids"


## L'état du joueur dit en mots, sans chiffres. Avec "precis" (thermomètre ou savoir médical),
## la température s'affiche et la fièvre est nommée.
static func describe(body: Dictionary, hp: float, precis: bool, profile: Dictionary = {}) -> Array[String]:
	var out: Array[String] = []
	if hp < 25.0:
		out.append("Tu tiens à peine debout.")
	elif hp < 55.0:
		out.append("Tu es mal en point.")
	elif hp < 85.0:
		out.append("Tu as mal.")
	var sang := bleeding(body)
	if sang > 25.0:
		out.append("Ton sang jaillit. Il faut appuyer, serrer, tout de suite.")
	elif sang > 6.0:
		out.append("Tu saignes beaucoup.")
	elif sang > 0.0:
		out.append("Tu saignes.")
	var soif: float = body["soif"]
	if soif < 12.0:
		out.append("Tu es déshydraté : ta bouche est sèche, ta tête tourne.")
	elif soif < 35.0:
		out.append("Tu as très soif.")
	elif soif < 60.0:
		out.append("Tu as soif.")
	var faim: float = body["faim"]
	if faim < 10.0:
		out.append("Tu es affamé : tes jambes flageolent.")
	elif faim < 30.0:
		out.append("Tu as très faim.")
	elif faim < 55.0:
		out.append("Tu as faim.")
	var fatigue: float = body["fatigue"]
	if fatigue > 90.0:
		out.append("Tu tombes de sommeil.")
	elif fatigue > 70.0:
		out.append("Tu es épuisé.")
	elif fatigue > 50.0:
		out.append("Tu es fatigué.")
	var temp: float = body["temp"]
	if temp < HYPOTHERMIE:
		out.append("Tu ne sens plus tes doigts. Tu ne trembles même plus.")
	elif temp < 35.0:
		out.append("Tu grelottes sans pouvoir t'arrêter.")
	elif temp < 36.2:
		out.append("Tu as froid.")
	elif temp > 38.3:
		out.append("Tu as de la fièvre." if precis else "Tu as chaud, puis froid. Tu transpires.")
	if float(body["mouille"]) > 0.5:
		out.append("Tu es trempé.")
	elif float(body["mouille"]) > 0.15:
		out.append("Tes vêtements sont humides.")
	if float(body["intox"]) > 0.0:
		out.append("Ton ventre se tord.")
	if poison_phase(body) == "fin":
		out.append("Ta peau et le blanc de tes yeux ont jauni." if body["lent"]["quoi"] == "amanite" else "Tu vois double. Ta langue est lourde, tes bras ne répondent plus.")
	if float(body["rhume"]) > 0.0:
		out.append("Tu as pris froid : ta gorge gratte.")
	if (body["expo"] as Array).any(func(e: Dictionary) -> bool: return e.get("genre", "") != "griffure"):
		out.append("La morsure te lance.")
	out.append_array(Wounds.summary(body))
	out.append_array(Hygiene.words(body))
	out.append_array(Mood.words(body, profile))
	if stage(body) >= 2:
		out.append("Ta vue se trouble. Quelque chose ne va vraiment pas.")
	if out.is_empty():
		out.append("Tu te sens bien.")
	if precis:
		out.append("Température : %.1f °C." % temp)
	return out


## De quoi on est mort, en mots.
static func death_text(cause: String) -> String:
	match cause:
		"soif":
			return "Tu es mort de soif."
		"faim":
			return "Tu es mort de faim."
		"froid":
			return "Le froid t'a emporté."
		"hemorragie":
			return "Tu t'es vidé de ton sang."
		"poison":
			return "Ce que tu avais mangé t'a tué, des jours après."
		"infection":
			return "La maladie t'a emporté."
		"septicemie":
			return "Ta plaie s'est infectée. Elle t'a emporté."
		"bombe":
			return "Tu étais trop près quand la bombe est tombée."
		"feu":
			return "Tu as brûlé."
		"choc":
			return "Le choc t'a tué."
		"balle":
			return "Une balle t'a emporté."
		"coups":
			return "Les coups t'ont tué."
		_:
			return "Ils t'ont eu."
