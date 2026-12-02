extends RefCounted
## Le corps d'un survivant : soif, faim, sang, plaies, fièvre, infection.
## L'hôte fait vivre ce corps (voir server.gd) et l'envoie à son joueur, qui en tire ce qu'il
## ressent et ce qu'il peut encore faire. Aucune jauge : des seuils, des phrases, des effets.
##
## Fiche d'un corps :
##   eau, nourriture, sang : réserves de 100 (plein) à 0
##   plaies : [{zone, type, saigne, bandee, propre, attelle, infectee, age, delai}]
##     type : "morsure", "entaille" ou "fracture" ; saigne : sang perdu par minute
##   fievre : 0 à 1, montée par une plaie infectée
##   infection : -1 si sain, sinon 0 à 1 (la maladie des morsures ; 1 = mort)
##   antibio : secondes d'effet restantes ; guerison : la maladie recule
##
## Durées en secondes réelles. Un jour de jeu vaut une heure : boire devient pressant en
## quelques heures de jeu, la faim en quelques jours.

const SOIF_VIDE := 4800.0     # au repos, la réserve d'eau se vide en 1 h 20 (un jour et huit heures de jeu)
const FAIM_VIDE := 12000.0    # la réserve de nourriture en 3 h 20 (un peu plus de trois jours de jeu)
const MORT_DE_SOIF := 1200.0  # une fois à sec : 20 minutes
const MORT_DE_FAIM := 3600.0
const INCUBATION := 3600.0    # de la morsure à la mort, sans soins
const VEILLE := 2400.0        # seize heures de jeu sans dormir vident la réserve de sommeil
const NUIT_AU_LIT := 300.0    # cinq minutes dans un lit la remplissent ; par terre, le double
const MORT_DE_FROID := 1500.0 # une fois transi : 25 minutes
const INTOXICATION := 900.0  # durée d'une intoxication alimentaire
const CURE := 1200.0          # durée d'effet d'une boîte d'antibiotiques
const GUERISON := 1800.0      # santé rendue de 0 à 100 quand tout va bien
const ZONES := ["bras gauche", "bras droit", "jambe gauche", "jambe droite", "torse"]

## Pour les tests : fait passer le temps du corps plus vite.
static var acceleration := 1.0
## Pour les tests : coupe le froid, le temps de vérifier autre chose.
static var froid := true
## Pour les tests : coupe la fatigue.
static var fatigue := true


static func neuf() -> Dictionary:
	return {
		"eau": 100.0, "nourriture": 100.0, "sang": 100.0, "plaies": [],
		"fievre": 0.0, "infection": -1.0, "antibio": 0.0, "guerison": false,
		"reste": 0.0, "seuils": {},
	}


