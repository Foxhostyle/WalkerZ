extends RefCounted
## Les meubles où l'on range et où l'on fouille : placards, armoires, frigos, tiroirs, rayons…
## Chaque genre de meuble a ses compartiments, de petites grilles comme les poches d'un sac
## (voir grid.gd). Ici, seulement les règles : ce qui tient où, ce qu'on y trouve au départ,
## combien de temps prend la fouille, ce que le froid conserve. L'hôte les applique (server.gd).
##
## Ce que contient un meuble : [{uid, type, poche, x, y, rot, etat}], comme un sac posé
## (etat["contenu"]). "vente" en plus pour ce qui est en rayon dans un commerce.

const Items := preload("res://scripts/items.gd")
const Grid := preload("res://scripts/grid.gd")

const PORTEE := 2.2          # distance au meuble (m) pour l'ouvrir
const PORTEE_MAX := 2.8      # au-delà, il se referme
const OUVERTURE := 0.6       # secondes avant de voir le premier objet
const PAR_OBJET := 0.5       # secondes pour découvrir chaque objet
const DANS_LE_NOIR := 2.2    # à tâtons, c'est plus long
const BRUIT_GESTE := 2.0     # prendre ou ranger s'entend à deux pas
const CHAUD := 1.25          # frigo sans courant, porte fermée : ça tourne plus vite qu'à l'air
const DETRUIT := 0.7         # part du contenu perdue quand une bombe touche le bâtiment

## Ce qui se garde au frais, ce qui se pend dans une armoire, ce qui traîne dans un tiroir de chevet.
const FRAIS := ["viande", "pomme", "soda", "eau", "pain", "antibiotiques", "carotte", "chou", "tomate"]
const LINGE := ["pull", "bonnet", "veste", "impermeable", "tissu", "lunettes", "banane", "sac_ecole", "sac_sport", "sac_rando", "sac_militaire",
	"blouson_cuir", "jean_epais", "gants", "bottes", "casque"]
const CHEVET := ["livre", "montre", "lampe", "piles", "bandage", "desinfectant", "thermometre", "antibiotiques", "lunettes",
	"telephone", "allumettes", "briquet", "fil", "antidouleur", "savon", "cigarettes"]

