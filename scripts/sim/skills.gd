extends RefCounted
## Les savoir-faire : ce que les mains apprennent en faisant. Fonctions pures sur un
## dictionnaire, pour que l'hôte (et les tests) les fassent avancer sans rien d'autre.
##
## Le savoir d'un joueur :
##   xp     : {savoir-faire -> pratique accumulée}. Le niveau (0 à 1) en découle par une courbe
##            qui s'aplatit : chaque progrès coûte plus cher que le précédent.
##   repos  : {savoir-faire -> secondes de jeu depuis la dernière pratique} ; au-delà de
##            quelques jours, ce qui a été appris s'érode très lentement.
##   etude  : {savoir-faire -> pratique « en avance »} : ce qu'on a lu et pas encore mis en
##            œuvre. Tant qu'il en reste, la pratique rapporte le double.
##   lu     : {livre -> pages lues}
##   seance : pages lues d'affilée ; pause : secondes depuis la dernière page
##
## Rien de tout cela ne se montre en chiffres : describe() le dit en mots.

const Traits := preload("res://scripts/traits.gd")

const HOUR := 3600.0
const DAY := 86400.0
const ECHELLE := 100.0            # pratique qu'il faut pour atteindre 63 % de la maîtrise
const RANGS := [0.1, 0.3, 0.55, 0.8]   # niveaux où les mots changent (cinq rangs)
const EROSION_APRES := 3.0 * DAY  # sans pratique pendant ce temps, on commence à perdre la main
const EROSION_PAR_JOUR := 0.015   # part de la pratique perdue par jour, ensuite
const ETUDE_BONUS := 1.0          # la pratique rapporte (1 + bonus) fois plus tant qu'on a de l'étude en avance
const ETUDE_PAR_PAGE := 1.5       # pratique en avance que donne une page lue
const PAGE_SECONDES := 360.0      # six minutes de jeu par page
const PAGE_SIGNES := 400          # signes d'une page
const SEANCE_PAGES := 10.0        # au-delà, les lignes se brouillent : il faut une pause
const PAUSE_SECONDES := 2.0 * HOUR
const DOULEUR_MAX := 0.6          # au-delà, on ne lit plus
const CHAMPIGNON := 0.2           # niveau de cueillette où l'on reconnaît le champignon qui rend malade

const ORDRE := ["contondant", "lame", "poings", "menuiserie", "cuisine", "secours", "couture",
	"cueillette", "discretion", "endurance", "force", "fouille", "mecanique", "tir"]

