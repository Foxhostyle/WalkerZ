extends RefCounted
## Les survivants : ce que deviennent les habitants qui se terrent après l'annonce. Règles
## pures sur la fiche d'un habitant (voir population.gd) ; l'hôte (scripts/habitants.gd) leur
## donne ce qu'elles demandent à savoir (ce qu'il reste chez eux, l'heure, qui approche) et
## applique ce qu'elles décident (un objet pris dans un meuble, une planche clouée, un mot).
##
## Ce que la fiche d'un habitant porte en plus (clés facultatives : une ancienne sauvegarde
## les reçoit au premier passage, voir repair) :
##   temp     : tempérament, tiré à la naissance ("serviable", "mefiant", "apeure", "hostile", "desespere")
##   faim, soif : 100 = repu, 0 = à bout
##   sac      : ce qu'il porte sur lui : [{type, etat}] ; il y puise, il y range ce qu'il rapporte
##   conf     : confiance envers chaque joueur : {pseudo: de -100 à 100} ; elle ne se lit qu'en mots
##   demande  : ce dont il a besoin et l'a dit ("eau", "manger", "pansement", "antibio"), ou ""
##   deuil    : heure à laquelle il a perdu quelqu'un de sa maison (absent : personne)
##   mordu    : vrai s'il a été mordu et vit encore (il le cache)
##   echecs   : sorties revenues les mains vides, de suite
##   seul     : heure depuis laquelle il est seul chez lui
##   cible    : bâtiment où il va chercher ; suit : pseudo du joueur qu'il accompagne ; suit_fin
##   veille   : vrai s'il a de la lumière ce soir
##   avert    : {pseudo: nombre d'avertissements déjà donnés à cet intrus}
## États ajoutés à "etat" : "cherche" (il sort chercher), "rentre", "suit", "garde", "agresse".

const Items := preload("res://scripts/items.gd")

const HOUR := 3600.0
const DAY := 86400.0

const TEMPERAMENTS := ["serviable", "mefiant", "apeure", "hostile", "desespere"]
## Sur cent habitants : la méfiance domine, l'hostilité franche est rare.
const PARTS := {"serviable": 22, "mefiant": 34, "apeure": 22, "hostile": 12, "desespere": 10}
## La confiance qu'il accorde à un inconnu.
const DEPART := {"serviable": 15.0, "mefiant": -10.0, "apeure": -5.0, "hostile": -35.0, "desespere": 0.0}

const FAIM_PAR_HEURE := 1.7        # comme un joueur : à vide en deux jours et demi
const SOIF_PAR_HEURE := 2.0        # terré, sans effort : à vide en deux jours
const FAIM_TUE := 1.2              # points de vie par heure, le ventre vide
const SOIF_TUE := 4.0
const MANGE_SOUS := 55.0           # il mange ou boit dès qu'il descend sous ce niveau
const SORT_SOUS := 40.0            # sans rien chez lui, il sort quand il descend sous celui-là
const PLUIE_BOIT := 25.0           # un jour de pluie, ce que les seaux dehors lui rendent par heure
const CADENCE := 600.0             # un survivant fait le point toutes les dix minutes de jeu
const RESERVE_PARTS := 6           # parts de nourriture par personne pour se sentir à l'abri : il cloue alors sa porte
const PRISE_MAX := 4               # objets qu'il rapporte d'une sortie
const RAYON_SORTIE := 90.0         # il ne va pas chercher plus loin de chez lui
const FOYER_MAX := 3               # personnes au plus dans une maison de survivants
const SEUL_JOURS := 0.75           # seul depuis ce temps, il songe à rejoindre des voisins
const ECHECS_PART := 3             # sorties vides de suite avant de quitter la vallée
const SUIT_HEURES := 4.0           # il accompagne un joueur ce temps-là, au plus
const BRUIT_REPAS := 5.0           # une boîte qu'on ouvre, une casserole : ça s'entend de la pièce voisine
const LUEUR := 24.0                # une fenêtre éclairée la nuit se voit de cette distance
const LUEUR_CHANCE := 0.3          # chance, à chaque point, qu'un mort à portée la remarque
const SOMBRE := 0.01               # chance par heure qu'un désespéré en deuil se mette à parler comme quelqu'un qui s'en va
const SOMBRE_HEURES := 12.0        # il le laisse entendre au moins ce temps-là : on peut encore venir le voir
const DESESPOIR_DEUIL := 0.02      # chance par heure, ensuite, s'il est seul…
const DESESPOIR_ENTOURE := 0.003   # … et si quelqu'un vit avec lui
## Part des foyers qui, au moment de se terrer, ont de quoi clouer (un marteau, des clous, quelques planches).
const OUTILLES := {"serviable": 0.35, "mefiant": 0.55, "apeure": 0.5, "hostile": 0.4, "desespere": 0.1}
const PLANCHES_FOYER := [2, 4]     # planches qu'un foyer outillé remonte de sa cave
const DESESPOIR_MORDU := 0.25      # … et mordu, la fièvre venue

const COUP_DEGATS := 9.0           # ce que fait un habitant qui frappe, à mains nues ou avec ce qu'il a
const COUP_DELAI := 1.6            # secondes entre deux coups
const COUP_PORTEE := 1.9
const LACHE_A := 16.0              # distance à laquelle il renonce à poursuivre
const FUITE_JOUEUR := 600.0        # secondes de jeu qu'il passe à fuir un joueur avant d'oser revenir
const VOIT := 9.0                  # distance à laquelle il réagit à un joueur

## Ce que les actes d'un joueur font à la confiance.
const ACTES := {"vol": -30.0, "coup": -70.0, "mort_proche": -100.0, "intrusion": -6.0, "menace": -15.0, "sang": -6.0,
	"soin": 20.0, "acheve": -10.0}

const SOINS := ["bandage", "bandes", "desinfectant", "antibiotiques", "antidouleur", "alcool", "fil", "attelle", "plantain"]
const PLAISIRS := ["cigarettes", "alcool"]
const UTILES := ["allumettes", "briquet", "lampe", "piles", "couteau", "marteau", "clous", "planche", "hache", "corde", "ruban",
	"ouvre_boite", "bouteille", "casserole", "savon", "radio", "pied_de_biche", "scie", "munitions", "cartouches", "pistolet", "fusil", "batte"]