## Fait passer "dt" secondes. "effort" : 0 immobile, 1 en pleine course.
## Renvoie {degats: points de santé perdus (négatif = rendus), messages, cause}.
## "temperature" : celle qu'il fait là où se tient le joueur, en degrés.
## "repos" : 0 éveillé, 1 endormi par terre, 2 endormi dans un lit.
static func vivre(c: Dictionary, dt: float, effort: float, temperature := 12.0, repos := 0) -> Dictionary:
	dt *= acceleration
	var messages: Array[String] = []
	var perte := 0.0
	# Le sommeil : seize heures de jeu debout l'épuisent ; une nuit dans un lit le rend.
	var sommeil: float = c.get("sommeil", 100.0)
	if repos > 0:
		sommeil += dt * 100.0 / (NUIT_AU_LIT if repos == 2 else NUIT_AU_LIT * 2.0)
	elif fatigue:
		sommeil -= dt * 100.0 / VEILLE * (1.0 + 0.5 * effort)
	sommeil = clampf(sommeil, 0.0, 100.0)
	c["sommeil"] = sommeil
	# Le froid : en dessous de 8 degrés on se refroidit, d'autant plus vite qu'il fait froid ;
	# au-dessus, on se réchauffe. Un abri suffit la nuit ; sous la pluie, il faut un feu.
	var chaleur: float = c.get("chaleur", 100.0)
	if not froid:
		temperature = 12.0
	if temperature < 8.0:
		chaleur -= (8.0 - temperature) * 0.022 * dt
	else:
		chaleur += (temperature - 8.0) * 0.05 * dt
	chaleur = clampf(chaleur, 0.0, 100.0)
	c["chaleur"] = chaleur
	var cause := ""
	var fievre: float = c["fievre"]

	# Intoxication (nourriture avariée, eau souillée) : on vomit, on se vide de son eau.
	var intox: float = c.get("intox", 0.0)
	if intox > 0.0:
		intox = maxf(0.0, intox - dt / INTOXICATION)
		c["intox"] = intox
		perte += dt * 0.012
		cause = "d'une intoxication"
	# Soif et faim : l'effort, la fièvre et les vomissements font perdre de l'eau.
	c["eau"] = maxf(0.0, c["eau"] - dt * 100.0 / SOIF_VIDE * (1.0 + 1.5 * effort + fievre + (4.0 if intox > 0.0 else 0.0)))
	c["nourriture"] = maxf(0.0, c["nourriture"] - dt * 100.0 / FAIM_VIDE * (1.0 + effort))

	# Plaies : saignement, coagulation, infection, cicatrisation.
	var saignement := 0.0
	var infectee := false
	var plaies: Array = c["plaies"]
	for p: Dictionary in plaies.duplicate():
		p["age"] = float(p["age"]) + dt
		if not p["bandee"] and float(p["saigne"]) > 0.0:
			saignement += float(p["saigne"])
			# Une entaille finit par cesser de saigner seule ; une morsure, non.
			if p["type"] == "entaille":
				p["saigne"] = maxf(0.0, float(p["saigne"]) - 0.4 * dt / 60.0)
		if p["type"] != "fracture" and not p["propre"] and not p["infectee"] and float(p["age"]) > float(p["delai"]):
			p["infectee"] = true
			messages.append("Ta plaie (%s) est rouge et chaude : elle s'infecte." % p["zone"])
		if p["infectee"]:
			infectee = true
		# Une plaie propre et bandée se referme ; une fracture immobilisée se ressoude.
		var fermee: bool = (p["type"] == "fracture" and p["attelle"] and float(p["age"]) > 3600.0) \
			or (p["type"] != "fracture" and p["propre"] and not p["infectee"] and (p["bandee"] or float(p["saigne"]) <= 0.0) and float(p["age"]) > 1200.0)
		if fermee:
			plaies.erase(p)
	c["sang"] = maxf(0.0, c["sang"] - saignement * dt / 60.0)

	# Antibiotiques : ils font tomber la fièvre et nettoient les plaies infectées.
	var sous_antibio: bool = float(c["antibio"]) > 0.0
	if sous_antibio:
		c["antibio"] = maxf(0.0, float(c["antibio"]) - dt)
		fievre = maxf(0.0, fievre - dt / 300.0)
		if fievre <= 0.0:
			for p: Dictionary in plaies:
				if p["infectee"]:
					p["infectee"] = false
					p["propre"] = true
	elif infectee:
		fievre = minf(1.0, fievre + dt / 2400.0)
	else:
		fievre = maxf(0.0, fievre - dt / 1200.0)
	c["fievre"] = fievre

	# La maladie des morsures : elle avance seule ; prise à temps, les antibiotiques la font reculer.
	var infection: float = c["infection"]
	if infection >= 0.0:
		if c["guerison"]:
			infection -= dt / 600.0
			if infection < 0.0:
				infection = -1.0
				c["guerison"] = false
				messages.append("La fièvre de la morsure est tombée. Tu as eu de la chance.")
		elif not sous_antibio:
			infection = minf(1.0, infection + dt / INCUBATION)
		c["infection"] = infection

	# Le sang se refait lentement, si on ne saigne plus et qu'on a de quoi.
	if saignement <= 0.0 and c["eau"] > 30.0 and c["nourriture"] > 30.0:
		c["sang"] = minf(100.0, c["sang"] + 0.5 * dt / 60.0)

	# Ce qui tue.
	if c["eau"] <= 0.0:
		perte += dt * 100.0 / MORT_DE_SOIF
		cause = "de soif"
	if c["nourriture"] <= 0.0:
		perte += dt * 100.0 / MORT_DE_FAIM
		if cause == "":
			cause = "de faim"
	if c["sang"] < 40.0:
		perte += dt * (40.0 - c["sang"]) * 0.06
		cause = "vidé de son sang"
	if c["sang"] <= 25.0:
		perte += 1000.0
		cause = "vidé de son sang"
	if fievre > 0.6:
		perte += dt * (fievre - 0.6) * 0.25
		if cause == "":
			cause = "d'une plaie infectée"
	if infection > 0.7:
		perte += dt * 0.05
		cause = "de sa morsure"
	if infection >= 1.0:
		perte += 1000.0
		cause = "de sa morsure"
	if chaleur <= 0.0:
		perte += dt * 100.0 / MORT_DE_FROID
		if cause == "":
			cause = "de froid"
	# Ce qui remet sur pied : boire, manger, ne plus saigner, ne pas être malade, ne pas geler.
	if perte <= 0.0 and chaleur > 30.0 and intox <= 0.0 and c["eau"] > 40.0 and c["nourriture"] > 40.0 and c["sang"] > 80.0 and fievre < 0.1 and infection < 0.0:
		perte -= dt * 100.0 / GUERISON

	_seuil(c, messages, "soif0", c["eau"] < 75.0, "Tu as la bouche sèche.")
	_seuil(c, messages, "soif1", c["eau"] < 50.0, "Tu as soif.")
	_seuil(c, messages, "soif2", c["eau"] < 25.0, "Ta gorge est sèche et ta tête tourne.")
	_seuil(c, messages, "soif3", c["eau"] < 8.0, "Il te faut de l'eau, tout de suite.")
	_seuil(c, messages, "faim0", c["nourriture"] < 75.0, "Tu as un petit creux.")
	_seuil(c, messages, "faim1", c["nourriture"] < 50.0, "Tu as faim.")
	_seuil(c, messages, "faim2", c["nourriture"] < 25.0, "Ton ventre se tord. Tu manques de forces.")
	_seuil(c, messages, "faim3", c["nourriture"] < 8.0, "Tu ne tiendras plus longtemps sans manger.")
	_seuil(c, messages, "sang1", c["sang"] < 75.0, "Tu te sens faible : tu perds du sang.")
	_seuil(c, messages, "sang2", c["sang"] < 55.0, "Ta vue se brouille. Tu as perdu beaucoup de sang.")
	_seuil(c, messages, "sommeil1", sommeil < 30.0, "Tu es fatigué.")
	_seuil(c, messages, "sommeil2", sommeil < 12.0, "Tu tombes de sommeil.")
	_seuil(c, messages, "froid1", chaleur < 55.0, "Tu as froid.")
	_seuil(c, messages, "froid2", chaleur < 25.0, "Tu grelottes. Il te faut un abri ou un feu.")
	_seuil(c, messages, "froid3", chaleur <= 0.0, "Tu ne sens plus tes doigts.")
	_seuil(c, messages, "intox", intox > 0.0, "Ton ventre se retourne. Tu vomis.")
	_seuil(c, messages, "fievre1", fievre > 0.2, "Tu as des frissons.")
	_seuil(c, messages, "fievre2", fievre > 0.5, "La fièvre monte, tu trembles.")
	_seuil(c, messages, "mal1", infection > 0.15, "Tu tousses. La morsure te lance.")
	_seuil(c, messages, "mal2", infection > 0.4, "Tu grelottes, la morsure te brûle.")
	_seuil(c, messages, "mal3", infection > 0.7, "Ta vue se trouble. Il ne reste plus beaucoup de temps.")

	# La santé est un entier : on garde la fraction pour le tour suivant.
	var total: float = float(c["reste"]) + perte
	var entier := int(total)
	c["reste"] = total - float(entier)
	return {"degats": entier, "messages": messages, "cause": cause}