## Ce que chaque rang donne à lire, du débutant à celui qui n'y pense plus.
const MOTS := {
	"contondant": ["Une batte en main, tu frappes comme tu peux.", "Tu commences à savoir où frapper.", "Tes coups de batte portent.", "Tu manies la batte et le marteau avec assurance.", "Tu frappes juste, sans y penser."],
	"lame": ["Une lame t'embarrasse plus qu'elle ne te sert.", "Tu tiens une lame à peu près comme il faut.", "Tu sais te servir d'une lame.", "Ta lame va où tu veux.", "Tu manies la hache sans y penser."],
	"poings": ["Tu ne sais pas te battre à mains nues.", "Tu sais serrer le poing sans te fouler le pouce.", "Tu sais donner un coup de poing.", "Tes poings font mal.", "À mains nues, tu es dangereux."],
	"menuiserie": ["Tu bricoles mal.", "Tu bricoles comme tout le monde.", "Tu as le coup de main pour bricoler.", "Tu travailles le bois proprement.", "Tes mains bricolent toutes seules."],
	"cuisine": ["Tu cuisines mal.", "Tu sais faire cuire un repas simple.", "Tu cuisines correctement.", "Tu cuisines bien, sans rien gâcher.", "Tu tires un vrai repas de presque rien."],
	"secours": ["Tu ne sais pas soigner.", "Tu sais poser un pansement, à peu près.", "Tu soignes proprement.", "Tes pansements tiennent, tes gestes sont sûrs.", "Tu soignes comme si c'était ton métier."],
	"couture": ["Tu couds mal.", "Tu sais tenir une aiguille.", "Tu couds droit.", "Tu couds vite et solide.", "L'aiguille court toute seule entre tes doigts."],
	"cueillette": ["La forêt ne te dit rien.", "Tu reconnais quelques plantes.", "Tu sais ce qui se mange dans les bois.", "Tu lis les sous-bois comme un jardin.", "Rien de ce qui pousse ici ne t'échappe."],
	"discretion": ["Tu marches sans penser au bruit que tu fais.", "Tu commences à savoir où poser le pied.", "Tu te déplaces sans bruit quand il le faut.", "On t'entend à peine.", "Tu passes comme une ombre."],
	"endurance": ["Tu t'essouffles vite.", "Tu tiens un peu mieux la course.", "Tu as du souffle.", "Tu cours longtemps sans faiblir.", "Tu pourrais courir des heures."],
	"force": ["Tu n'as pas l'habitude de porter.", "Tes épaules se font à la charge.", "Tu portes lourd sans te plaindre.", "Un sac plein ne te fait plus peur.", "Tu portes comme une bête de somme."],
	"fouille": ["Tu fouilles sans méthode.", "Tu sais où regarder d'abord.", "Tu fouilles vite.", "Un placard n'a plus de secret pour toi.", "D'un coup d'œil, tu sais ce qu'une pièce contient."],
	"mecanique": ["Sous un capot, tu ne reconnais rien.", "Tu sais où sont la batterie et le contact.", "Tu te débrouilles avec un moteur.", "Tu fais démarrer ce qui peut encore démarrer.", "Une voiture n'a plus de secret pour toi."],
	"tir": ["Tu n'as jamais tenu une arme à feu.", "Tu sais charger une arme et où est la détente.", "Tu tires à peu près où tu regardes.", "Ta main ne tremble plus quand le coup part.", "Tu tires comme on respire."],
}

## Le mot discret qui vient quand on sent un progrès.
const PROGRES := {
	"contondant": "Tes coups partent mieux qu'avant.",
	"lame": "La lame te vient mieux en main.",
	"poings": "Tu frappes plus sec qu'avant.",
	"menuiserie": "Tes mains hésitent moins sur l'ouvrage.",
	"cuisine": "Tu commences à sentir quand c'est cuit.",
	"secours": "Tes gestes de soin se font plus sûrs.",
	"couture": "Tes points sont plus réguliers.",
	"cueillette": "Tu regardes les sous-bois autrement.",
	"discretion": "Tu poses le pied plus doucement, sans y penser.",
	"endurance": "Ton souffle revient plus vite qu'avant.",
	"force": "La charge te pèse un peu moins.",
	"fouille": "Tu sais mieux où chercher.",
	"mecanique": "Les fils et les durites te parlent un peu plus.",
	"tir": "L'arme te saute moins dans la main.",
}

## Ce qu'un savoir-faire change, à pleine maîtrise : facteur = 1 + effet × niveau.
## Au niveau zéro tout vaut 1 : le débutant joue comme avant qu'il y ait des savoir-faire.
const EFFETS := {
	"gestes": -0.4,       # gestes à faire pour fabriquer
	"coupure": -0.6,      # risque de se couper ou de se brûler en fabriquant
	"qualite": 0.25,      # ajouté à la qualité de ce qu'on fabrique
	"usure": 0.6,         # l'arme tient (1 + 0,6) fois plus de coups
	"coup": 0.3,          # dégâts d'un coup
	"souffle_coup": -0.3, # souffle que coûte un coup
	"blessure": -0.6,     # risque de s'abîmer la main à poings nus
	"soin": 0.4,          # tenue d'un pansement, propreté d'un nettoyage, sûreté d'une suture
	"fouille": -0.4,      # temps pour découvrir un objet dans un meuble
	"bruit": -0.3,        # distance à laquelle on entend ses pas
	"endurance": 0.25,    # souffle
	"portage": 0.25,      # kilos portés sans peine
	"cuisine": 0.2,       # parts tirées d'un plat cuisiné
}