## Les genres de meubles qui s'ouvrent.
##   nom     : titre du panneau ; invite : ce qu'on lit en le visant (« [E] Fouiller le placard »)
##   bruit   : distance à laquelle on l'entend s'ouvrir
##   objets  : [au moins, au plus] objets au départ
##   poches  : compartiments {nom, cases} ; "long" : longueur du plus long objet qu'on y couche ;
##             "froid" : par combien le froid ralentit ce qui se gâte, tant qu'il y a du courant
##   garde   : seuls ces objets y sont rangés au départ ; sauf : ceux-là jamais
##   defaut  : table de butin si celle du lieu n'a rien qui convienne
const MEUBLES := {
	"placard": {"nom": "Placard", "invite": "le placard", "bruit": 3.0, "objets": [2, 4], "sauf": ["viande"],
		"poches": [{"nom": "Gauche", "cases": Vector2i(3, 3)}, {"nom": "Droite", "cases": Vector2i(3, 3)}]},
	"frigo": {"nom": "Frigo", "invite": "le frigo", "bruit": 4.0, "objets": [1, 3], "garde": FRAIS,
		"defaut": [["eau", 3], ["soda", 3], ["pomme", 2], ["viande", 2], ["pain", 1]],
		"poches": [{"nom": "Clayettes", "cases": Vector2i(4, 3), "froid": 6.0}, {"nom": "Porte", "cases": Vector2i(1, 3), "froid": 6.0},
			{"nom": "Congélateur", "cases": Vector2i(4, 2), "froid": 40.0}]},
	"armoire": {"nom": "Armoire", "invite": "l'armoire", "bruit": 3.5, "objets": [1, 3], "garde": LINGE,
		"defaut": [["tissu", 3], ["pull", 2], ["bonnet", 1], ["impermeable", 1]],
		"poches": [{"nom": "Penderie", "cases": Vector2i(4, 4), "long": 1.4}, {"nom": "Étagère du haut", "cases": Vector2i(4, 2)}]},
	"chevet": {"nom": "Table de chevet", "invite": "la table de chevet", "bruit": 2.5, "objets": [0, 2], "garde": CHEVET,
		"defaut": [["livre", 3], ["piles", 1], ["allumettes", 1], ["montre", 1]],
		"poches": [{"nom": "Tiroir", "cases": Vector2i(2, 2)}]},
	"bureau": {"nom": "Bureau", "invite": "le bureau", "bruit": 3.0, "objets": [0, 2],
		"poches": [{"nom": "Tiroir du haut", "cases": Vector2i(4, 1)}, {"nom": "Tiroir du bas", "cases": Vector2i(4, 2)}]},
	"etagere": {"nom": "Étagère", "invite": "l'étagère", "bruit": 2.5, "objets": [2, 4],
		"poches": [{"nom": "Rayon du haut", "cases": Vector2i(5, 2), "long": 1.4}, {"nom": "Rayon du milieu", "cases": Vector2i(5, 2), "long": 1.4},
			{"nom": "Rayon du bas", "cases": Vector2i(5, 2), "long": 1.4}]},
	"rayon": {"nom": "Rayonnage", "invite": "le rayonnage", "bruit": 2.5, "objets": [2, 4],
		"poches": [{"nom": "Tablette du haut", "cases": Vector2i(6, 2), "long": 1.4}, {"nom": "Tablette du milieu", "cases": Vector2i(6, 2), "long": 1.4},
			{"nom": "Tablette du bas", "cases": Vector2i(6, 2), "long": 1.4}]},
	"casier": {"nom": "Casier", "invite": "le casier", "bruit": 5.0, "objets": [0, 2],
		"poches": [{"nom": "Tablette", "cases": Vector2i(2, 1)}, {"nom": "Casier", "cases": Vector2i(2, 4), "long": 1.4}]},
	"comptoir": {"nom": "Comptoir", "invite": "le comptoir", "bruit": 3.0, "objets": [0, 2],
		"poches": [{"nom": "Tiroir", "cases": Vector2i(2, 1)}, {"nom": "Dessous", "cases": Vector2i(5, 2)}]},
	"cuisiniere": {"nom": "Cuisinière", "invite": "le four", "bruit": 4.0, "objets": [0, 1], "garde": ["casserole", "allumettes"],
		"defaut": [["casserole", 3], ["allumettes", 1]],
		"poches": [{"nom": "Four", "cases": Vector2i(3, 2)}]},
	"caisse": {"nom": "Caisse", "invite": "la caisse", "bruit": 5.0, "objets": [2, 4],
		"poches": [{"nom": "Caisse", "cases": Vector2i(5, 4), "long": 1.1}]},
	"etabli": {"nom": "Établi", "invite": "l'établi", "bruit": 3.5, "objets": [1, 3],
		"poches": [{"nom": "Tiroir", "cases": Vector2i(4, 1)}, {"nom": "Dessous", "cases": Vector2i(6, 2), "long": 1.4}]},
	"pupitre": {"nom": "Pupitre", "invite": "le pupitre", "bruit": 2.5, "objets": [0, 1],
		"garde": ["livre", "barre", "pomme", "telephone", "lunettes", "ruban"], "defaut": [["livre", 3], ["barre", 1]],
		"poches": [{"nom": "Casier", "cases": Vector2i(3, 1)}]},
	# Ce qui suit est rempli après tout le reste, par un tirage à part ("apres") : le butin des
	# meubles d'avant ne change pas d'une version à l'autre.
	"evier": {"nom": "Sous l'évier", "invite": "sous l'évier", "bruit": 3.0, "objets": [0, 2], "apres": true,
		"garde": ["seau", "tissu", "ruban", "bache", "bouteille", "desinfectant", "gants", "allumettes", "corde", "alcool"],
		"defaut": [["seau", 3], ["tissu", 3], ["bouteille", 2], ["gants", 2], ["ruban", 1], ["desinfectant", 1], ["bache", 1]],
		"poches": [{"nom": "Dessous", "cases": Vector2i(3, 2)}]},
	"lit": {"nom": "Sous le lit", "invite": "sous le lit", "bruit": 2.0, "objets": [0, 1], "apres": true,
		"garde": ["sac_sport", "sac_ecole", "bottes", "livre", "batte", "lampe", "pull", "tissu", "jean_epais", "banane"],
		"defaut": [["livre", 3], ["tissu", 2], ["bottes", 1], ["sac_sport", 1], ["lampe", 1]],
		"poches": [{"nom": "Dessous", "cases": Vector2i(5, 2), "long": 1.4}]},
	"voiture": {"nom": "Voiture", "invite": "la voiture", "bruit": 5.0, "objets": [0, 3], "apres": true,
		"defaut": [["eau", 3], ["livre", 2], ["ruban", 2], ["corde", 2], ["lampe", 2], ["piles", 1], ["tissu", 2], ["bache", 2],
			["gants", 1], ["barre", 2], ["soda", 1], ["lunettes", 1], ["briquet", 2], ["essence", 1], ["impermeable", 1],
			["sac_sport", 1], ["marteau", 1], ["couteau", 1], ["telephone", 1], ["bandage", 1]],
		"poches": [{"nom": "Coffre", "cases": Vector2i(5, 3), "long": 1.2}, {"nom": "Boîte à gants", "cases": Vector2i(2, 1)}]},
	"epave": {"nom": "Épave", "invite": "l'épave", "bruit": 5.0, "objets": [0, 1], "apres": true,
		"defaut": [["tissu", 3], ["bouteille", 2], ["ruban", 1], ["corde", 1], ["livre", 1], ["briquet", 1], ["eau", 1]],
		"poches": [{"nom": "Coffre", "cases": Vector2i(5, 3), "long": 1.2}, {"nom": "Boîte à gants", "cases": Vector2i(2, 1)}]},
	"ambulance": {"nom": "Ambulance", "invite": "l'ambulance", "bruit": 5.0, "objets": [2, 4], "apres": true,
		"defaut": [["bandage", 5], ["desinfectant", 3], ["attelle", 2], ["antidouleur", 2], ["fil", 1], ["thermometre", 1], ["eau", 1]],
		"poches": [{"nom": "Cellule", "cases": Vector2i(5, 3), "long": 1.2}, {"nom": "Boîte à gants", "cases": Vector2i(2, 1)}]},
	# Un corps au sol : ce qu'il a sur lui se tire à la première fouille (voir corpse_loot).
	"corps": {"nom": "Corps", "invite": "le corps", "bruit": 2.0, "objets": [0, 0], "apres": true,
		"poches": [{"nom": "Poches", "cases": Vector2i(2, 2)}, {"nom": "Sur lui", "cases": Vector2i(3, 2)}]},
	# Le corps d'un joueur : il garde ce qu'il avait sur lui (voir strip), poches du pantalon comprises.
	"depouille": {"nom": "Corps", "invite": "le corps", "bruit": 2.0, "objets": [0, 0], "apres": true,
		"poches": [{"nom": "Poche gauche", "cases": Vector2i(1, 2)}, {"nom": "Poche droite", "cases": Vector2i(1, 2)},
			{"nom": "Sur lui", "cases": Vector2i(6, 5)}]},
}

