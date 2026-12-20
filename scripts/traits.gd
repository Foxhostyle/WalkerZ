extends RefCounted
## Traits de personnage, métiers et animal de compagnie, choisis avant la partie.
## Chaque trait a un coût en points : les qualités coûtent, les défauts rapportent.
## Le total doit rester positif ou nul. Les effets sont des multiplicateurs lus par le jeu.

const MAX_DEFAUTS := 4

## effets : clé -> facteur (multiplié) ou bonus (ajouté, clés qui finissent par "_plus").
const TRAITS := {
	"sportif": {"nom": "Sportif", "cout": 4, "desc": "Tu cours plus longtemps et tu récupères plus vite.",
		"effets": {"endurance": 1.35}},
	"robuste": {"nom": "Robuste", "cout": 4, "desc": "Les coups te font moins mal et tu saignes moins.",
		"effets": {"degats": 0.8, "saignement": 0.7}},
	"discret": {"nom": "Discret", "cout": 3, "desc": "Tes pas et tes gestes s'entendent de moins loin.",
		"effets": {"bruit": 0.7}},
	"bricoleur": {"nom": "Bricoleur", "cout": 3, "desc": "Tes mains savent : moins de gestes pour fabriquer, et du travail solide.",
		"effets": {"gestes": 0.7, "qualite_plus": 0.15}},
	"secouriste": {"nom": "Secouriste", "cout": 3, "desc": "Tes pansements tiennent mieux, tu désinfectes proprement et tu sais reconnaître une fièvre.",
		"effets": {"soin": 1.5, "desinfection": 1.4, "diagnostic_plus": 1.0}},
	"estomac_solide": {"nom": "Estomac solide", "cout": 2, "desc": "Tu supportes mieux une eau douteuse ou un repas avancé.",
		"effets": {"intox": 0.4}},
	"petit_mangeur": {"nom": "Petit mangeur", "cout": 3, "desc": "Tu tiens longtemps avec peu.",
		"effets": {"faim": 0.75}},
	"resistant_froid": {"nom": "Dur au froid", "cout": 2, "desc": "Tu supportes quatre degrés de moins que les autres.",
		"effets": {"froid_plus": 4.0}},
	"ami_des_betes": {"nom": "Ami des bêtes", "cout": 2, "desc": "Ton animal a moins peur près de toi et se calme vite.",
		"effets": {"peur_animal": 0.6}},
	"dort_peu": {"nom": "Petit dormeur", "cout": 2, "desc": "La fatigue vient plus lentement.",
		"effets": {"fatigue": 0.75}},
	"bonne_immunite": {"nom": "Bonnes défenses", "cout": 4, "desc": "Une morsure s'infecte moins souvent, et la maladie avance moins vite.",
		"effets": {"infection": 0.6, "progression": 0.8}},
	"costaud": {"nom": "Costaud", "cout": 3, "desc": "Tu portes lourd sans que ça te coupe les jambes.",
		"effets": {"portage": 1.35}},
	"fouineur": {"nom": "Fouineur", "cout": 2, "desc": "Placards, tiroirs, rayons : tu en fais le tour bien plus vite.",
		"effets": {"fouille": 0.6}},
	"sang_froid": {"nom": "Sang-froid", "cout": 3, "desc": "Les morts, le noir, le sang : tu gardes la tête claire quand d'autres la perdent.",
		"effets": {"panique": 0.55}},

	"fumeur": {"nom": "Fumeur", "cout": -3, "desc": "Souffle court, et une toux qui part quand il ne faut pas.",
		"effets": {"endurance": 0.8, "toux_plus": 1.0}},
	"asthmatique": {"nom": "Asthmatique", "cout": -4, "desc": "Tu t'essouffles très vite.",
		"effets": {"endurance": 0.65}},
	"frileux": {"nom": "Frileux", "cout": -2, "desc": "Tu as froid quatre degrés avant les autres.",
		"effets": {"froid_plus": -4.0}},
	"gros_mangeur": {"nom": "Gros mangeur", "cout": -3, "desc": "Il te faut davantage pour tenir.",
		"effets": {"faim": 1.3}},
	"maladroit": {"nom": "Maladroit", "cout": -3, "desc": "Il te faut plus de gestes pour fabriquer, et tu te blesses plus facilement avec une lame.",
		"effets": {"gestes": 1.4, "qualite_plus": -0.15, "coupure": 2.5}},
	"bruyant": {"nom": "Bruyant", "cout": -3, "desc": "Tu marches lourdement : on t'entend de plus loin.",
		"effets": {"bruit": 1.3}},
	"myope": {"nom": "Myope", "cout": -2, "desc": "Sans tes lunettes, le lointain est flou.",
		"effets": {"myopie_plus": 1.0}},
	"peureux": {"nom": "Peureux", "cout": -3, "desc": "Près des morts, tes mains tremblent et ton souffle s'emballe.",
		"effets": {"peur_plus": 1.0, "panique": 1.6}},
	"fragile": {"nom": "Fragile", "cout": -4, "desc": "Les coups te font plus mal et tu saignes davantage.",
		"effets": {"degats": 1.2, "saignement": 1.4}},
	"insomniaque": {"nom": "Insomniaque", "cout": -2, "desc": "Le sommeil te repose mal.",
		"effets": {"sommeil": 0.7}},
	"allergique": {"nom": "Allergique aux animaux", "cout": -1, "desc": "Pas d'animal de compagnie pour toi.",
		"effets": {"sans_animal_plus": 1.0}},
	"chetif": {"nom": "Chétif", "cout": -3, "desc": "Un sac plein te scie vite les épaules.",
		"effets": {"portage": 0.7}},
}