## Pratique que rapporte chaque chose faite pour de bon.
const GAIN := {
	"coup": 0.25,         # un coup qui porte
	"geste": 0.15,        # par geste d'une recette réussie (borné, voir craft_gain)
	"soin": 2.0,          # un pansement posé, une plaie nettoyée, recousue, une attelle
	"soin_autre": 2.5,    # sur quelqu'un d'autre
	"cueillette": 0.6,    # une chose ramassée en forêt
	"fouille": 0.15,      # un objet découvert dans un meuble
	"discretion": 0.05,   # par minute de jeu à se déplacer accroupi (trois fois plus près des morts)
	"endurance": 0.06,    # par minute de jeu à courir
	"force": 0.04,        # par minute de jeu à marcher chargé, à pleine charge
	"fils": 0.8,          # un essai sur les fils du contact (le triple quand ça prend)
	"demarrage": 0.3,     # un moteur qu'on fait démarrer
}

## Niveau de départ que donnent un métier ou un trait.
const DEPART := {
	"menuisier": {"menuiserie": 0.3},
	"infirmier": {"secours": 0.35},
	"cuisinier": {"cuisine": 0.35, "lame": 0.1},
	"vigile": {"contondant": 0.25, "poings": 0.2, "tir": 0.15},
	"bricoleur": {"menuiserie": 0.2, "couture": 0.1, "mecanique": 0.15},
	"secouriste": {"secours": 0.25},
	"sportif": {"endurance": 0.3},
	"costaud": {"force": 0.3},
	"discret": {"discretion": 0.3},
	"fouineur": {"fouille": 0.3},
}

## Vitesse d'apprentissage : "*" vaut pour tous les savoir-faire.
const VITESSE := {
	"menuisier": {"menuiserie": 1.3},
	"infirmier": {"secours": 1.3},
	"cuisinier": {"cuisine": 1.3},
	"vigile": {"contondant": 1.2, "poings": 1.2},
	"etudiant": {"*": 1.1},
	"sans_emploi": {"*": 1.15},
	"bricoleur": {"menuiserie": 1.25, "couture": 1.15},
	"secouriste": {"secours": 1.25},
	"sportif": {"endurance": 1.25, "force": 1.1},
	"costaud": {"force": 1.25},
	"discret": {"discretion": 1.25},
	"fouineur": {"fouille": 1.25},
	"maladroit": {"menuiserie": 0.7, "couture": 0.7, "secours": 0.85, "lame": 0.85},
	"asthmatique": {"endurance": 0.7},
	"fumeur": {"endurance": 0.85},
	"chetif": {"force": 0.75},
	"bruyant": {"discretion": 0.75},
}

## Le savoir-faire qu'un livre éclaire.
const LIVRE_SAVOIR := {
	"cuisine": "cuisine", "bricolage": "menuiserie", "armes": "lame", "secours": "secours",
	"os": "secours", "foret": "cueillette", "scout": "cueillette",
	"mecanique": "mecanique", "tir": "tir",
}

## Le savoir-faire que demande une recette connue ; les autres se devinent (recipe_skill).
const RECETTE_SAVOIR := {
	"bandes": "couture", "bandes_main": "couture", "tissu_pull": "couture",
	"attelle": "secours", "attelle_lien": "secours", "bouillir_bandes": "secours",
	"ouvrir_ouvre_boite": "cuisine", "ouvrir_couteau": "cuisine", "ouvrir_beton": "cuisine",
	"remede": "secours",
}


# --- Le savoir d'un joueur ---

## Ce qu'on a lu : les livres, l'étude en avance, la séance en cours. Tout ce qui sait lire en a un.
static func new_reading() -> Dictionary:
	return {"etude": {}, "lu": {}, "seance": 0.0, "pause": 0.0}