## Comment chaque genre de meuble se montre ouvert (voir open_view) ; absent : rien ne bouge.
const OUVERTURES := {"placard": "portes", "armoire": "portes", "frigo": "porte", "casier": "porte", "cuisiniere": "porte",
	"evier": "portes", "chevet": "tiroir", "bureau": "tiroir", "comptoir": "tiroir", "pupitre": "tiroir", "etabli": "tiroir",
	"caisse": "couvercle", "voiture": "coffre", "epave": "coffre", "ambulance": "coffre"}

## Les voitures garées sont souvent fermées à clé : il faut casser une vitre. Les épaves et
## l'ambulance sont restées ouvertes.
const VOITURE_FERMEE := 0.55
const GENRES_VOITURE := ["voiture", "epave", "ambulance"]

## Forcer une portière fermée à clé, plutôt que briser la vitre : il faut de quoi faire levier.
## Chaque outil : les secondes que prend un effort. La tôle grince à chaque fois, bien moins loin
## qu'une vitre qui casse ; au dernier effort la serrure cède.
const LEVIERS := {"pied_de_biche": 1.6}
const FORCE_EFFORTS := 4
const BRUIT_FORCE := 9.0

## Ce qu'un mort avait sur lui, selon ce qu'il était : [au moins, au plus] objets, puis la table.
const CORPS := {
	"habitant": [[0, 2], [["telephone", 4], ["montre", 3], ["briquet", 3], ["allumettes", 1], ["barre", 2], ["lunettes", 2], ["bonnet", 1], ["piles", 1], ["livre", 1]]],
	"soignant": [[1, 3], [["bandage", 5], ["desinfectant", 3], ["antidouleur", 3], ["thermometre", 2], ["fil", 1], ["montre", 1], ["telephone", 1]]],
	"ouvrier": [[1, 2], [["gants", 4], ["ruban", 3], ["briquet", 2], ["couteau", 1], ["clous", 2], ["barre", 2], ["telephone", 1], ["montre", 1]]],
	"soldat": [[1, 3], [["conserve", 3], ["bandage", 3], ["couteau", 2], ["lampe", 2], ["piles", 2], ["briquet", 1], ["gants", 1], ["corde", 1]]],
	"policier": [[1, 2], [["lampe", 4], ["piles", 2], ["radio", 2], ["bandage", 1], ["telephone", 2], ["montre", 1]]],
	"etudiant": [[0, 2], [["livre", 4], ["telephone", 3], ["barre", 3], ["briquet", 1], ["lunettes", 1], ["soda", 1]]],
	"commercant": [[0, 2], [["montre", 2], ["telephone", 3], ["briquet", 2], ["ouvre_boite", 1], ["barre", 2], ["ruban", 1]]],
	# Arrivé par la route : il a marché longtemps avec ce qu'il avait pu emporter.
	"voyageur": [[0, 2], [["bouteille", 3], ["eau", 1], ["barre", 2], ["briquet", 2], ["allumettes", 1], ["couteau", 1], ["bandes_sales", 2], ["tissu", 2], ["conserve", 1], ["piles", 1]]],
	# Un joueur : ce qu'il portait est resté sur lui (voir strip), rien ne se tire au sort.
	"joueur": [[0, 0], []],
}
## Ce qu'était quelqu'un d'après l'endroit où il vivait ou travaillait (genre du bâtiment).
const CORPS_DE := {"maison": "habitant", "immeuble": "habitant", "hopital": "soignant", "pharmacie": "soignant",
	"usine": "ouvrier", "entrepot": "ouvrier", "quincaillerie": "ouvrier", "garage": "ouvrier", "caserne": "soldat",
	"police": "policier", "universite": "etudiant", "ecole": "etudiant", "magasin": "commercant", "superette": "commercant",
	"bar": "commercant", "mairie": "habitant", "station": "ouvrier"}