# --- Naissance ---

## Tire un tempérament.
static func draw_temper(rng: RandomNumberGenerator) -> String:
	var total := 0
	for t: String in TEMPERAMENTS:
		total += int(PARTS[t])
	var tire := rng.randi() % total
	for t: String in TEMPERAMENTS:
		tire -= int(PARTS[t])
		if tire < 0:
			return t
	return "mefiant"


## Le tempérament d'une fiche qui n'en a pas (ancienne sauvegarde) : toujours le même pour le
## même personnage de la même partie.
static func temper_for(id: int, graine: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([id, graine, 4177])
	return draw_temper(rng)


## À la naissance d'un habitant : son tempérament, et ce qu'il a dans le ventre. Tout découle
## de son numéro et de la graine de la partie : rien n'est pris au hasard commun.
static func born(a: Dictionary, graine: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(a.get("id", 0)), graine, 4177])
	a["temp"] = draw_temper(rng)
	a["faim"] = rng.randf_range(70.0, 95.0)
	a["soif"] = rng.randf_range(70.0, 95.0)
	a["sac"] = []
	a["conf"] = {}


## Complète une fiche venue d'une ancienne sauvegarde. Ne tire rien au hasard du moment.
static func repair(a: Dictionary, graine: int) -> void:
	if not a.has("temp") or not TEMPERAMENTS.has(a["temp"]):
		a["temp"] = temper_for(int(a.get("id", 0)), graine)
	if not a.has("faim"):
		a["faim"] = 80.0
	if not a.has("soif"):
		a["soif"] = 80.0
	if typeof(a.get("sac")) != TYPE_ARRAY:
		a["sac"] = []
	if typeof(a.get("conf")) != TYPE_DICTIONARY:
		a["conf"] = {}


## Vrai si cet habitant est de ceux qui tiennent : vivant, pas en train de fuir la vallée.
static func is_survivor(a: Dictionary, phase: String) -> bool:
	return a.get("kind", "") == "civil" and a.get("mode", "") != "dead" and phase != "normal" \
		and a.get("etat", "") in ["cache", "maison", "cherche", "rentre", "suit", "garde", "agresse"]


# --- La confiance ---

static func trust(a: Dictionary, pseudo: String) -> float:
	return float((a.get("conf", {}) as Dictionary).get(pseudo, DEPART.get(a.get("temp", "mefiant"), 0.0)))


static func shift(a: Dictionary, pseudo: String, delta: float) -> float:
	if typeof(a.get("conf")) != TYPE_DICTIONARY:
		a["conf"] = {}
	var v := clampf(trust(a, pseudo) + delta, -100.0, 100.0)
	a["conf"][pseudo] = v
	return v


## La confiance en cinq tons : "ennemi", "hostile", "reserve", "cordial", "proche". C'est le
## ton qui choisit les mots ; le chiffre ne sort jamais d'ici.
static func band(conf: float) -> String:
	if conf <= -60.0:
		return "ennemi"
	if conf < -20.0:
		return "hostile"
	if conf < 20.0:
		return "reserve"
	if conf < 55.0:
		return "cordial"
	return "proche"


# --- Le ventre ---

## Le temps passe : faim et soif montent. Renvoie ce qu'il perd de vie (ventre ou gorge vide).
## "pluie" : il pleut, et il a de quoi recueillir l'eau.
static func needs(a: Dictionary, dt: float, pluie := false) -> float:
	var h := dt / HOUR
	var dort: bool = a.get("mode", "") == "sleep"
	a["faim"] = maxf(0.0, float(a.get("faim", 80.0)) - FAIM_PAR_HEURE * h * (0.6 if dort else 1.0))
	a["soif"] = maxf(0.0, float(a.get("soif", 80.0)) - SOIF_PAR_HEURE * h * (0.6 if dort else 1.0))
	if pluie:
		a["soif"] = minf(100.0, float(a["soif"]) + PLUIE_BOIT * h)
	var perte := 0.0
	if float(a["faim"]) <= 0.0:
		perte += FAIM_TUE * h
	if float(a["soif"]) <= 0.0:
		perte += SOIF_TUE * h
	return perte


## Ce qu'une part de cet objet rend : {faim, soif}. Rien pour ce qui ne se mange pas tel quel
## (riz sec, viande crue), ce qui est gâté, ce qui empoisonne.
static func portion(type: String, etat: Dictionary, t: float) -> Dictionary:
	var rien := {"faim": 0.0, "soif": 0.0}
	if not Items.TYPES.has(type) or Items.is_spoiled(etat, t):
		return rien
	var info: Dictionary = Items.TYPES[type]
	if type == "conserve":
		return {"faim": 35.0, "soif": 6.0}    # il a de quoi l'ouvrir
	if info.has("mange"):
		var m: Dictionary = info["mange"]
		if m.get("cru", false) or m.has("toxique"):
			return rien
		return {"faim": float(m["faim"]), "soif": maxf(0.0, float(m.get("eau", 0.0)))}
	if info.has("boit"):
		return {"faim": 0.0, "soif": float(info["boit"])}
	return rien


static func is_food(type: String, etat: Dictionary, t: float) -> bool:
	return float(portion(type, etat, t)["faim"]) > 0.0


static func is_drink(type: String, etat: Dictionary, t: float) -> bool:
	var p := portion(type, etat, t)
	return float(p["soif"]) > 0.0 and float(p["faim"]) <= 0.0


## Il prend une part de cet objet ({type, etat}, modifié sur place). Renvoie {faim, soif,
## fini (l'objet est vide), reste (ce qu'il devient vide : "bouteille", "boite_vide", ou "")}.
static func consume(a: Dictionary, e: Dictionary, t: float) -> Dictionary:
	var type: String = e["type"]
	var etat: Dictionary = e.get("etat", {})
	var p := portion(type, etat, t)
	a["faim"] = minf(100.0, float(a.get("faim", 0.0)) + float(p["faim"]))
	a["soif"] = minf(100.0, float(a.get("soif", 0.0)) + float(p["soif"]))
	var q := Items.quantity(type, etat) - 1
	var reste := ""
	if q > 0:
		etat["q"] = q
		e["etat"] = etat
	else:
		reste = "boite_vide" if type == "conserve" else str(Items.TYPES[type].get("vide", ""))
	return {"faim": p["faim"], "soif": p["soif"], "fini": q <= 0, "reste": reste, "robinet": etat.get("eau", "sure") == "robinet" or etat.get("robinet", false)}