static func new_skills(profile: Dictionary = {}) -> Dictionary:
	var s := {"xp": {}, "repos": {}}
	s.merge(new_reading())
	for id: String in ORDRE:
		s["xp"][id] = start_xp(profile, id)
		s["repos"][id] = 0.0
	return s


## Complète le savoir venu d'une ancienne sauvegarde (ou absent : {}).
static func repair(savoir: Variant, profile: Dictionary = {}) -> Dictionary:
	var s: Dictionary = savoir if typeof(savoir) == TYPE_DICTIONARY else {}
	var neuf := new_skills(profile)
	for cle: String in neuf:
		if not s.has(cle) or typeof(s[cle]) != typeof(neuf[cle]):
			s[cle] = neuf[cle]
	for id: String in ORDRE:
		if not s["xp"].has(id):
			s["xp"][id] = neuf["xp"][id]
		if not s["repos"].has(id):
			s["repos"][id] = 0.0
	return s


static func _sources(profile: Dictionary) -> Array:
	var out: Array = (profile.get("traits", []) as Array).duplicate()
	out.append(str(profile.get("metier", "")))
	return out


## Niveau de départ (0 à 1) : le meilleur de ce que donnent le métier et les traits.
static func start_level(profile: Dictionary, id: String) -> float:
	var niveau := 0.0
	for source: String in _sources(profile):
		niveau = maxf(niveau, float((DEPART.get(source, {}) as Dictionary).get(id, 0.0)))
	return niveau


static func start_xp(profile: Dictionary, id: String) -> float:
	return xp_for(start_level(profile, id))


## Pratique qu'il faut pour un niveau donné (l'inverse de la courbe).
static func xp_for(niveau: float) -> float:
	return -ECHELLE * log(1.0 - clampf(niveau, 0.0, 0.999))


## Vitesse d'apprentissage d'un savoir-faire pour ce personnage.
static func speed(profile: Dictionary, id: String) -> float:
	var v := 1.0
	for source: String in _sources(profile):
		var d: Dictionary = VITESSE.get(source, {})
		v *= float(d.get(id, d.get("*", 1.0)))
	return v


## Niveau de 0 (débutant) à 1 (maîtrise) : la courbe s'aplatit, on n'atteint jamais tout à fait 1.
static func level(savoir: Dictionary, id: String) -> float:
	var xp := float((savoir.get("xp", {}) as Dictionary).get(id, 0.0))
	return 1.0 - exp(-maxf(0.0, xp) / ECHELLE)


## Rang de 0 à 4 : ce qui change les mots.
static func rank(niveau: float) -> int:
	var r := 0
	for seuil: float in RANGS:
		if niveau >= seuil:
			r += 1
	return r


## On vient de pratiquer : "quantite" de pratique brute (voir GAIN). Renvoie {gain, progres} ;
## "progres" est le mot à dire quand un rang vient d'être passé ("" sinon).
static func practice(savoir: Dictionary, id: String, quantite: float, profile: Dictionary = {}) -> Dictionary:
	if not ORDRE.has(id) or quantite <= 0.0 or not savoir.has("xp"):
		return {"gain": 0.0, "progres": ""}
	var avant := rank(level(savoir, id))
	var gain := quantite * speed(profile, id)
	# Ce qu'on a lu rend la pratique plus féconde, jusqu'à épuisement de ce qu'on a lu.
	var etude: Dictionary = savoir.get("etude", {})
	var avance := float(etude.get(id, 0.0))
	if avance > 0.0:
		var plus := minf(gain * ETUDE_BONUS, avance)
		etude[id] = avance - plus
		gain += plus
	savoir["xp"][id] = float(savoir["xp"].get(id, 0.0)) + gain
	(savoir["repos"] as Dictionary)[id] = 0.0
	var apres := rank(level(savoir, id))
	return {"gain": gain, "progres": str(PROGRES[id]) if apres > avant else ""}