## Annonce un seuil une seule fois ; il se réarme quand on repasse du bon côté.
static func _seuil(c: Dictionary, messages: Array[String], cle: String, franchi: bool, texte: String) -> void:
	var seuils: Dictionary = c["seuils"]
	if franchi and not seuils.has(cle):
		seuils[cle] = true
		messages.append(texte)
	elif not franchi and seuils.has(cle):
		seuils.erase(cle)


## Un zombie touche : une morsure (qui peut transmettre la maladie) ou une entaille.
## Renvoie la phrase à dire au joueur.
static func coup_de_zombie(c: Dictionary, rng: RandomNumberGenerator) -> String:
	var zone: String = ZONES[rng.randi() % ZONES.size()]
	var morsure := rng.randf() < 0.35
	_ouvrir(c, zone, "morsure" if morsure else "entaille", 5.0 if morsure else 2.0, rng)
	if morsure:
		if float(c["infection"]) < 0.0 and rng.randf() < 0.6:
			c["infection"] = 0.0
			c["guerison"] = false
		return "Il t'a mordu : %s. Ça saigne beaucoup." % zone
	return "Il t'a entaillé : %s." % zone


## Une coupure (du verre, par exemple).
static func coupure(c: Dictionary, zone: String, rng: RandomNumberGenerator) -> void:
	_ouvrir(c, zone, "entaille", 2.5, rng)


## Une chute. Renvoie les points de santé perdus ; au-delà d'un étage, une jambe casse.
static func chute(c: Dictionary, vitesse: float, rng: RandomNumberGenerator) -> int:
	if vitesse < 7.0:
		return 0
	if vitesse > 9.0:
		var zone: String = "jambe gauche" if rng.randf() < 0.5 else "jambe droite"
		if not _a(c, zone, "fracture"):
			c["plaies"].append({"zone": zone, "type": "fracture", "saigne": 0.0, "bandee": false, "propre": true,
				"attelle": false, "infectee": false, "age": 0.0, "delai": 0.0})
	return int((vitesse - 6.0) * 9.0)


