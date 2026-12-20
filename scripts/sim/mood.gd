extends RefCounted
## Le moral : la panique, l'abattement, l'ennui, et ce qui réconforte. Fonctions pures sur le
## dictionnaire du corps (voir body.gd), pour que l'hôte et les tests les fassent avancer seuls.
## Les durées sont en secondes de jeu.
##
## Dans le corps :
##   panique   : 0 (calme) à 100. Monte en quelques minutes devant des morts, dans le noir, à la
##               vue de son sang ; retombe plus lentement.
##   peine     : 0 à 100, l'abattement. Bouge en heures : la pluie, la solitude, des corps dans
##               la maison, voir mourir, manger toujours la même chose froide.
##   ennui     : 0 à 100. Monte quand on reste enfermé sans rien faire.
##   endurci   : 0 à 1. À force de voir des morts, on s'y fait : la panique et la peine qu'ils
##               causent diminuent. Ne redescend jamais.
##   ivresse   : secondes d'ivresse restantes ; cuite_due : secondes de lendemain difficile
##               qui viendront ensuite ; cuite : celles qui restent à passer.
##   tabac     : secondes pendant lesquelles une cigarette calme ; manque : secondes depuis la
##               dernière (ne compte que pour un fumeur).
##   menu      : les derniers repas (types), pour savoir si l'on mange toujours la même chose.
##   occupe    : secondes pendant lesquelles on reste « occupé » après avoir fait quelque chose.

const Traits := preload("res://scripts/traits.gd")

const HOUR := 3600.0
const PAR_MORT := 18.0            # panique que cause chaque mort proche (jusqu'à quatre)
const MORTS_MAX := 4
const NOIR := 12.0                # être dans le noir
const NOIR_ET_MORTS := 8.0        # … avec des morts autour, en plus
const SANG := 8.0                 # saigner
const SANG_FORT := 20.0           # saigner beaucoup
const SEUL := 8.0                 # être seul quand il y a de quoi avoir peur
const RASSURE := 10.0             # ce qu'ôtent un feu, ou quelqu'un à côté de soi
const MONTE := 30.0               # vitesse à laquelle la panique monte (par heure, exponentielle)
const DESCEND := 5.0              # … et redescend
const ENDURCI_PANIQUE := 0.7      # part de la panique qu'efface l'habitude, à la longue
const ENDURCI_PEINE := 0.6
const ENDURCI_PAR_HEURE := 0.015  # par heure passée près d'un mort (jusqu'à trois comptent)
const ENDURCI_PAR_TUE := 0.003
const SOLITUDE_MAX := 20.0        # la solitude seule ne pousse pas la peine au-delà
const IVRESSE_DOSE := 3.0 * HOUR
const IVRESSE_MAX := 9.0 * HOUR
const IVRE_FORT := 4.0 * HOUR     # au-delà, la vue se brouille et les mains tremblent
const CUITE_PAR_DOSE := 2.0 * HOUR
const TABAC_DUREE := 2.0 * HOUR
const MANQUE_APRES := 8.0 * HOUR  # un fumeur sans tabac depuis ce temps est à cran
const MENU := 4                   # repas dont on se souvient

## Ce qui fait bouger la peine, en points par heure.
const PEINE := {
	"temps": -0.6, "pluie": 3.0, "seul": 0.8, "corps": 4.0, "ennui": 2.0, "noir": 1.0,
	"feu": -5.0, "musique": -4.0, "compagnie": -3.0, "lecture": -5.0, "lit_sec": -4.0,
	"mal_dormi": 1.0, "cuite": 3.0, "manque": 1.5,
	"sale": 0.7, "souille": 2.5,      # crasseux ; couvert de sang (voir sim/hygiene.gd)
}
const TOILETTE := 6.0             # ce qu'ôte une vraie toilette au savon quand on en avait besoin
## … et l'ennui.
const ENNUI := {"enferme": 5.0, "dehors": -10.0, "occupe": -10.0, "lecture": -20.0, "sommeil": -2.0}