## Le temps passe : ce qu'on ne pratique plus pendant des jours s'érode très lentement, sans
## jamais descendre sous ce que le métier et les traits donnaient au départ.
static func erode(savoir: Dictionary, dt: float, profile: Dictionary = {}) -> void:
	# Un savoir réduit à la lecture (new_reading) n'a rien à éroder, mais sa pause compte :
	# sans elle, la séance de lecture ne se refermait jamais.
	if savoir.has("xp"):
		if not savoir.has("repos"):
			savoir["repos"] = {}
		var repos: Dictionary = savoir["repos"]
		for id: String in ORDRE:
			repos[id] = float(repos.get(id, 0.0)) + dt
			if float(repos[id]) <= EROSION_APRES:
				continue
			var plancher := start_xp(profile, id)
			var xp := float(savoir["xp"].get(id, 0.0))
			if xp > plancher:
				savoir["xp"][id] = maxf(plancher, xp - xp * EROSION_PAR_JOUR * dt / DAY)
	savoir["pause"] = float(savoir.get("pause", 0.0)) + dt
	if float(savoir["pause"]) >= PAUSE_SECONDES:
		savoir["seance"] = 0.0


# --- Ce que le savoir change ---

## Facteur multiplicatif d'un effet (voir EFFETS) pour ce savoir-faire : 1 pour un débutant.
static func factor(savoir: Dictionary, id: String, effet: String) -> float:
	return 1.0 + float(EFFETS.get(effet, 0.0)) * level(savoir, id)


## Ce qui s'ajoute à la qualité d'un objet fabriqué.
static func quality_bonus(savoir: Dictionary, id: String) -> float:
	return float(EFFETS["qualite"]) * level(savoir, id)


## Le savoir-faire qu'exerce une arme : "lame" si elle coupe ou pique, "contondant" sinon,
## "poings" sans arme. "coupe" : vrai si l'objet sert aussi d'outil tranchant.
static func weapon_skill(type: String, est_arme: bool, coupe: bool) -> String:
	if not est_arme:
		return "poings"
	return "lame" if coupe or type.begins_with("lance") else "contondant"


## Le savoir-faire que demande une recette : celles qu'on connaît par leur nom, sinon ce qui
## se fait près du feu ou donne à manger est de la cuisine, ce qui se coud de la couture, le
## reste du bricolage.
static func recipe_skill(rid: String, recette: Dictionary) -> String:
	if RECETTE_SAVOIR.has(rid):
		return RECETTE_SAVOIR[rid]
	if recette.get("pres", "") == "feu":
		return "cuisine"
	for type: String in (recette.get("consomme", {}) as Dictionary):
		if type in ["tissu", "fil", "bandes"]:
			return "couture"
	return "menuiserie"


## Nombre de gestes d'une recette pour ce savoir : "base" est ce qu'il fallait déjà (effort,
## traits, blessures). Jamais moins d'un.
static func strokes(savoir: Dictionary, rid: String, recette: Dictionary, base: float) -> int:
	return maxi(1, int(ceil(base * factor(savoir, recipe_skill(rid, recette), "gestes"))))


## Pratique que rapporte une recette réussie : selon le nombre de gestes, bornée pour qu'une
## recette interminable ne vaille pas un apprentissage.
static func craft_gain(recette: Dictionary) -> float:
	return clampf(float(recette.get("effort", 4)) * float(GAIN["geste"]), 0.5, 2.5)


## Ajoute aux effets du corps ce que l'endurance apprise change au souffle, et ce que la
## pratique du combat économise à chaque coup (clé "souffle_coup", lue par le joueur).
static func apply(effets: Dictionary, savoir: Dictionary, arme := "poings") -> Dictionary:
	effets["endurance"] = float(effets.get("endurance", 1.0)) * factor(savoir, "endurance", "endurance")
	effets["souffle_coup"] = factor(savoir, arme, "souffle_coup")
	return effets