static func _ouvrir(c: Dictionary, zone: String, type: String, saigne: float, rng: RandomNumberGenerator) -> void:
	# Deux coups au même endroit : la plaie existante se rouvre et saigne davantage.
	for p: Dictionary in c["plaies"]:
		if p["zone"] == zone and p["type"] == type:
			p["saigne"] = minf(8.0, float(p["saigne"]) + saigne * 0.5)
			p["bandee"] = false
			p["propre"] = false
			return
	c["plaies"].append({"zone": zone, "type": type, "saigne": saigne, "bandee": false, "propre": false,
		"attelle": false, "infectee": false, "age": 0.0, "delai": rng.randf_range(600.0, 1500.0)})


static func _a(c: Dictionary, zone: String, type: String) -> bool:
	for p: Dictionary in c["plaies"]:
		if p["zone"] == zone and p["type"] == type:
			return true
	return false


## Applique l'effet d'un objet. Renvoie {ok, texte} : "ok" faux si l'objet ne sert à rien ici
## (il n'est alors pas consommé).
static func soigner(c: Dictionary, effet: String, valeur: float) -> Dictionary:
	match effet:
		"boire":
			if c["eau"] > 92.0:
				return {"ok": false, "texte": "Tu n'as pas soif."}
			c["eau"] = minf(100.0, c["eau"] + valeur)
			return {"ok": true, "texte": "Tu bois."}
		"manger":
			if c["nourriture"] > 92.0:
				return {"ok": false, "texte": "Tu n'as pas faim."}
			c["nourriture"] = minf(100.0, c["nourriture"] + valeur)
			return {"ok": true, "texte": "Tu manges."}
		"bande":
			var pire := {}
			for p: Dictionary in c["plaies"]:
				if p["type"] != "fracture" and not p["bandee"] and (pire.is_empty() or float(p["saigne"]) > float(pire["saigne"])):
					pire = p
			if pire.is_empty():
				return {"ok": false, "texte": "Tu n'as aucune plaie à bander."}
			pire["bandee"] = true
			if pire["propre"]:
				return {"ok": true, "texte": "Plaie bandée (%s)." % pire["zone"]}
			return {"ok": true, "texte": "Plaie bandée (%s), mais pas nettoyée : elle peut s'infecter." % pire["zone"]}
		"desinfecte":
			for p: Dictionary in c["plaies"]:
				if p["type"] != "fracture" and not p["propre"] and not p["infectee"]:
					p["propre"] = true
					return {"ok": true, "texte": "Plaie nettoyée (%s). Ça pique." % p["zone"]}
			return {"ok": false, "texte": "Tu n'as aucune plaie à nettoyer."}
		"attelle":
			for p: Dictionary in c["plaies"]:
				if p["type"] == "fracture" and not p["attelle"]:
					p["attelle"] = true
					return {"ok": true, "texte": "Fracture immobilisée (%s)." % p["zone"]}
			return {"ok": false, "texte": "Tu n'as rien de cassé."}
		"antibio":
			var malade: bool = float(c["fievre"]) > 0.0 or float(c["infection"]) >= 0.0
			for p: Dictionary in c["plaies"]:
				if p["infectee"]:
					malade = true
			if not malade:
				return {"ok": false, "texte": "Tu n'en as pas besoin. Garde-les."}
			c["antibio"] = CURE
			if float(c["infection"]) >= 0.0 and float(c["infection"]) < 0.5:
				c["guerison"] = true
			return {"ok": true, "texte": "Tu avales les antibiotiques."}
	return {"ok": false, "texte": ""}