static func new_mood() -> Dictionary:
	return {"panique": 0.0, "peine": 0.0, "ennui": 0.0, "endurci": 0.0, "ivresse": 0.0,
		"cuite_due": 0.0, "cuite": 0.0, "tabac": 0.0, "manque": 0.0, "menu": [], "occupe": 0.0}


static func _fumeur(profile: Dictionary) -> bool:
	return (profile.get("traits", []) as Array).has("fumeur")


## Panique vers laquelle on tend, de 0 à 100, selon ce qui entoure.
## ctx : morts (nombre de morts tout près), noir, sang (points de vie perdus par heure), seul,
##       feu, compagnie (un autre joueur ou son animal à côté), dort, profile.
static func panic_target(body: Dictionary, ctx: Dictionary) -> float:
	var profile: Dictionary = ctx.get("profile", {})
	var morts := mini(int(ctx.get("morts", 0)), MORTS_MAX)
	var cible := float(morts) * PAR_MORT
	if ctx.get("noir", false):
		cible += NOIR + (NOIR_ET_MORTS if morts > 0 else 0.0)
	var sang := float(ctx.get("sang", 0.0))
	if sang > 6.0:
		cible += SANG_FORT
	elif sang > 0.0:
		cible += SANG
	if ctx.get("seul", false) and cible > 0.0:
		cible += SEUL
	if cible > 0.0:
		if ctx.get("feu", false):
			cible -= RASSURE
		if ctx.get("compagnie", false):
			cible -= RASSURE
	var sens := Traits.factor(profile, "panique") * (1.0 - ENDURCI_PANIQUE * float(body.get("endurci", 0.0)))
	if float(body.get("ivresse", 0.0)) > 0.0:
		sens *= 0.6
	if float(body.get("tabac", 0.0)) > 0.0:
		sens *= 0.8
	if _fumeur(profile) and float(body.get("manque", 0.0)) > MANQUE_APRES:
		sens *= 1.2
	if ctx.get("dort", false):
		sens *= 0.3
	return clampf(cible * sens, 0.0, 100.0)


