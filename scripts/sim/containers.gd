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
const FRAIS := ["viande", "pomme", "soda", "eau", "pain", "antibiotiques"]
const LINGE := ["pull", "bonnet", "veste", "impermeable", "tissu", "lunettes", "banane", "sac_ecole", "sac_sport", "sac_rando", "sac_militaire",
	"blouson_cuir", "jean_epais", "gants", "bottes", "casque"]
const CHEVET := ["livre", "montre", "lampe", "piles", "bandage", "desinfectant", "thermometre", "antibiotiques", "lunettes",
	"telephone", "allumettes", "briquet", "fil", "antidouleur"]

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
}


## Genre d'un meuble du plan (voir Layout.furniture) s'il s'ouvre, "" sinon.
static func genre(f: Dictionary) -> String:
	var g: String = f.get("var", f.get("type", ""))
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


# --- Fouiller ---

## Distance (au sol) d'un point au volume d'un meuble.
static func distance(f: Dictionary, pos: Vector3) -> float:
	var size: Vector3 = f["size"]
	var c: Vector3 = f["pos"]
	var dx := maxf(0.0, absf(pos.x - c.x) - size.x / 2.0)
	var dz := maxf(0.0, absf(pos.z - c.z) - size.z / 2.0)
	return Vector2(dx, dz).length()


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
		if rng.randf() >= DETRUIT:
			reste.append(e)
	return reste