## Genre d'un meuble du plan (voir Layout.furniture) s'il s'ouvre, "" sinon.
static func genre(f: Dictionary) -> String:
	var g: String = f.get("var", f.get("type", ""))
	if not MEUBLES.has(g):
		g = f.get("type", "")    # un grand lit, un lit d'hôpital : un lit
	return g if MEUBLES.has(g) else ""


static func pockets(g: String) -> Array:
	return MEUBLES[g]["poches"] if MEUBLES.has(g) else []


## Ce qu'on lit en visant le meuble.
static func prompt(g: String) -> String:
	return "[E] Fouiller %s" % MEUBLES[g]["invite"] if MEUBLES.has(g) else ""


## Vrai si ce meuble garde au froid tant qu'il a du courant.
static func is_cold(g: String) -> bool:
	for comp: Dictionary in pockets(g):
		if comp.has("froid"):
			return true
	return false


## Nombre de cases d'un meuble, tous compartiments réunis.
static func capacity(g: String) -> int:
	var n := 0
	for comp: Dictionary in pockets(g):
		n += (comp["cases"] as Vector2i).x * (comp["cases"] as Vector2i).y
	return n


static func find(contenu: Array, uid: int) -> Dictionary:
	for e: Dictionary in contenu:
		if int(e["uid"]) == uid:
			return e
	return {}


# --- Ranger ---

## Vrai si l'objet tient à cet endroit du meuble : le compartiment existe, accepte ce genre
## d'objet, rien ne dépasse ni ne chevauche. "ignore_uid" : l'objet qu'on déplace.
static func can_place(g: String, contenu: Array, type: String, poche: int, x: int, y: int, rot: bool, ignore_uid := Grid.AUCUN) -> bool:
	var comps := pockets(g)
	if not Items.TYPES.has(type) or Items.TYPES[type].has("fixe") or poche < 0 or poche >= comps.size():
		return false
	var comp: Dictionary = comps[poche]
	if not Grid.fits_kind(type, comp):
		return false
	var s := Grid.footprint(type, rot)
	var cases: Vector2i = comp["cases"]
	if x < 0 or y < 0 or x + s.x > cases.x or y + s.y > cases.y:
		return false
	for e: Dictionary in contenu:
		if int(e["uid"]) == ignore_uid or int(e.get("poche", 0)) != poche:
			continue
		var o := Grid.footprint(e["type"], bool(e.get("rot", false)))
		var ox := int(e["x"])
		var oy := int(e["y"])
		if x < ox + o.x and ox < x + s.x and y < oy + o.y and oy < y + s.y:
			return false
	return true