## Parts qu'il reste dans cette liste d'objets : {manger, boire}.
static func stock(objets: Array, t: float) -> Dictionary:
	var manger := 0
	var boire := 0
	for e: Dictionary in objets:
		var etat: Dictionary = e.get("etat", {})
		if is_food(e["type"], etat, t):
			manger += Items.quantity(e["type"], etat)
		elif is_drink(e["type"], etat, t):
			boire += Items.quantity(e["type"], etat)
	return {"manger": manger, "boire": boire}


## Ce qu'il emporte d'un lieu qu'il fouille, par ordre d'envie : à manger et à boire d'abord,
## puis de quoi soigner, puis de quoi clouer. "objets" : [{type, etat}] ; renvoie leurs rangs.
static func picks(a: Dictionary, objets: Array, t: float, max_n := PRISE_MAX) -> Array:
	var notes := []
	for i in objets.size():
		var e: Dictionary = objets[i]
		var etat: Dictionary = e.get("etat", {})
		var note := 0.0
		if is_food(e["type"], etat, t):
			note = 10.0 + (5.0 if float(a.get("faim", 80.0)) < SORT_SOUS else 0.0)
		elif is_drink(e["type"], etat, t):
			note = 10.0 + (6.0 if float(a.get("soif", 80.0)) < SORT_SOUS else 0.0)
		elif SOINS.has(e["type"]):
			note = 6.0
		elif e["type"] in ["planche", "clous", "marteau"]:
			note = 4.0
		elif e["type"] in ["allumettes", "briquet", "lampe", "piles", "couteau"]:
			note = 2.0
		if note > 0.0:
			notes.append([note, i])
	notes.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0] or (x[0] == y[0] and x[1] < y[1]))
	var out := []
	for n: Array in notes.slice(0, max_n):
		out.append(int(n[1]))
	return out