## Fait avancer le moral de "dt" secondes de jeu.
## ctx : celui de panic_target, plus pluie (dehors sous la pluie), dedans, corps (cadavres tout
##       près), musique (une radio qui émet), lecture (on lit), lit_sec (on dort au sec dans un lit),
##       sale (0 propre, 1 sale, 2 couvert de sang : Hygiene.gloom_level).
static func update(body: Dictionary, dt: float, ctx: Dictionary) -> void:
	var h := dt / HOUR
	var profile: Dictionary = ctx.get("profile", {})
	var dort: bool = ctx.get("dort", false)
	var endurci := float(body.get("endurci", 0.0))
	var morts := int(ctx.get("morts", 0))

	# La panique : vite montée, lente à retomber.
	var cible := panic_target(body, ctx)
	var panique := float(body.get("panique", 0.0))
	body["panique"] = lerpf(panique, cible, 1.0 - exp(-h * (MONTE if cible > panique else DESCEND)))

	# On s'habitue : chaque heure passée près d'eux endurcit un peu.
	if morts > 0:
		body["endurci"] = minf(1.0, endurci + ENDURCI_PAR_HEURE * float(mini(morts, 3)) * h)

	# L'alcool passe, puis se paie ; le tabac aussi.
	var soif := 0.0
	if float(body.get("ivresse", 0.0)) > 0.0:
		body["ivresse"] = maxf(0.0, float(body["ivresse"]) - dt)
		soif += 2.0
		if float(body["ivresse"]) <= 0.0:
			body["cuite"] = float(body.get("cuite", 0.0)) + float(body.get("cuite_due", 0.0))
			body["cuite_due"] = 0.0
	var cuite := float(body.get("cuite", 0.0)) > 0.0
	if cuite:
		body["cuite"] = maxf(0.0, float(body["cuite"]) - dt)
		soif += 2.0
	if soif > 0.0 and body.has("soif"):
		body["soif"] = maxf(0.0, float(body["soif"]) - soif * h)
	body["tabac"] = maxf(0.0, float(body.get("tabac", 0.0)) - dt)
	body["manque"] = float(body.get("manque", 0.0)) + dt
	body["occupe"] = maxf(0.0, float(body.get("occupe", 0.0)) - dt)

	# L'ennui : enfermé, éveillé, sans rien faire ni personne.
	var ennui := float(body.get("ennui", 0.0))
	var e: float = ENNUI["dehors"]
	if dort:
		e = ENNUI["sommeil"]
	elif ctx.get("lecture", false):
		e = ENNUI["lecture"]
	elif float(body["occupe"]) > 0.0 or ctx.get("musique", false) or ctx.get("compagnie", false):
		e = ENNUI["occupe"]
	elif ctx.get("dedans", false):
		e = ENNUI["enferme"]
	body["ennui"] = clampf(ennui + e * h, 0.0, 100.0)

	# L'abattement.
	var peine := float(body.get("peine", 0.0))
	var d: float = PEINE["temps"]
	if ctx.get("pluie", false):
		d += PEINE["pluie"]
	if ctx.get("seul", false) and peine < SOLITUDE_MAX:
		d += PEINE["seul"] - PEINE["temps"]   # la solitude s'installe malgré le temps qui passe
	if int(ctx.get("corps", 0)) > 0 and ctx.get("dedans", false):
		d += float(PEINE["corps"]) * (1.0 - ENDURCI_PEINE * endurci)
	if float(body["ennui"]) > 60.0:
		d += PEINE["ennui"]
	if ctx.get("noir", false) and not dort:
		d += PEINE["noir"]
	if cuite:
		d += PEINE["cuite"]
	match int(ctx.get("sale", 0)):
		1:
			d += PEINE["sale"]
		2:
			d += PEINE["souille"]
	if _fumeur(profile) and float(body["manque"]) > MANQUE_APRES:
		d += PEINE["manque"]
	if ctx.get("feu", false):
		d += PEINE["feu"]
	if ctx.get("musique", false):
		d += PEINE["musique"]
	if ctx.get("compagnie", false):
		d += PEINE["compagnie"]
	if ctx.get("lecture", false):
		d += PEINE["lecture"]
	if dort:
		d += float(PEINE["lit_sec"]) if ctx.get("lit_sec", false) else float(PEINE["mal_dormi"])
	body["peine"] = clampf(peine + d * h, 0.0, 100.0)


# --- Ce qui arrive ---

## On vient de voir quelque chose : "mort_joueur" (un compagnon meurt tout près), "mort_habitant",
## "mort_animal" (le sien), "tue" (on a abattu un mort). L'habitude émousse le choc.
static func witness(body: Dictionary, quoi: String, profile: Dictionary = {}) -> void:
	var endurci := float(body.get("endurci", 0.0))
	var choc := (1.0 - ENDURCI_PEINE * endurci)
	var peur := choc * Traits.factor(profile, "panique")
	match quoi:
		"mort_joueur":
			body["peine"] = minf(100.0, float(body.get("peine", 0.0)) + 30.0 * choc)
			body["panique"] = minf(100.0, float(body.get("panique", 0.0)) + 40.0 * peur)
		"mort_habitant":
			body["peine"] = minf(100.0, float(body.get("peine", 0.0)) + 8.0 * choc)
			body["panique"] = minf(100.0, float(body.get("panique", 0.0)) + 15.0 * peur)
		"mort_animal":
			body["peine"] = minf(100.0, float(body.get("peine", 0.0)) + 25.0 * choc)
		"tue":
			body["endurci"] = minf(1.0, endurci + ENDURCI_PAR_TUE)