## Première place libre dans le meuble : {poche, x, y, rot}, ou {}. "d_abord" : le compartiment
## qu'on essaie en premier.
static func find_spot(g: String, contenu: Array, type: String, ignore_uid := Grid.AUCUN, d_abord := -1) -> Dictionary:
	var comps := pockets(g)
	var ordre := range(comps.size())
	if d_abord >= 0 and d_abord < comps.size():
		ordre.erase(d_abord)
		ordre.push_front(d_abord)
	for poche: int in ordre:
		var cases: Vector2i = comps[poche]["cases"]
		for rot: bool in [false, true]:
			for y in cases.y:
				for x in cases.x:
					if can_place(g, contenu, type, poche, x, y, rot, ignore_uid):
						return {"poche": poche, "x": x, "y": y, "rot": rot}
	return {}


## Range une liste d'objets dans un meuble vide : [{type, poche, x, y, rot}]. Ce qui ne rentre
## pas est laissé de côté.
static func pack_types(g: String, types: Array) -> Array:
	var contenu := []
	for i in types.size():
		var spot := find_spot(g, contenu, types[i])
		if spot.is_empty():
			continue
		var e := {"uid": -1 - i, "type": types[i]}
		e.merge(spot)
		contenu.append(e)
	for e: Dictionary in contenu:
		e.erase("uid")
	return contenu


# --- Le butin de départ ---

## La table de butin d'un meuble, à partir de celle du lieu ([[type, poids]]) : un frigo ne
## garde que le frais, une armoire le linge… Si rien ne convient, la table propre au meuble.
static func table_for(g: String, base: Array) -> Array:
	var info: Dictionary = MEUBLES[g]
	var out := []
	for e: Array in base:
		if info.has("garde") and not (info["garde"] as Array).has(e[0]):
			continue
		if (info.get("sauf", []) as Array).has(e[0]):
			continue
		out.append(e)
	if out.is_empty():
		return info.get("defaut", [])
	return out


static func pick(table: Array, rng: RandomNumberGenerator) -> String:
	var total := 0
	for e: Array in table:
		total += int(e[1])
	var tirage := rng.randi() % total
	for e: Array in table:
		tirage -= int(e[1])
		if tirage < 0:
			return e[0]
	return table[0][0]


## Ce qu'un meuble contient à la création du monde : [{type, poche, x, y, rot}] (+ "vente" dans
## un commerce). "base" : la table de butin de la pièce ou du bâtiment.
static func fill(g: String, base: Array, rng: RandomNumberGenerator, vente := false) -> Array:
	var info: Dictionary = MEUBLES[g]
	var table := table_for(g, base)
	var combien := rng.randi_range(int(info["objets"][0]), int(info["objets"][1]))
	if table.is_empty():
		return []
	var types := []
	for i in combien:
		types.append(pick(table, rng))
	var contenu := pack_types(g, types)
	if vente:
		for e: Dictionary in contenu:
			e["vente"] = true
	return contenu


## Vrai si ce meuble est rempli par le tirage à part (voir MEUBLES, "apres").
static func is_late(g: String) -> bool:
	return MEUBLES.has(g) and MEUBLES[g].get("apres", false)


# --- Voitures et corps ---

## Vrai si cette voiture est fermée à clé au début de la partie : il faudra briser une vitre.
static func car_locked(g: String, key: int, graine: int) -> bool:
	if g != "voiture":
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, graine, 41])
	return rng.randf() < VOITURE_FERMEE


## Vrai si cet objet fait levier sur une portière.
static func levers(type: String) -> bool:
	return LEVIERS.has(type)


## Secondes entre deux efforts sur la portière avec cet outil. "adresse" : moins de 1, on va plus vite.
static func lever_delay(outil: String, adresse := 1.0) -> float:
	return float(LEVIERS.get(outil, 2.5)) * clampf(adresse, 0.5, 1.6)


## Un effort de plus sur une portière qui en a déjà subi "deja". Renvoie {efforts, cede}.
static func force_car(deja: int) -> Dictionary:
	var n := maxi(0, deja) + 1
	return {"efforts": n, "cede": n >= FORCE_EFFORTS}


