extends RefCounted
## Le mode test : ce qu'on tape dans la console (touche ², ou F1) pour essayer le jeu vite.
## Il ne s'ouvre que si l'hôte a lancé la partie en mode test (Tester.bat, case du menu ou
## option --triche) ; une partie ordinaire n'en garde aucune trace. Règles pures : on
## reconnaît la commande, l'objet, l'animal ou le lieu demandés. server.gd applique.

const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")

## Commande -> ce qu'elle fait (le texte de « aide »).
const COMMANDES := {
	"aide": "aide : cette liste",
	"donne": "donne OBJET [NOMBRE] : met des objets sur toi (ex. donne hache, donne conserve 5)",
	"objets": "objets [MOT] : les noms d'objets qui contiennent ce mot",
	"fais": "fais ENTITE [NOMBRE] : fait apparaître devant toi un mort, un vif, un rampant, un habitant, un chien, un chat ou une bête (chevreuil, lapin, rat, corbeau)",
	"vol": "vol : voler à travers tout (espace monte, Ctrl descend, Maj va vite) ; encore une fois pour redescendre",
	"invisible": "invisible : les morts et les habitants ne te voient ni ne t'entendent plus",
	"invincible": "invincible : plus rien ne te blesse ni ne te tue",
	"soigne": "soigne : repu, désaltéré, reposé, sans plaie ni infection",
	"heure": "heure H : avance le temps jusqu'à H heures (ex. heure 22)",
	"temps": "temps FACTEUR : le temps passe FACTEUR fois plus vite (1 pour revenir)",
	"va": "va LIEU : t'emmène à tilleuls, station, bremont, sarcy, aurele ou valdor",
	"tue": "tue [METRES] : les morts autour de toi tombent (30 m sans rien dire)",
}

## Les mots qu'on peut taper pour une commande, en plus de son nom.
const AUTRES_NOMS := {
	"help": "aide", "?": "aide", "give": "donne", "donner": "donne", "items": "objets",
	"spawn": "fais", "apparait": "fais", "fly": "vol", "voler": "vol", "noclip": "vol",
	"invis": "invisible", "god": "invincible", "soin": "soigne", "heal": "soigne",
	"time": "heure", "vitesse": "temps", "tp": "va", "aller": "va", "kill": "tue",
}

## Ce qu'on peut faire apparaître : {kind, genre}.
const ENTITES := {
	"mort": {"kind": "zombie", "genre": "traine"}, "zombie": {"kind": "zombie", "genre": "traine"},
	"vif": {"kind": "zombie", "genre": "vif"}, "rampant": {"kind": "zombie", "genre": "rampant"},
	"inconnu": {"kind": "zombie", "genre": ""},
	"habitant": {"kind": "civil", "genre": ""}, "civil": {"kind": "civil", "genre": ""},
	"survivant": {"kind": "civil", "genre": ""},
	"chien": {"kind": "chien", "genre": ""}, "chat": {"kind": "chat", "genre": ""},
	"chevreuil": {"kind": "chevreuil", "genre": ""}, "biche": {"kind": "chevreuil", "genre": ""},
	"lapin": {"kind": "lapin", "genre": ""}, "rat": {"kind": "rat", "genre": ""}, "corbeau": {"kind": "corbeau", "genre": ""},
}

const MAX_OBJETS := 50
const MAX_ENTITES := 30


## Minuscules, sans accents, les espaces en « _ » : « Boîte de conserve » -> « boite_de_conserve ».
static func plain(texte: String) -> String:
	var t := texte.strip_edges().to_lower()
	const ACCENTS := {"à": "a", "â": "a", "ä": "a", "é": "e", "è": "e", "ê": "e", "ë": "e", "î": "i", "ï": "i",
		"ô": "o", "ö": "o", "ù": "u", "û": "u", "ü": "u", "ç": "c", "œ": "oe", "'": "_", "-": "_", " ": "_"}
	for a: String in ACCENTS:
		t = t.replace(a, ACCENTS[a])
	return t


## {cmd, mots} : la commande reconnue ("" si inconnue) et ce qui la suit.
static func parse(ligne: String) -> Dictionary:
	var mots := Array(ligne.strip_edges().trim_prefix("/").split(" ", false))
	if mots.is_empty():
		return {"cmd": "", "mots": []}
	var cmd := plain(str(mots.pop_front()))
	cmd = AUTRES_NOMS.get(cmd, cmd)
	return {"cmd": cmd if COMMANDES.has(cmd) else "", "mots": mots}


## Sépare un nombre à la fin : ["conserve", "5"] -> {mot: "conserve", n: 5}. "n" vaut 1 sans
## nombre, et reste entre 1 et "plafond".
static func with_count(mots: Array, plafond: int) -> Dictionary:
	var reste := mots.duplicate()
	var n := 1
	if reste.size() > 1 and str(reste[-1]).is_valid_int():
		n = int(reste.pop_back())
	return {"mot": plain(" ".join(PackedStringArray(reste))), "n": clampi(n, 1, plafond)}


## Les types d'objets qui répondent à ce mot : le type exact s'il existe, sinon ceux dont le
## type ou le nom commence par ce mot, sinon ceux qui le contiennent. Triés.
static func find_items(mot: String) -> Array:
	mot = plain(mot)
	if mot == "":
		return []
	if Items.TYPES.has(mot):
		return [mot]
	var debut := []
	var dedans := []
	for type: String in Items.TYPES:
		var nom := plain(Items.nom(type))
		if type.begins_with(mot) or nom.begins_with(mot):
			debut.append(type)
		elif type.contains(mot) or nom.contains(mot):
			dedans.append(type)
	debut.sort()
	dedans.sort()
	return debut if not debut.is_empty() else dedans


## L'entité demandée ({kind, genre}), ou {} : accepte aussi un pluriel (« morts », « chiens »).
static func entity(mot: String) -> Dictionary:
	mot = plain(mot)
	if ENTITES.has(mot):
		return ENTITES[mot]
	if mot.ends_with("s") and ENTITES.has(mot.left(-1)):
		return ENTITES[mot.left(-1)]
	return {}


## La zone demandée (son id dans Layout.ZONES), ou "" : par son id ou le début de son nom.
static func place(mot: String) -> String:
	mot = plain(mot)
	if mot == "":
		return ""
	for z: Dictionary in Layout.ZONES:
		if str(z["id"]) == mot:
			return z["id"]
	for z: Dictionary in Layout.ZONES:
		var nom := plain(str(z["nom"]))
		if str(z["id"]).begins_with(mot) or nom.begins_with(mot) or nom.trim_prefix("les_").begins_with(mot) \
				or nom.trim_prefix("la_").begins_with(mot) or nom.trim_prefix("saint_").begins_with(mot):
			return z["id"]
	return ""


## Secondes de jeu à faire passer pour arriver à "h" heures (toujours en avant, moins d'un jour).
static func until_hour(t: float, h: float) -> float:
	var maintenant := fposmod(t, 86400.0) / 3600.0
	var ecart := fposmod(h - maintenant, 24.0)
	return ecart * 3600.0


## Le texte de « aide ».
static func help() -> String:
	var lignes := PackedStringArray()
	for c: String in COMMANDES:
		lignes.append(COMMANDES[c])
	return "\n".join(lignes)