## Vrai si l'on reconnaît d'un coup d'œil le champignon qui rend malade : l'habitude des bois,
## ou le livre qui le décrit lu jusqu'au bout ("pages_foret" : son nombre de pages).
static func knows_toxic(savoir: Dictionary, pages_foret := 0) -> bool:
	if level(savoir, "cueillette") >= CHAMPIGNON:
		return true
	return pages_foret > 0 and float((savoir.get("lu", {}) as Dictionary).get("foret", 0.0)) >= float(pages_foret)


# --- Lire ---

## Nombre de pages d'un texte.
static func pages_of(texte: String) -> int:
	return maxi(1, int(ceil(float(texte.length()) / float(PAGE_SIGNES))))


## Ce qui empêche de lire, en mots ("" si rien). ctx : sombre, vitesse (m/s), douleur (0 à 1), dort.
static func reading_trouble(ctx: Dictionary) -> String:
	if ctx.get("dort", false):
		return "Tu dors."
	if ctx.get("sombre", false):
		return "Il fait trop sombre pour lire."
	if float(ctx.get("vitesse", 0.0)) > 0.5:
		return "On ne lit pas en marchant."
	if float(ctx.get("douleur", 0.0)) > DOULEUR_MAX:
		return "Tu as trop mal pour suivre les lignes."
	return ""


## Lire "dt" secondes de jeu dans un livre de "pages" pages. "allure" : facteur du lecteur
## (l'étudiant lit plus vite). Renvoie {pages (lues à l'instant), fini, las} ; "las" : la séance
## a assez duré, les lignes se brouillent. Ce qu'on lit pour la première fois prépare la pratique
## du savoir-faire que le livre éclaire.
static func read(savoir: Dictionary, livre: String, pages: int, dt: float, allure := 1.0) -> Dictionary:
	var lu: Dictionary = savoir["lu"]
	var deja := float(lu.get(livre, 0.0))
	if deja >= float(pages):
		return {"pages": 0.0, "fini": true, "las": false}
	if float(savoir.get("seance", 0.0)) >= SEANCE_PAGES:
		return {"pages": 0.0, "fini": false, "las": true}
	var avance := minf(dt / PAGE_SECONDES * allure, float(pages) - deja)
	avance = minf(avance, SEANCE_PAGES - float(savoir.get("seance", 0.0)))
	lu[livre] = deja + avance
	savoir["seance"] = float(savoir.get("seance", 0.0)) + avance
	savoir["pause"] = 0.0
	var sujet: String = LIVRE_SAVOIR.get(livre, "")
	if sujet != "":
		var etude: Dictionary = savoir["etude"]
		etude[sujet] = float(etude.get(sujet, 0.0)) + avance * ETUDE_PAR_PAGE
	return {"pages": avance, "fini": float(lu[livre]) >= float(pages), "las": float(savoir["seance"]) >= SEANCE_PAGES}


## La part d'un texte qu'on a déjà lue : coupée à la fin d'un mot, jamais au milieu.
static func read_part(texte: String, pages_lues: float) -> String:
	var signes := int(pages_lues / float(pages_of(texte)) * float(texte.length()))
	if signes >= texte.length():
		return texte
	if signes <= 0:
		return ""
	var fin := texte.rfind(" ", signes)
	return texte.substr(0, fin if fin > 0 else signes) + " …"


# --- Ce que le joueur en lit ---

## Le savoir dit en mots, une phrase par savoir-faire, sans chiffre.
static func describe(savoir: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: String in ORDRE:
		out.append(str(MOTS[id][rank(level(savoir, id))]))
	return out


## Vrai si la pratique de ce savoir-faire profite encore d'une lecture.
static func studied(savoir: Dictionary, id: String) -> bool:
	return float((savoir.get("etude", {}) as Dictionary).get(id, 0.0)) > 0.0