## Ce qu'on lit en plus devant une voiture garée, un levier en main ("" sinon). Celui qui vise
## ne sait pas si elle est fermée : il le saura en essayant. "inv" : on n'y regarde que les mains.
static func lever_prompt(g: String, inv: Array) -> String:
	if g != "voiture":
		return ""
	for it: Dictionary in inv:
		if Grid.MAINS.has(it.get("slot", "")) and levers(it["type"]):
			return "[F] Forcer la portière (tenir)"
	return ""


## Ce qu'était un mort : "joueur", sinon d'après le bâtiment d'où il venait ("" : la route).
static func corpse_kind(batiment: String, joueur := false) -> String:
	if joueur:
		return "joueur"
	return CORPS_DE.get(batiment, "voyageur")


## Ce que devient ce que portait un joueur qui meurt. Ce qu'il tenait lui échappe des mains ;
## le reste demeure sur lui : le contenu des poches du pantalon à sa place, les vêtements et le
## sac avec ce qu'ils contiennent (etat["contenu"]). Ce qui ne tient pas sur le corps tombe aussi.
## Renvoie {"corps": contenu du meuble « depouille », "tombe": objets de l'inventaire à poser au
## sol}. Retire de "inv" ce que le corps garde ; ce qui tombe y reste, avec son contenu.
static func strip(inv: Array) -> Dictionary:
	var corps := []
	var tombe := []
	for it: Dictionary in inv.duplicate():
		if not inv.has(it):
			continue    # déjà emporté dans un sac ou une veste
		var uid := int(it["uid"])
		var spot := {}
		if Grid.MAINS.has(it["slot"]):
			tombe.append(it)
			continue
		if it["slot"] == "poche":
			if int(it.get("dans", Grid.PANTALON)) != Grid.PANTALON:
				continue    # dans un sac ou une veste : il suivra son contenant
			spot = {"poche": int(it.get("poche", 0)), "x": int(it["x"]), "y": int(it["y"]), "rot": bool(it["rot"])}
			if not can_place("depouille", corps, it["type"], spot["poche"], spot["x"], spot["y"], spot["rot"]):
				spot = find_spot("depouille", corps, it["type"])
		else:
			spot = find_spot("depouille", corps, it["type"], Grid.AUCUN, 2)
		if spot.is_empty():
			tombe.append(it)
			continue
		var etat: Dictionary = it.get("etat", {})
		var dedans := Grid.pack(inv, uid)
		if not dedans.is_empty():
			etat["contenu"] = dedans
		inv.erase(it)
		var e := {"uid": uid, "type": it["type"], "etat": etat}
		e.merge(spot)
		corps.append(e)
	return {"corps": corps, "tombe": tombe}


## Ce qu'un corps a sur lui, rangé dans ses poches : [{type, poche, x, y, rot}].
static func corpse_loot(quoi: String, rng: RandomNumberGenerator) -> Array:
	var def: Array = CORPS.get(quoi, CORPS["voyageur"])
	var table: Array = def[1]
	if table.is_empty():
		return []
	var types := []
	for i in rng.randi_range(int(def[0][0]), int(def[0][1])):
		types.append(pick(table, rng))
	return pack_types("corps", types)


# --- Ce qui se voit d'un meuble ouvert ---