## Ce que le corps permet encore : {vitesse, course, souffle, force}.
##   vitesse : facteur sur la marche ; course : peut-on courir ; souffle : endurance maximale
##   (0 à 100) ; force : facteur sur la cadence des coups.
static func capacites(c: Dictionary) -> Dictionary:
	var vitesse := 1.0
	var course := true
	var souffle := 100.0
	var force := 1.0
	if c.is_empty():
		return {"vitesse": vitesse, "course": course, "souffle": souffle, "force": force}
	for p: Dictionary in c["plaies"]:
		var jambe: bool = (p["zone"] as String).begins_with("jambe")
		var bras: bool = (p["zone"] as String).begins_with("bras")
		if p["type"] == "fracture" and jambe:
			vitesse = minf(vitesse, 0.75 if p["attelle"] else 0.5)
			course = false
		elif jambe and not p["bandee"]:
			vitesse = minf(vitesse, 0.85)
		elif bras and (not p["bandee"] or p["type"] == "fracture"):
			force = minf(force, 0.7)
	if c["eau"] < 25.0:
		souffle = minf(souffle, 60.0)
	if c["nourriture"] < 25.0:
		souffle = minf(souffle, 70.0)
	if c["sang"] < 75.0:
		souffle = minf(souffle, 30.0 + (c["sang"] - 40.0) * 2.0)
	if c["fievre"] > 0.3 or c["infection"] > 0.4:
		souffle = minf(souffle, 55.0)
		vitesse = minf(vitesse, 0.9)
	if c.get("intox", 0.0) > 0.0:
		souffle = minf(souffle, 45.0)
	var sommeil: float = c.get("sommeil", 100.0)
	if sommeil < 30.0:
		souffle = minf(souffle, 70.0)
	if sommeil < 12.0:
		souffle = minf(souffle, 45.0)
		vitesse = minf(vitesse, 0.9)
		force = minf(force, 0.8)
	var chaleur: float = c.get("chaleur", 100.0)
	if chaleur < 55.0:
		souffle = minf(souffle, 80.0)
	if chaleur < 25.0:
		souffle = minf(souffle, 60.0)
		vitesse = minf(vitesse, 0.9)
		force = minf(force, 0.8)
	if c["eau"] < 8.0 or c["nourriture"] < 8.0 or c["sang"] < 50.0:
		course = false
	return {"vitesse": vitesse, "course": course, "souffle": maxf(souffle, 15.0), "force": force}


## Ce que le joueur ressent, en phrases : c'est ce qu'il lit en ouvrant son sac.
static func ressenti(c: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if c.is_empty():
		return out
	if c["eau"] < 8.0:
		out.append("Tu meurs de soif.")
	elif c["eau"] < 25.0:
		out.append("Gorge sèche, tête qui tourne.")
	elif c["eau"] < 50.0:
		out.append("Tu as soif.")
	elif c["eau"] < 75.0:
		out.append("Bouche sèche.")
	if c["nourriture"] < 8.0:
		out.append("Tu es affamé.")
	elif c["nourriture"] < 25.0:
		out.append("Ton ventre se tord.")
	elif c["nourriture"] < 50.0:
		out.append("Tu as faim.")
	elif c["nourriture"] < 75.0:
		out.append("Un petit creux.")
	if c["sang"] < 55.0:
		out.append("Tu es livide, la vue brouillée.")
	elif c["sang"] < 75.0:
		out.append("Tu te sens faible.")
	if c["fievre"] > 0.5:
		out.append("Forte fièvre.")
	elif c["fievre"] > 0.2:
		out.append("Des frissons.")
	if c["infection"] > 0.7:
		out.append("Ta vue se trouble, tu brûles.")
	elif c["infection"] > 0.4:
		out.append("Tu grelottes et tu tousses.")
	elif c["infection"] > 0.15:
		out.append("Tu tousses.")
	if c.get("intox", 0.0) > 0.0:
		out.append("Nausées, ventre retourné.")
	if c.get("sommeil", 100.0) < 12.0:
		out.append("Tu tombes de sommeil.")
	elif c.get("sommeil", 100.0) < 30.0:
		out.append("Tu es fatigué.")
	if c.get("chaleur", 100.0) <= 0.0:
		out.append("Transi, les doigts gourds.")
	elif c.get("chaleur", 100.0) < 25.0:
		out.append("Tu grelottes.")
	elif c.get("chaleur", 100.0) < 55.0:
		out.append("Tu as froid.")
	if float(c["antibio"]) > 0.0:
		out.append("Sous antibiotiques.")
	for p: Dictionary in c["plaies"]:
		var etat := ""
		if p["type"] == "fracture":
			etat = "immobilisée" if p["attelle"] else "à immobiliser"
		else:
			var morceaux: Array[String] = []
			if p["bandee"]:
				morceaux.append("bandée")
			elif float(p["saigne"]) > 3.0:
				morceaux.append("saigne beaucoup")
			elif float(p["saigne"]) > 0.0:
				morceaux.append("saigne")
			else:
				morceaux.append("ne saigne plus")
			if p["infectee"]:
				morceaux.append("infectée")
			elif not p["propre"]:
				morceaux.append("sale")
			etat = ", ".join(morceaux)
		out.append("%s, %s : %s." % [(p["type"] as String).capitalize(), p["zone"], etat])
	if out.is_empty():
		out.append("Tu te sens bien.")
	return out