## Le métier donne de quoi commencer et un savoir-faire. "objets" : ce qu'on a chez soi au départ.
const METIERS := {
	"employe": {"nom": "Employé de bureau", "desc": "Rien de spécial, mais un peu d'argent de côté.",
		"argent": 120, "objets": ["telephone"], "effets": {}},
	"infirmier": {"nom": "Infirmier", "desc": "Tu sais soigner et tu as une trousse à la maison.",
		"argent": 60, "objets": ["bandage", "bandage", "desinfectant", "thermometre"], "effets": {"soin": 1.3, "desinfection": 1.3, "diagnostic_plus": 1.0}},
	"menuisier": {"nom": "Menuisier", "desc": "Tu as des outils et le coup de main.",
		"argent": 60, "objets": ["marteau", "scie", "clous", "planche", "planche"], "effets": {"gestes": 0.8, "qualite_plus": 0.1}},
	"cuisinier": {"nom": "Cuisinier", "desc": "Un bon couteau, et tu tires plus d'un repas.",
		"argent": 60, "objets": ["couteau", "casserole", "riz"], "effets": {"cuisine": 1.25}},
	"vigile": {"nom": "Agent de sécurité", "desc": "Tu frappes sans t'épuiser et tu as une lampe.",
		"argent": 60, "objets": ["lampe", "piles"], "effets": {"combat": 0.75}},
	"etudiant": {"nom": "Étudiant", "desc": "Peu d'argent, mais deux livres et l'habitude de lire.",
		"argent": 30, "objets": ["livre", "livre"], "effets": {"lecture": 1.5}},
	"sans_emploi": {"nom": "Sans emploi", "desc": "Presque rien, mais du temps pour apprendre : deux points de trait en plus.",
		"argent": 15, "objets": [], "effets": {}, "points": 2},
}

const ANIMAUX := {
	"aucun": {"nom": "Aucun animal"},
	"chien": {"nom": "Un chien", "desc": "Il te suit, sent le danger avant toi, mais aboie quand il a peur."},
	"chat": {"nom": "Un chat", "desc": "Discret et indépendant ; il miaule quand il a faim et se cache quand il a peur."},
}


## Fiche par défaut d'un personnage.
static func default_profile() -> Dictionary:
	return {"traits": [], "metier": "employe", "animal": "aucun"}


## Points restants : positif ou nul = fiche valable.
static func points(profile: Dictionary) -> int:
	var total := int(METIERS.get(profile.get("metier", ""), {}).get("points", 0))
	for t: String in profile.get("traits", []):
		if TRAITS.has(t):
			total -= int(TRAITS[t]["cout"])
	return total


static func defauts(profile: Dictionary) -> int:
	var n := 0
	for t: String in profile.get("traits", []):
		if TRAITS.has(t) and int(TRAITS[t]["cout"]) < 0:
			n += 1
	return n


## Nettoie une fiche reçue du réseau : traits inconnus ou en double retirés, budget respecté.
static func sanitize(profile: Variant) -> Dictionary:
	var out := default_profile()
	if typeof(profile) != TYPE_DICTIONARY:
		return out
	var metier: String = str(profile.get("metier", "employe"))
	out["metier"] = metier if METIERS.has(metier) else "employe"
	var traits: Array = []
	var recus: Variant = profile.get("traits", [])
	if typeof(recus) == TYPE_ARRAY:
		for t: Variant in recus:
			if typeof(t) == TYPE_STRING and TRAITS.has(t) and not traits.has(t):
				traits.append(t)
	out["traits"] = traits
	# Trop de défauts ou budget négatif : on retire les qualités les plus chères, puis les défauts en trop.
	while defauts(out) > MAX_DEFAUTS:
		for t: String in traits:
			if int(TRAITS[t]["cout"]) < 0:
				traits.erase(t)
				break
	while points(out) < 0:
		var pire := ""
		for t: String in traits:
			if pire == "" or int(TRAITS[t]["cout"]) > int(TRAITS[pire]["cout"]):
				pire = t
		if pire == "":
			break
		traits.erase(pire)
	var animal: String = str(profile.get("animal", "aucun"))
	out["animal"] = animal if ANIMAUX.has(animal) else "aucun"
	if has(out, "sans_animal"):
		out["animal"] = "aucun"
	return out


## Facteur multiplicatif cumulé pour une clé (1.0 si aucun trait n'en parle).
static func factor(profile: Dictionary, cle: String) -> float:
	var f := 1.0
	for effets: Dictionary in _all_effects(profile):
		if effets.has(cle):
			f *= float(effets[cle])
	return f


## Somme des bonus d'une clé "xxx_plus" (0.0 si aucun).
static func bonus(profile: Dictionary, cle: String) -> float:
	var b := 0.0
	for effets: Dictionary in _all_effects(profile):
		if effets.has(cle + "_plus"):
			b += float(effets[cle + "_plus"])
	return b


static func has(profile: Dictionary, cle: String) -> bool:
	return bonus(profile, cle) > 0.0


static func _all_effects(profile: Dictionary) -> Array:
	var out := []
	for t: String in profile.get("traits", []):
		if TRAITS.has(t):
			out.append(TRAITS[t]["effets"])
	var metier: String = profile.get("metier", "")
	if METIERS.has(metier):
		out.append(METIERS[metier]["effets"])
	return out