## Les pièces à dessiner pour montrer un meuble ouvert, du côté de celui qui le fouille :
## [{size, xf (dans le monde), couleur}]. Une ou deux portes battantes et le fond sombre, un
## tiroir tiré, un couvercle levé, le hayon d'une voiture. "size" et "pos" : le volume du meuble
## (pos au centre) ; "depuis" : où se tient celui qui fouille. Rien pour ce qui n'a pas de porte.
static func open_view(g: String, size: Vector3, pos: Vector3, depuis: Vector3) -> Array:
	var sorte: String = OUVERTURES.get(g, "")
	if sorte == "":
		return []
	# La face tournée vers celui qui fouille ; le coffre d'une voiture est au bout le plus proche.
	var d := depuis - pos
	var en_x := absf(d.x) / maxf(size.x, 0.01) > absf(d.z) / maxf(size.z, 0.01)
	if sorte == "coffre":
		en_x = size.x >= size.z
	var n := Vector3(signf(d.x) if d.x != 0.0 else 1.0, 0, 0) if en_x else Vector3(0, 0, signf(d.z) if d.z != 0.0 else 1.0)
	var l := size.z if en_x else size.x      # largeur de la face
	var p := size.x if en_x else size.z      # profondeur
	var h := size.y
	var face := Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), pos + n * (p / 2.0))
	var sombre := Color(0.07, 0.06, 0.055)
	var clair := Color(0.86, 0.86, 0.84) if g == "frigo" else Color(0.72, 0.7, 0.64)
	var out := []
	match sorte:
		"porte", "portes":
			out.append({"size": Vector3(l * 0.9, h * 0.86, 0.012), "xf": face * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.008)), "couleur": sombre})
			var battants := [-1.0] if sorte == "porte" else [-1.0, 1.0]
			var lb := l * (0.92 if sorte == "porte" else 0.45)
			for cote: float in battants:
				var gond := Vector3(cote * l * 0.46, 0, 0.01)
				var tourne := Basis(Vector3.UP, cote * deg_to_rad(105.0))
				out.append({"size": Vector3(lb, h * 0.86, 0.025), "xf": face * Transform3D(tourne, gond + tourne * Vector3(-cote * lb / 2.0, 0, 0)), "couleur": clair})
		"tiroir":
			out.append({"size": Vector3(l * 0.7, 0.14, 0.34), "xf": face * Transform3D(Basis.IDENTITY, Vector3(0, h * 0.25, 0.17)), "couleur": clair})
			out.append({"size": Vector3(l * 0.62, 0.012, 0.28), "xf": face * Transform3D(Basis.IDENTITY, Vector3(0, h * 0.25 + 0.066, 0.17)), "couleur": sombre})
		"couvercle":
			var leve := Basis(Vector3.RIGHT, deg_to_rad(-70.0))
			out.append({"size": Vector3(l, 0.03, p), "xf": face * Transform3D(leve, Vector3(0, h / 2.0, -p) + leve * Vector3(0, 0, p / 2.0)), "couleur": clair})
			out.append({"size": Vector3(l * 0.9, 0.012, p * 0.9), "xf": face * Transform3D(Basis.IDENTITY, Vector3(0, h / 2.0 + 0.008, -p / 2.0)), "couleur": sombre})
		"coffre":
			# Le hayon levé au bout de la voiture, et l'ouverture sombre dessous.
			var hayon := Basis(Vector3.RIGHT, deg_to_rad(-65.0))
			out.append({"size": Vector3(l * 0.82, 0.04, 0.95), "xf": face * Transform3D(hayon, Vector3(0, h * 0.2, -0.85) + hayon * Vector3(0, 0, 0.475)), "couleur": Color(0.3, 0.31, 0.33)})
			out.append({"size": Vector3(l * 0.74, h * 0.3, 0.012), "xf": face * Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0.01)), "couleur": sombre})
	return out


# --- Fouiller ---

## Distance (au sol) d'un point au volume d'un meuble.
static func distance(f: Dictionary, pos: Vector3) -> float:
	var size: Vector3 = f["size"]
	var c: Vector3 = f["pos"]
	var dx := maxf(0.0, absf(pos.x - c.x) - size.x / 2.0)
	var dz := maxf(0.0, absf(pos.z - c.z) - size.z / 2.0)
	return Vector2(dx, dz).length()


# --- Poser sur un meuble ---

## Les meubles qui ont un dessus où poser quelque chose : la table d'abord, et tout ce qui est
## à hauteur de main. Ce qu'on y pose reste à vue, se reprend d'un geste, suit le meuble poussé.
const PLATEAUX := ["table", "comptoir", "bureau", "etabli", "pupitre", "chevet", "placard", "caisse", "cuisiniere"]
const PLATEAU_HAUT := 1.1     # plus haut, on ne pose plus rien à la main
const POSE_PAS := 0.1         # pas de la recherche d'une place libre (m)
const POSE_JEU := 0.01        # deux objets posés ne se touchent pas tout à fait

static func has_top(f: Dictionary) -> bool:
	if f.is_empty() or f.get("casse", false):
		return false
	return PLATEAUX.has(str(f.get("type", ""))) and (f["size"] as Vector3).y <= PLATEAU_HAUT


## Vrai si un objet dont le centre est à "pos" repose sur ce meuble.
static func on_top(f: Dictionary, pos: Vector3) -> bool:
	var size: Vector3 = f["size"]
	var c: Vector3 = f["pos"]
	var haut := c.y + size.y / 2.0
	return absf(pos.x - c.x) <= size.x / 2.0 and absf(pos.z - c.z) <= size.z / 2.0 and pos.y >= haut - 0.03 and pos.y < haut + 0.6