## On vient de faire quelque chose de ses mains : l'ennui recule pendant "minutes" minutes de jeu.
static func busy(body: Dictionary, minutes := 30.0) -> void:
	body["occupe"] = maxf(float(body.get("occupe", 0.0)), minutes * 60.0)


## Un repas. "chaud" : cuisiné et encore chaud. Renvoie ce qu'on en pense, en mots ("" si rien).
## Un repas chaud remonte ; trois fois de suite la même chose froide, ça pèse.
static func meal(body: Dictionary, type: String, chaud: bool) -> String:
	var menu: Array = body.get("menu", [])
	menu.append(type)
	while menu.size() > MENU:
		menu.pop_front()
	body["menu"] = menu
	if chaud:
		body["peine"] = maxf(0.0, float(body.get("peine", 0.0)) - 8.0)
		body["panique"] = maxf(0.0, float(body.get("panique", 0.0)) - 10.0)
		return "Un repas chaud. Ça remet d'aplomb."
	var n := menu.size()
	if n >= 3 and menu[n - 1] == menu[n - 2] and menu[n - 2] == menu[n - 3]:
		body["peine"] = minf(100.0, float(body.get("peine", 0.0)) + 5.0)
		return "Encore la même chose, froide. Ça ne passe plus."
	return ""


## Une rasade d'alcool fort : ça calme et ça console tout de suite, ça donne soif, ça brouille
## la vue si l'on insiste, et ça se paie le lendemain.
static func drink(body: Dictionary) -> String:
	body["ivresse"] = minf(IVRESSE_MAX, float(body.get("ivresse", 0.0)) + IVRESSE_DOSE)
	body["cuite_due"] = float(body.get("cuite_due", 0.0)) + CUITE_PAR_DOSE
	body["peine"] = maxf(0.0, float(body.get("peine", 0.0)) - 15.0)
	body["panique"] = maxf(0.0, float(body.get("panique", 0.0)) - 20.0)
	if body.has("soif"):
		body["soif"] = maxf(0.0, float(body["soif"]) - 4.0)
	if float(body["ivresse"]) > IVRE_FORT:
		return "L'alcool te monte à la tête."
	return "Ça brûle la gorge. Ça va mieux."


## Une cigarette : elle calme, surtout un fumeur ; elle fait tousser bientôt et coupe un peu le souffle.
static func smoke(body: Dictionary, profile: Dictionary = {}) -> String:
	var fumeur := _fumeur(profile)
	body["tabac"] = TABAC_DUREE
	body["manque"] = 0.0
	body["panique"] = maxf(0.0, float(body.get("panique", 0.0)) - (25.0 if fumeur else 10.0))
	body["peine"] = maxf(0.0, float(body.get("peine", 0.0)) - (6.0 if fumeur else 2.0))
	if body.has("toux"):
		body["toux"] = minf(float(body["toux"]), 600.0 if fumeur else 60.0)
	return "La fumée te calme." if fumeur else "Ça pique la gorge. Tu te sens un peu plus calme."


# --- Ce que le moral change ---

static func _panic_part(body: Dictionary) -> float:
	return clampf((float(body.get("panique", 0.0)) / 100.0 - 0.3) / 0.5, 0.0, 1.0)


static func _gloom_part(body: Dictionary) -> float:
	return clampf((float(body.get("peine", 0.0)) / 100.0 - 0.3) / 0.6, 0.0, 1.0)