## Ce qu'un foyer sort de sa cave en se terrant : la liste des objets (vide : rien). Le même
## foyer de la même partie sort toujours la même chose ; "temp" : celui qui en décide.
static func toolkit(maison: int, graine: int, temp: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([maison, graine, 9311])
	if rng.randf() >= float(OUTILLES.get(temp, 0.0)):
		return []
	var out := ["marteau", "clous"]
	for i in rng.randi_range(int(PLANCHES_FOYER[0]), int(PLANCHES_FOYER[1])):
		out.append("planche")
	return out


# --- Faire le point (toutes les dix minutes de jeu) ---

## Ce qu'il décide, dans l'ordre : une liste d'actes que l'hôte applique.
## ctx : heure (0 à 24), chez_lui, manger, boire (parts à portée : chez lui et sur lui),
##       planches, clous, marteau (ce qu'il a pour clouer), porte_planches, fenetres_nues,
##       foyer (vivants de sa maison, lui compris), morts_pres (un mort rôde), attend (il
##       vient de sortir : pas tout de suite), t, rng.
## Actes : "manger", "boire", "sortir", "declouer", "clouer_porte", "clouer_fenetre", "dormir",
##         "veiller", "eteindre", "rejoindre", "partir", "en_finir".
static func decide(a: Dictionary, ctx: Dictionary) -> Array:
	var out := []
	var rng: RandomNumberGenerator = ctx.get("rng", null)
	var heure := float(ctx.get("heure", 12.0))
	var nuit := heure >= 22.0 or heure < 6.0
	var soir := heure >= 18.5 and heure < 22.0
	var chez_lui: bool = ctx.get("chez_lui", true)
	var manger := int(ctx.get("manger", 0))
	var boire := int(ctx.get("boire", 0))
	var faim := float(a.get("faim", 80.0))
	var soif := float(a.get("soif", 80.0))
	var foyer := maxi(1, int(ctx.get("foyer", 1)))
	var t := float(ctx.get("t", 0.0))
	var dt_h := CADENCE / HOUR
	if a.get("etat", "") in ["cherche", "rentre", "agresse"]:
		return out    # en route : il ira au bout
	# Le désespoir : avec retenue. Un deuil, ou la fièvre après la morsure.
	if a.get("temp", "") == "desespere" and rng != null and a.get("etat", "") != "suit":
		var p := 0.0
		if a.get("mordu", false) and a.get("sante", "sain") == "malade":
			p = DESESPOIR_MORDU
		elif a.has("deuil"):
			if not a.has("sombre"):
				if t > float(a.get("sombre_non", -INF)) and rng.randf() < 1.0 - exp(-SOMBRE * dt_h):
					a["sombre"] = t
			elif t - float(a["sombre"]) > SOMBRE_HEURES * HOUR:
				p = DESESPOIR_DEUIL if foyer <= 1 else DESESPOIR_ENTOURE
		if p > 0.0 and rng.randf() < 1.0 - exp(-p * dt_h):
			return ["en_finir"]
	if a.get("etat", "") in ["suit", "garde"]:
		# Il accompagne ou garde : il mange ce qu'il a sur lui, et rentre quand il n'en peut plus.
		if soif < MANGE_SOUS and boire > 0:
			out.append("boire")
		if faim < MANGE_SOUS and manger > 0:
			out.append("manger")
		if faim < SORT_SOUS * 0.6 or soif < SORT_SOUS * 0.6 or t > float(a.get("suit_fin", INF)):
			out.append("rentrer")
		return out
	if soif < MANGE_SOUS and boire > 0:
		out.append("boire")
	if faim < MANGE_SOUS and manger > 0:
		out.append("manger")
	# Plus rien : il faut sortir. Pas en pleine nuit, sauf s'il n'en peut plus.
	var presse := (faim < SORT_SOUS and manger <= 0) or (soif < SORT_SOUS and boire <= 0)
	var a_bout := (faim < 15.0 and manger <= 0) or (soif < 15.0 and boire <= 0)
	if presse and chez_lui and (not nuit or a_bout) and (not (ctx.get("morts_pres", false) or ctx.get("attend", false)) or a_bout):
		if int(a.get("echecs", 0)) >= ECHECS_PART and a.get("temp", "") != "desespere":
			out.append("partir")
		elif int(ctx.get("porte_planches", 0)) > 0:
			out.append("declouer")
		else:
			out.append("sortir")
		return out
	if not chez_lui:
		return out
	if nuit:
		out.append("dormir")
		if a.get("veille", false):
			out.append("eteindre")
		return out
	# De jour : se barricader, tant que rien ne rôde (le marteau s'entend de la rue).
	if ctx.get("marteau", false) and int(ctx.get("clous", 0)) >= 3 and int(ctx.get("planches", 0)) > 0 and not ctx.get("morts_pres", false) and not soir:
		if int(ctx.get("fenetres_nues", 0)) > 0:
			out.append("clouer_fenetre")
		elif int(ctx.get("porte_planches", 0)) < 2 and manger >= RESERVE_PARTS * foyer:
			out.append("clouer_porte")
	# Le soir : de la lumière, pour ceux qui n'ont pas trop peur ou pas la prudence de s'en passer.
	if soir and a.get("temp", "") in ["serviable", "hostile", "desespere"]:
		if not a.get("veille", false):
			out.append("veiller")
	elif a.get("veille", false):
		out.append("eteindre")
	# Seul depuis longtemps : rejoindre des voisins.
	if foyer <= 1 and a.has("seul") and t - float(a["seul"]) > SEUL_JOURS * DAY and a.get("temp", "") != "hostile" \
			and not out.has("clouer_porte") and int(ctx.get("porte_planches", 0)) == 0:
		out.append("rejoindre")
	return out


## Vrai si ce foyer accepte quelqu'un de plus. "temps" : tempéraments de ceux qui y vivent.
static func welcomes(temps: Array) -> bool:
	if temps.is_empty() or temps.size() >= FOYER_MAX:
		return false
	return not temps.has("hostile") and (temps.has("serviable") or temps.has("apeure") or temps.has("desespere"))


# --- Devant un joueur ---

## Ce qu'il fait d'un joueur qui approche.
## s : dist, chez_lui (le joueur est entré chez lui, lui présent), arme (le joueur tient une
##     arme), vise (… et la pointe sur lui, de près), sang (0 propre, 1 taché, 2 couvert),
##     conf, avert (avertissements déjà donnés), blesse (il vient d'être frappé par ce joueur).
## Renvoie {dire (catégorie de phrase, "" : rien), agir ("", "fuir", "attaquer", "reculer"),
##          conf (ce que la scène change à la confiance), avert (nouveau compte)}.
static func react(a: Dictionary, s: Dictionary) -> Dictionary:
	var temp: String = a.get("temp", "mefiant")
	var conf := float(s.get("conf", 0.0))
	var ton := band(conf)
	var avert := int(s.get("avert", 0))
	var out := {"dire": "", "agir": "", "conf": 0.0, "avert": avert}
	if ton == "ennemi":
		match temp:
			"hostile", "mefiant":
				out["agir"] = "attaquer"
				out["dire"] = "attaque"
			"desespere":
				out["dire"] = "desespere_ennemi"
			_:
				out["agir"] = "fuir"
				out["dire"] = "fuite"
		return out
	if s.get("vise", false):
		out["conf"] = float(ACTES["menace"])
		match temp:
			"hostile":
				out["agir"] = "attaquer" if conf + float(ACTES["menace"]) <= -45.0 else "reculer"
				out["dire"] = "menace_hostile"
			"apeure":
				out["agir"] = "fuir"
				out["dire"] = "menace_apeure"
			"desespere":
				out["dire"] = "menace_desespere"
				out["conf"] = 0.0
			_:
				out["agir"] = "reculer"
				out["dire"] = "menace"
		return out
	if int(s.get("sang", 0)) >= 2 and ton != "proche":
		out["conf"] = float(ACTES["sang"])
		if temp == "apeure":
			out["agir"] = "fuir"
			out["dire"] = "sang_apeure"
		else:
			out["dire"] = "sang"
		return out
	if s.get("chez_lui", false) and conf < 20.0:
		out["avert"] = avert + 1
		out["conf"] = float(ACTES["intrusion"])
		match temp:
			"serviable":
				out["dire"] = "intrus_serviable"
				out["conf"] = 0.0
			"desespere":
				out["dire"] = "intrus_desespere"
				out["conf"] = 0.0
			"apeure":
				out["agir"] = "fuir" if avert >= 1 else "reculer"
				out["dire"] = "intrus_apeure"
			_:
				if avert >= 2 or (temp == "hostile" and avert >= 1):
					out["agir"] = "attaquer"
					out["dire"] = "attaque"
				else:
					out["dire"] = "intrus2" if avert >= 1 else "intrus"
		return out
	if temp == "hostile" and ton == "hostile" and float(s.get("dist", 99.0)) < 5.0:
		out["avert"] = avert + 1
		if avert >= 2:
			out["agir"] = "attaquer"
			out["dire"] = "attaque"
		else:
			out["dire"] = "degage"
		return out
	if float(s.get("dist", 99.0)) < 5.0:
		out["dire"] = "salut"
	return out


## Un joueur frappe ou secoue sa porte fermée. s : conf, sang, arme, nuit.
## Renvoie {faire ("ouvrir", "parler", "silence", "menacer"), dire}.
static func answer_door(a: Dictionary, s: Dictionary) -> Dictionary:
	var temp: String = a.get("temp", "mefiant")
	var conf := float(s.get("conf", 0.0))
	var ton := band(conf)
	var louche: bool = int(s.get("sang", 0)) >= 2 or s.get("arme", false)
	if ton == "ennemi":
		return {"faire": "menacer" if temp in ["hostile", "mefiant"] else "silence", "dire": "porte_menace"}
	if ton == "proche" or (ton == "cordial" and not (louche and temp == "apeure")):
		return {"faire": "ouvrir", "dire": "porte_ouvre"}
	match temp:
		"serviable":
			if louche or (s.get("nuit", false) and conf < 10.0):
				return {"faire": "parler", "dire": "porte_prudent"}
			return {"faire": "ouvrir", "dire": "porte_ouvre"}
		"mefiant":
			return {"faire": "parler", "dire": "porte_mefiant"}
		"apeure":
			return {"faire": "silence", "dire": ""} if conf < 10.0 else {"faire": "parler", "dire": "porte_apeure"}
		"hostile":
			return {"faire": "menacer", "dire": "porte_menace"}
	return {"faire": "ouvrir", "dire": "porte_desespere"}


## Ce qu'il lui manque et qu'il ose demander : "eau", "manger", "pansement", "antibio" ou "".
## ctx : manger, boire (parts à portée), proche_malade (quelqu'un de sa maison a la fièvre).
static func want(a: Dictionary, ctx: Dictionary) -> String:
	if float(a.get("soif", 80.0)) < 40.0 and int(ctx.get("boire", 0)) <= 0:
		return "eau"
	if float(a.get("hp", 60.0)) < 40.0 and not has_in_bag(a, ["bandage", "bandes"]):
		return "pansement"
	if ctx.get("proche_malade", false) and not has_in_bag(a, ["antibiotiques"]):
		return "antibio"
	if float(a.get("faim", 80.0)) < 40.0 and int(ctx.get("manger", 0)) <= 0:
		return "manger"
	return ""


static func has_in_bag(a: Dictionary, types: Array) -> bool:
	for e: Dictionary in a.get("sac", []):
		if types.has(e["type"]):
			return true
	return false


## Vrai si cet objet répond à ce besoin.
static func answers(besoin: String, type: String, etat: Dictionary, t: float) -> bool:
	match besoin:
		"eau":
			return is_drink(type, etat, t)
		"manger":
			return is_food(type, etat, t)
		"pansement":
			return type in ["bandage", "bandes", "desinfectant"]
		"antibio":
			return type == "antibiotiques"
	return false


## Un joueur lui tend un objet. s : conf, t.
## Renvoie {prend, dire, conf (ce que le geste change), rend (il tend quelque chose en retour),
##          info (… ou dit quelque chose de vrai), besoin (le geste répond à ce qu'il demandait)}.
static func offered(a: Dictionary, type: String, etat: Dictionary, s: Dictionary) -> Dictionary:
	var temp: String = a.get("temp", "mefiant")
	var conf := float(s.get("conf", 0.0))
	var t := float(s.get("t", 0.0))
	var ton := band(conf)
	var out := {"prend": false, "dire": "refus", "conf": 0.0, "rend": false, "info": false, "besoin": false}
	if not Items.TYPES.has(type):
		return out
	var info: Dictionary = Items.TYPES[type]
	var a_bout := float(a.get("faim", 80.0)) < 25.0 or float(a.get("soif", 80.0)) < 25.0
	if ton == "ennemi" and not (a_bout and float(portion(type, etat, t)["faim"]) + float(portion(type, etat, t)["soif"]) > 0.0):
		out["dire"] = "refus_ennemi"
		return out
	if (info.has("mange") or info.has("boit")) and Items.is_spoiled(etat, t):
		out["dire"] = "refus_avarie"
		out["conf"] = -5.0
		return out
	var besoin: String = a.get("demande", "")
	var valeur := 0.0
	if besoin != "" and answers(besoin, type, etat, t):
		valeur = 35.0
		out["besoin"] = true
	elif is_food(type, etat, t):
		valeur = 20.0 if float(a.get("faim", 80.0)) < 60.0 else 10.0
	elif is_drink(type, etat, t):
		valeur = 20.0 if float(a.get("soif", 80.0)) < 60.0 else 10.0
	elif SOINS.has(type):
		valeur = 15.0
	elif PLAISIRS.has(type):
		valeur = 18.0 if temp == "desespere" else 10.0
	elif UTILES.has(type) or info.has("arme") or info.has("feu"):
		valeur = 18.0 if temp == "hostile" else 12.0
	if valeur <= 0.0:
		out["dire"] = "refus_inutile"
		return out
	if temp == "mefiant" and ton == "hostile":
		valeur *= 0.7    # il prend, sans se livrer
	out["prend"] = true
	out["conf"] = valeur
	out["dire"] = "merci_besoin" if out["besoin"] else "merci"
	var apres := conf + valeur
	# Ce qu'il rend : à qui a répondu à sa demande, toujours ; aux autres, quand la confiance est là.
	if out["besoin"] or apres >= 30.0:
		out["info"] = apres >= 35.0
		out["rend"] = not out["info"] or out["besoin"]
	return out


## Ce qu'il peut donner en retour sans se démunir : le rang dans son sac, ou -1. Jamais ce
## qu'il vient de recevoir, ni à manger ou à boire s'il en manque.
static func gift(a: Dictionary, t: float, sauf := -1) -> int:
	var sac: Array = a.get("sac", [])
	var s := stock(sac, t)
	var best := -1
	var note := 0.0
	for i in sac.size():
		if i == sauf:
			continue
		var e: Dictionary = sac[i]
		var etat: Dictionary = e.get("etat", {})
		var n := 0.0
		if is_food(e["type"], etat, t):
			n = 2.0 if int(s["manger"]) > 4 else 0.0
		elif is_drink(e["type"], etat, t):
			n = 2.0 if int(s["boire"]) > 6 else 0.0
		elif e["type"] == "cle":
			n = 6.0
		elif e["type"] in ["munitions", "cartouches"]:
			n = 5.0
		elif UTILES.has(e["type"]) or SOINS.has(e["type"]):
			n = 3.0
		elif e["type"] in ["boite_vide", "bouteille"]:
			n = 0.0
		else:
			n = 1.0
		if n > note:
			note = n
			best = i
	return best


## Ce qu'il fait quand on lui parle et que la confiance est là : "" (seulement parler),
## "soigner" (le joueur saigne et il a de quoi panser), "suivre", "garder", "rentrer".
## s : conf, blesse (le joueur a une plaie nue qui saigne), foyer, nuit, dans_batiment.
static func favor(a: Dictionary, s: Dictionary) -> String:
	var conf := float(s.get("conf", 0.0))
	var temp: String = a.get("temp", "mefiant")
	match a.get("etat", ""):
		"suit":
			return "garder" if s.get("dans_batiment", false) else "rentrer"
		"garde":
			return "rentrer"
	if s.get("blesse", false) and has_in_bag(a, ["bandage", "bandes"]) and (conf >= 20.0 or (temp == "serviable" and conf >= 0.0)):
		return "soigner"
	if conf >= 55.0 and temp != "hostile" and int(s.get("foyer", 1)) <= 1 and not s.get("nuit", false) \
			and a.get("sante", "sain") != "malade" and float(a.get("faim", 80.0)) > SORT_SOUS and float(a.get("soif", 80.0)) > SORT_SOUS:
		return "suivre"
	return ""


# --- Ce qu'ils disent ---

const PHRASES := {
	"salut": {
		"serviable": ["Vous êtes vivant. C'est déjà ça.", "Ne restez pas dehors.", "Vous tenez le coup ?", "Doucement. Ils entendent tout."],
		"mefiant": ["Restez où vous êtes.", "Qu'est-ce que vous voulez ?", "Je vous vois. Pas plus près.", "On n'a rien pour vous."],
		"apeure": ["Ne me faites pas de mal.", "Chut… ils sont partout.", "Je n'ai rien, je vous jure.", "Parlez moins fort."],
		"hostile": ["Dégagez.", "C'est chez moi, ici.", "Un pas de plus et je cogne.", "Passez votre chemin."],
		"desespere": ["À quoi bon.", "Vous aussi, vous attendez ?", "Il n'y a plus personne.", "Asseyez-vous si vous voulez. Ça ne change rien."],
	},
	"cordial": ["C'est vous. Entrez vite.", "Content de vous revoir en un seul morceau.", "Vous avez mangé, aujourd'hui ?", "On tient. Grâce à vous, un peu."],
	"proche": ["Je commençais à m'inquiéter.", "Tant que vous revenez, je tiens.", "Dites-moi ce qu'il vous faut.", "Faites attention à vous, dehors."],
	"faim": ["Je n'ai rien avalé depuis hier.", "On a fini les boîtes.", "J'ai mal au ventre à force d'avoir faim.", "Il reste trois biscuits. On les compte."],
	"soif": ["Plus une goutte depuis la coupure.", "J'ai la langue comme du carton.", "On a bu l'eau des conserves.", "S'il pouvait pleuvoir…"],
	"peur": ["Ils ont gratté à la porte toute la nuit.", "J'en ai vu un dans le jardin. Il ne bougeait pas.", "Je n'ose plus allumer.", "Quand ça cogne, on ne respire plus."],
	"deuil": ["J'ai enveloppé {lui} dans un drap. Je n'ai pas pu faire plus.", "{Lui} est dans la chambre. Je n'y entre plus.", "Hier encore {il} me parlait."],
	"deuil_loin": ["{Lui} n'est pas rentré{e}. Je sais ce que ça veut dire.", "{Il} était sorti{e} chercher à manger. {Il} n'est pas revenu{e}.", "Je laisse la porte ouverte la nuit. Au cas où. {Il} s'appelait {prenom}."],
	"deuil_bombe": ["La maison est tombée sur {lui}. C'étaient nos avions.", "Ils ont bombardé. {Lui} était dedans.", "On n'a même pas pu dégager {lui}."],
	"deuil_releve": ["{Il} s'est relevé{e}. Ce n'était plus {lui}.", "{Lui} marche encore, quelque part. Ne me demandez pas de vous en parler."],
	"deuil_tue": ["On a tué {lui}. Pas eux. Quelqu'un.", "{Lui} n'avait rien fait à personne."],
	"sombre": ["J'ai rangé ses affaires. J'ai tout rangé.", "Vous voulez mon manteau ? Je n'en aurai plus besoin.", "C'est gentil d'être passé. Vraiment. Il fallait que je le dise à quelqu'un."],
	"sombre_mieux": ["Ça fait du bien de parler à quelqu'un. Revenez, si vous pouvez.", "Je ne savais plus à qui parler. Restez encore un peu."],
	"on_dit": ["On m'a parlé de vous. Restez où vous êtes.", "Je sais ce que vous avez fait. Tout le monde le sait.", "On m'avait prévenu. Partez."],
	"enfants": ["Ma fille est chez ses grands-parents. Le téléphone sonne dans le vide.", "Le car de l'école n'est jamais revenu.", "Mes petits sont à l'autre bout du pays. C'est mieux. Il faut que ce soit mieux.", "J'ai gardé son cartable dans l'entrée."],
	"secours": ["Tenez bon !", "Lâchez-le !", "Courez ! Courez !"],
	"approche": ["Monsieur ? Vous allez bien ?", "Vous saignez… Asseyez-vous, j'appelle quelqu'un.", "Eh ! Ça va ?"],
	"jour": ["Bonjour.", "Belle journée, non ?", "Vous avez goûté l'eau ce matin ? Elle a un drôle de goût.", "La voisine est clouée au lit depuis hier.",
		"L'épicerie ferme à sept heures.", "Ils parlent d'une grippe en ville.", "J'ai déposé la petite à l'école. Elle toussait un peu."],
	"jour_pluie": ["Bonjour. Quel temps.", "Ça ne va pas s'arrêter avant ce soir.", "La voisine est clouée au lit depuis hier.", "Ils parlent d'une grippe en ville."],
	"jour_soir": ["Bonsoir.", "Vous êtes encore debout, vous aussi ?", "Bonne nuit.", "On ferme, à cette heure-ci."],
	"jour_froid": ["Qu'est-ce que vous voulez, encore ?", "Je n'ai rien à vous dire.", "Laissez-moi passer."],
	"jour_ennemi": ["Ne m'approchez pas ! J'ai appelé la gendarmerie.", "Je vous ai vu. Je vous ai vu !", "N'avancez plus !"],
	"chez_moi": ["Mais… vous êtes chez moi !", "Qui êtes-vous ? Qu'est-ce que vous faites là ?", "Vous vous trompez de maison, je crois."],
	"chez_moi2": ["Sortez, ou j'appelle la gendarmerie.", "Je vous ai demandé de sortir."],
	"jour_vol": ["Mais qu'est-ce que vous faites ? Reposez ça !", "Vous fouillez dans mes affaires ?", "C'est à moi, ça ! Non mais !"],
	"jour_caisse": ["La caisse, c'est par ici.", "Vous comptez payer, j'espère ?", "Je vous ai vu mettre ça dans votre poche."],
	"blesse": ["Ce n'est rien. Ça saigne, c'est tout.", "Je me suis ouvert en passant la fenêtre.", "Ça tire quand je bouge."],
	"mordu_cache": ["Ça ? Je me suis coupé sur une boîte.", "Ne regardez pas mon bras. Ce n'est rien.", "J'ai un peu chaud, voilà tout.", "Je suis tombé. C'est une écorchure."],
	"mordu_avoue": ["Il m'a eu au bras. Hier. Ne dites rien aux autres.", "Je sais ce qui m'attend. Je l'ai vu faire.", "Quand la fièvre montera, ne restez pas là."],
	"achever": ["Ne me laissez pas devenir comme eux.", "Quand je ne vous reconnaîtrai plus… faites-le.", "Je ne veux pas me relever. Vous comprenez ?"],
	"malade": ["J'ai la tête qui tourne… laissez-moi.", "J'ai soif. J'ai tout le temps soif.", "C'est la fièvre. Ça va passer."],
	"demande_eau": ["Vous n'auriez pas de l'eau ? Même un fond.", "À boire. Je vous en prie.", "Une gorgée, et je vous laisse tranquille."],
	"demande_manger": ["Vous avez quelque chose à manger ? N'importe quoi.", "Une boîte. Une seule. On la partagera.", "On n'a plus rien. Rien du tout."],
	"demande_pansement": ["Vous auriez de quoi panser ça ?", "Un bandage, un chiffon propre… ce que vous avez.", "Ça ne s'arrête pas de saigner."],
	"demande_antibio": ["Il brûle de fièvre. Il faudrait des antibiotiques.", "Elle ne se réveille presque plus. Vous avez des médicaments ?", "La pharmacie… je n'ose pas y aller. Si vous en trouviez."],
	"merci": ["Merci. Vraiment.", "Je n'oublierai pas.", "Vous n'étiez pas obligé.", "Ça nous fait un jour de plus."],
	"merci_besoin": ["Vous ne savez pas ce que ça représente.", "Merci. Mon Dieu, merci.", "Je vous revaudrai ça."],
	"refus": ["Non. Gardez ça.", "Je n'en veux pas."],
	"refus_ennemi": ["Je ne veux rien de vous.", "Reprenez ça et partez."],
	"refus_inutile": ["Qu'est-ce que vous voulez que j'en fasse ?", "Gardez-le, ça ne me sert à rien."],
	"refus_avarie": ["Ça sent mauvais. Vous voulez me rendre malade ?", "C'est gâté."],
	"tiens": ["Prenez ça. Vous en aurez plus besoin que moi.", "Tenez. C'est tout ce que j'ai à donner.", "Ça traînait. Autant que ça serve."],
	"menace": ["Baissez ça. Tout de suite.", "On se calme. Je ne vous ai rien fait.", "Rangez votre arme, et on parle."],
	"menace_hostile": ["Tu crois me faire peur ?", "Essaie. Essaie seulement."],
	"menace_apeure": ["Non ! Prenez tout, prenez tout !", "Pitié…"],
	"menace_desespere": ["Allez-y. Vous me rendrez service.", "Tirez donc."],
	"sang": ["Vous êtes couvert de sang. Restez où vous êtes.", "C'est à vous, tout ce sang ?", "Lavez-vous avant d'approcher quelqu'un."],
	"sang_apeure": ["Ne m'approchez pas ! Vous en avez partout !", "Du sang… vous êtes mordu ?"],
	"intrus": ["Sortez de chez moi.", "Vous n'avez rien à faire ici. Dehors."],
	"intrus2": ["Je ne le répéterai pas. Dehors.", "Dernière fois. Sortez."],
	"intrus_serviable": ["Vous auriez pu frapper. Qu'est-ce qu'il vous faut ?", "Entrez, mais fermez derrière vous."],
	"intrus_apeure": ["Prenez ce que vous voulez et partez.", "Je ne dirai rien. Partez."],
	"intrus_desespere": ["Servez-vous. Je n'en aurai plus besoin.", "La porte était ouverte ? Peu importe."],
	"degage": ["Je t'ai dit de dégager.", "Recule."],
	"attaque": ["Tu l'auras voulu !", "Dehors ! Dehors !"],
	"fuite": ["Laissez-moi !", "Ne me touchez pas !"],
	"desespere_ennemi": ["Finissez, alors.", "Vous avez tout pris. Prenez le reste."],
	"vol": ["C'est à nous, ça !", "Reposez ça. On en a besoin pour vivre.", "Voleur."],
	"coup": ["Arrêtez !", "Vous êtes fou !"],
	"porte_ouvre": ["Entrez. Vite.", "C'est ouvert. Fermez derrière vous."],
	"porte_prudent": ["Qui est là ? Dites quelque chose.", "Je n'ouvre pas à cette heure. Revenez de jour."],
	"porte_mefiant": ["Passez votre chemin.", "On n'ouvre pas. Allez voir ailleurs."],
	"porte_apeure": ["Il n'y a personne.", "Allez-vous-en, s'il vous plaît."],
	"porte_menace": ["Touche encore à cette porte et je sors.", "Fous le camp."],
	"porte_desespere": ["C'est ouvert. Ça l'a toujours été.", "Entrez, si ça vous chante."],
	"soigne": ["Montrez-moi ça. Ne bougez pas.", "Laissez-moi faire. J'ai ce qu'il faut."],
	"suit": ["Je viens avec vous un moment.", "Je ne reste pas seul ici. Je vous suis."],
	"garde": ["Je reste ici. Je garde la maison.", "Allez-y. Je surveille."],
	"rentre": ["Je rentre. Faites attention à vous.", "Il faut que je rentre."],
	"part": ["Je pars. Il n'y a plus rien ici.", "Demain je prends la route. Tant pis."],
	"groupe": ["On s'est mis ensemble. À plusieurs on dort, au moins.", "Les voisins m'ont ouvert. On partage."],
	"barricade": ["On a cloué ce qu'on a pu.", "La porte tiendra. Enfin, j'espère."],
	"porte_clouee": ["C'est cloué. Je ne peux pas ouvrir comme ça.", "La porte est condamnée. Parlez à travers."],
	"reste": ["Non. Je reste ici.", "Je ne bouge pas d'ici.", "Pas maintenant."],
	"rien": ["…"],
}

## Ce qu'il dit quand on lui parle : la catégorie, d'après son état réel.
## s : conf, manger, boire (parts à portée), proche_malade, foyer, morts_pres, barricade (sa
##     maison est clouée), nuit. La première qui s'applique, avec un peu de hasard pour ne
##     pas répéter.
static func topic(a: Dictionary, s: Dictionary, rng: RandomNumberGenerator) -> String:
	var conf := float(s.get("conf", 0.0))
	var ton := band(conf)
	var temp: String = a.get("temp", "mefiant")
	if a.get("sante", "sain") == "malade":
		if a.get("mordu", false) and (temp == "desespere" or ton == "proche"):
			return "achever"
		return "malade"
	if ton in ["ennemi", "hostile"] and temp in ["hostile", "mefiant"]:
		return "salut"
	var besoin := want(a, s)
	if besoin != "" and (ton != "hostile" or temp in ["serviable", "apeure", "desespere"]):
		return "demande_" + besoin
	var sujets := []
	if a.get("mordu", false):
		sujets.append("mordu_avoue" if ton == "proche" or temp == "desespere" else "mordu_cache")
		sujets.append(sujets[0])
	if a.has("deuil"):
		var quoi := mourning(a)
		sujets.append(quoi)
		if temp == "desespere":
			sujets.append(quoi)
	if a.has("sombre"):
		return "sombre"
	if a.has("partir"):
		sujets.append("part")
		sujets.append("part")
	if float(a.get("hp", 60.0)) < 45.0:
		sujets.append("blesse")
	if float(a.get("soif", 80.0)) < 50.0:
		sujets.append("soif")
	if float(a.get("faim", 80.0)) < 50.0:
		sujets.append("faim")
	if s.get("morts_pres", false) or (s.get("nuit", false) and temp == "apeure"):
		sujets.append("peur")
	if int(s.get("foyer", 1)) >= 2 and a.get("venu", false):
		sujets.append("groupe")
	if s.get("barricade", false):
		sujets.append("barricade")
	if ton in ["cordial", "proche"]:
		sujets.append(ton)
	if absi(hash([int(a.get("id", 0)), 311])) % 3 == 0 and ton != "hostile":
		sujets.append("enfants")
	if sujets.is_empty() or rng.randf() < 0.2:
		return ton if ton in ["cordial", "proche"] else "salut"
	return sujets[rng.randi() % sujets.size()]


## Comment il parle de celui qu'il a perdu : à la maison, au-dehors, sous une bombe, relevé, tué.
static func mourning(a: Dictionary) -> String:
	var d: Dictionary = a.get("deuil_de", {})
	if d.is_empty():
		return "deuil"
	if d.get("releve", false):
		return "deuil_releve"
	match d.get("cause", ""):
		"bombe":
			return "deuil_bombe"
		"coups":
			return "deuil_tue"
	return "deuil" if d.get("chez", true) else "deuil_loin"


## Une phrase de cette catégorie pour ce tempérament.
static func line(categorie: String, temp: String, rng: RandomNumberGenerator) -> String:
	var choix: Variant = PHRASES.get(categorie, PHRASES["rien"])
	if typeof(choix) == TYPE_DICTIONARY:
		choix = (choix as Dictionary).get(temp, (choix as Dictionary)["mefiant"])
	var liste: Array = choix
	return str(liste[rng.randi() % liste.size()])


# --- Ce qu'ils savent : des choses vraies ---

## Une distance dite comme on la dit.
static func paces(metres: float) -> String:
	var pas := metres / 0.75
	if pas < 15.0:
		return "à deux pas"
	if pas < 30.0:
		return "à une vingtaine de pas"
	if pas < 45.0:
		return "à une trentaine de pas"
	if pas < 70.0:
		return "à une cinquantaine de pas"
	if pas < 130.0:
		return "à cent pas"
	if pas < 250.0:
		return "à deux cents pas"
	return "loin"


## Où est "vers", dit depuis "de" : « à une cinquantaine de pas vers l'est, de l'autre côté de
## la rue ». La route court d'ouest (x négatif) en est ; le sud est du côté de la rivière.
static func where(de: Vector3, vers: Vector3) -> String:
	var dx := vers.x - de.x
	var texte := paces(Vector2(dx, vers.z - de.z).length())
	if absf(dx) >= 8.0:
		texte += " vers l'est" if dx > 0.0 else " vers l'ouest"
	if signf(de.z) != signf(vers.z) and absf(de.z) > 2.0 and absf(vers.z) > 2.0:
		texte += ", de l'autre côté de la rue"
	elif absf(dx) < 8.0:
		texte += ", plus au sud" if vers.z > de.z else ", plus au nord"
	return texte


## Ce qu'on sait du remède, par lieu : des choses vraies, dites comme un voisin les dirait.
const REMEDE := {
	"hopital": "Ma sœur était aide-soignante à l'hôpital de Sarcy. Les prélèvements des premiers malades, ils les ont gardés là-bas.",
	"usine": "À l'usine de Brémont ils fabriquaient les produits pour les analyses de l'hôpital. Il doit en rester.",
	"caserne": "Les militaires de Valdor avaient un laboratoire de campagne, avec une machine qui tourne. Mon neveu y était.",
	"universite": "Le docteur Aubrac donnait ses cours à l'université de Saint-Aurèle. Ses notes y sont sûrement encore.",
	"station": "Toute l'eau de la vallée passe par la station, à l'est des Tilleuls. Ce qu'on y verse arrive chez tout le monde.",
}

## Une chose vraie, mise en mots. info : {type, ou (texte de where), lieu (nom du bâtiment),
## meuble (« l'armoire »), objet (nom)}.
static func info_text(info: Dictionary) -> String:
	var ou: String = info.get("ou", "")
	var lieu: String = info.get("lieu", "")
	match info.get("type", ""):
		"cle":
			return "Ils laissaient un double de leur clé dans %s. %s, %s." % [info.get("meuble", "un tiroir"), lieu, ou]
		"arme":
			return "Il y a %s dans %s : %s, %s." % [info.get("objet", "une arme"), info.get("meuble", "un meuble"), lieu, ou]
		"commerce":
			return "%s, %s : presque personne n'y est entré. Il reste de quoi manger." % [lieu, ou]
		"voiture":
			return "La voiture garée %s démarre encore. Je l'ai entendue tourner." % ou
		"remede":
			return str(REMEDE.get(info.get("lieu_cle", ""), ""))
	return ""