## Où poser sur ce meuble un objet de cette taille, au plus près de l'endroit visé :
## {pos} (le centre de l'objet posé) ou {refus}. "poses" : ce qui s'y trouve déjà, [[taille, centre]].
## L'objet ne dépasse pas du plateau et ne chevauche rien ; s'il n'y a pas la place là où l'on
## vise, il va à la place libre la plus proche.
static func rest_on(f: Dictionary, vise: Vector3, taille: Vector3, poses: Array) -> Dictionary:
	var size: Vector3 = f["size"]
	var c: Vector3 = f["pos"]
	var jx := (size.x - taille.x) / 2.0
	var jz := (size.z - taille.z) / 2.0
	if jx < 0.0 or jz < 0.0:
		return {"refus": "Ça ne tient pas dessus."}
	var haut := c.y + size.y / 2.0 + taille.y / 2.0
	var voulu := Vector2(clampf(vise.x, c.x - jx, c.x + jx), clampf(vise.z, c.z - jz, c.z + jz))
	# La place visée d'abord, puis une trame régulière sur tout le plateau.
	var places: Array[Vector2] = [voulu]
	for i in int(floor(2.0 * jx / POSE_PAS)) + 2:
		for j in int(floor(2.0 * jz / POSE_PAS)) + 2:
			places.append(Vector2(minf(c.x - jx + i * POSE_PAS, c.x + jx), minf(c.z - jz + j * POSE_PAS, c.z + jz)))
	var meilleur := Vector2.ZERO
	var d_meilleur := INF
	for p: Vector2 in places:
		var d := p.distance_squared_to(voulu)
		if d >= d_meilleur:
			continue
		var libre := true
		for o: Array in poses:
			var ot: Vector3 = o[0]
			var op: Vector3 = o[1]
			if absf(op.x - p.x) < (ot.x + taille.x) / 2.0 + POSE_JEU and absf(op.z - p.y) < (ot.z + taille.z) / 2.0 + POSE_JEU:
				libre = false
				break
		if libre:
			meilleur = p
			d_meilleur = d
	if d_meilleur == INF:
		return {"refus": "Il n'y a plus de place dessus."}
	return {"pos": Vector3(meilleur.x, haut, meilleur.y)}


## Ce qu'on lit en visant un meuble où l'on peut poser ce qu'on tient.
static func top_prompt(f: Dictionary, en_main: bool) -> String:
	return "[F] Poser dessus" if en_main and has_top(f) else ""


## Vrai si on fouille à tâtons : il fait nuit, rien n'éclaire la pièce, ni lampe ni feu.
static func is_dark(jour: float, courant: bool, lampe: bool, feu: bool) -> bool:
	return jour < 0.3 and not courant and not lampe and not feu


## Secondes pour découvrir un objet de plus. "adresse" : facteur du personnage (Fouineur : 0,6).
static func search_delay(sombre: bool, adresse := 1.0) -> float:
	return PAR_OBJET * (DANS_LE_NOIR if sombre else 1.0) * adresse


## Temps total pour tout voir d'un meuble qui contient "n" objets.
static func search_time(n: int, sombre: bool, adresse := 1.0) -> float:
	return OUVERTURE + float(n) * search_delay(sombre, adresse)


# --- Le froid ---

## Fait passer "dt" secondes de jeu sur ce que contient un meuble froid. Avec du courant, la
## date où chaque chose se gâte recule : au frigo elle tient six fois plus longtemps, au
## congélateur quarante. Sans courant, porte fermée, tout tourne un peu plus vite qu'à l'air.
static func preserve(g: String, contenu: Array, dt: float, courant: bool) -> void:
	var comps := pockets(g)
	for e: Dictionary in contenu:
		var etat: Dictionary = e.get("etat", {})
		var poche := int(e.get("poche", 0))
		if not etat.has("frais") or poche < 0 or poche >= comps.size() or not comps[poche].has("froid"):
			continue
		if courant:
			etat["frais"] = float(etat["frais"]) + dt * (1.0 - 1.0 / float(comps[poche]["froid"]))
		else:
			etat["frais"] = float(etat["frais"]) - dt * (CHAUD - 1.0)


# --- Bombes et pillards ---

## Ce qui reste d'un meuble quand le bâtiment s'effondre.
static func wreck(contenu: Array, rng: RandomNumberGenerator) -> Array:
	var reste := []
	for e: Dictionary in contenu:
		if rng.randf() >= DETRUIT or e.get("type", "") in ["echantillon", "reactif", "notes", "centrifugeuse", "remede"]:
			reste.append(e)
	return reste