## Ajoute aux effets du corps ceux du moral : la panique fait trembler, coupe le souffle et
## rétrécit la vue ("tunnel", de 0 à 1) ; l'abattement ralentit les gestes ; l'alcool brouille.
## Calme et sobre, rien ne change.
static func apply(effets: Dictionary, body: Dictionary) -> Dictionary:
	var p := _panic_part(body)
	var a := _gloom_part(body)
	if p > 0.0:
		effets["tremble"] = maxf(float(effets.get("tremble", 0.0)), p)
		effets["endurance"] = float(effets.get("endurance", 1.0)) * (1.0 - 0.35 * p)
		effets["tunnel"] = clampf((float(body.get("panique", 0.0)) / 100.0 - 0.35) / 0.55, 0.0, 1.0)
	if a > 0.0:
		effets["gestes"] = float(effets.get("gestes", 1.0)) * (1.0 + 0.4 * a)
		effets["abattu"] = a
	if float(body.get("ivresse", 0.0)) > IVRE_FORT:
		effets["tremble"] = maxf(float(effets.get("tremble", 0.0)), 0.3)
		effets["flou"] = maxf(float(effets.get("flou", 0.0)), 0.35)
	elif float(body.get("cuite", 0.0)) > 0.0:
		effets["flou"] = maxf(float(effets.get("flou", 0.0)), 0.15)
	if float(body.get("tabac", 0.0)) > 0.0:
		effets["endurance"] = float(effets.get("endurance", 1.0)) * 0.9
	return effets


## Une vraie toilette, quand on en avait besoin : la peine recule d'un coup.
static func washed(body: Dictionary) -> void:
	body["peine"] = maxf(0.0, float(body.get("peine", 0.0)) - TOILETTE)


## Ce qu'un repas nourrit encore quand on est abattu : l'appétit se coupe (1 = tout).
static func appetite(body: Dictionary) -> float:
	return 1.0 - 0.35 * _gloom_part(body)


## Ce que vaut le sommeil : la peine et la peur le gâchent (1 = tout).
static func sleep_factor(body: Dictionary) -> float:
	return 1.0 - 0.4 * _gloom_part(body) - 0.3 * _panic_part(body)


## Le moral dit en mots, sans chiffre. Rien quand tout va.
static func words(body: Dictionary, profile: Dictionary = {}) -> Array[String]:
	var out: Array[String] = []
	var panique := float(body.get("panique", 0.0))
	if panique > 75.0:
		out.append("Tu paniques : tes mains ne t'obéissent plus.")
	elif panique > 50.0:
		out.append("La peur te serre le ventre.")
	elif panique > 25.0:
		out.append("Tu es nerveux.")
	var peine := float(body.get("peine", 0.0))
	if peine > 75.0:
		out.append("Plus rien n'a de goût. Tu te traînes.")
	elif peine > 50.0:
		out.append("Tu es abattu.")
	elif peine > 25.0:
		out.append("Tu as le cafard.")
	var ennui := float(body.get("ennui", 0.0))
	if ennui > 70.0:
		out.append("Tu tournes en rond entre ces murs.")
	elif ennui > 40.0:
		out.append("Tu t'ennuies.")
	if float(body.get("ivresse", 0.0)) > IVRE_FORT:
		out.append("L'alcool te tourne la tête.")
	elif float(body.get("ivresse", 0.0)) > 0.0:
		out.append("L'alcool te réchauffe.")
	elif float(body.get("cuite", 0.0)) > 0.0:
		out.append("Ta tête cogne : tu as trop bu.")
	if _fumeur(profile) and float(body.get("manque", 0.0)) > MANQUE_APRES:
		out.append("Tu donnerais cher pour une cigarette.")
	return out


## Le fond du moral, pour la fiche : une phrase même quand tout va, et ce à quoi on s'est fait.
static func summary(body: Dictionary, profile: Dictionary = {}) -> Array[String]:
	var out := words(body, profile)
	if out.is_empty():
		out.append("Tu as la tête à peu près claire.")
	var endurci := float(body.get("endurci", 0.0))
	if endurci > 0.7:
		out.append("Les morts ne te font plus grand-chose.")
	elif endurci > 0.35:
		out.append("Tu t'habitues à les voir.")
	elif endurci > 0.1:
		out.append("Tu détournes moins les yeux qu'au début.")
	return out
