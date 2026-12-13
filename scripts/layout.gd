extends RefCounted
## Plan du monde : une vallée traversée par une route (axe x). Au milieu, le lotissement des
## Tilleuls où la partie commence ; à l'est la station des eaux ; plus loin, quatre villes.
## Le décor est le même chez tous les joueurs ; le butin de départ n'est tiré qu'une fois,
## par l'hôte, à la création du monde.

const Items := preload("res://scripts/items.gd")

const HOUSE_W := 8.0
const HOUSE_D := 8.0
const HOUSE_H := 3.0
const WALL := 0.2
const DOOR_W := 1.2
const DOOR_H := 2.1

const PLAYER_HOME := 4   # la maison des joueurs : celle du milieu, côté sud
const ZONE_DEPTH := 34.0 # demi-profondeur d'une zone, de part et d'autre de la route

## Les lieux. "maisons" : décalages en x des maisons (une au nord, une au sud à chaque fois) ;
## "arriere" : pareil pour la seconde rangée, derrière ;
## "cle" : grand bâtiment côté nord ; "magasin" : décalage en x de l'épicerie, côté sud.
const ZONES := [
	{"id": "tilleuls", "nom": "Les Tilleuls", "cx": 0.0, "demi": 60.0, "maisons": [-12.0, 0.0, 12.0], "cle": "", "magasin": 30.0},
	{"id": "station", "nom": "La station des eaux", "cx": 170.0, "demi": 36.0, "maisons": [], "cle": "station"},
	{"id": "bremont", "nom": "Brémont", "cx": -520.0, "demi": 60.0, "maisons": [-52.0, -40.0, -28.0, -16.0, 16.0, 28.0, 40.0, 52.0], "arriere": [-46.0, -34.0, -22.0, 22.0, 34.0, 46.0], "cle": "usine", "magasin": 0.0},
	{"id": "sarcy", "nom": "Sarcy", "cx": -1040.0, "demi": 60.0, "maisons": [-52.0, -40.0, -28.0, -16.0, 16.0, 28.0, 40.0, 52.0], "arriere": [-46.0, -34.0, -22.0, 22.0, 34.0, 46.0], "cle": "hopital", "magasin": 0.0},
	{"id": "aurele", "nom": "Saint-Aurèle", "cx": 520.0, "demi": 60.0, "maisons": [-52.0, -40.0, -28.0, -16.0, 16.0, 28.0, 40.0, 52.0], "arriere": [-46.0, -34.0, -22.0, 22.0, 34.0, 46.0], "cle": "universite", "magasin": 0.0},
	{"id": "valdor", "nom": "Valdor", "cx": 1040.0, "demi": 60.0, "maisons": [-52.0, -40.0, -28.0, -16.0, 16.0, 28.0, 40.0, 52.0], "arriere": [-46.0, -34.0, -22.0, 22.0, 34.0, 46.0], "cle": "caserne", "magasin": 0.0},
]
const WORLD_X := 1110.0   # demi-longueur du monde

const NOMS_BATIMENTS := {"maison": "Maison", "magasin": "Épicerie", "station": "Station des eaux", "usine": "Usine Novalys",
	"hopital": "Hôpital de Sarcy", "universite": "Université", "caserne": "Caserne"}

## Ce qu'on trouve, selon le lieu. Chaque entrée : [type, poids].
const BUTIN := {
	"maison": [["conserve", 5], ["eau", 4], ["pain", 3], ["pomme", 3], ["barre", 2], ["riz", 2], ["soda", 2], ["bandage", 2],
		["allumettes", 2], ["briquet", 1], ["couteau", 2], ["ouvre_boite", 2], ["livre", 4], ["piles", 2], ["lampe", 1],
		["tissu", 2], ["pull", 2], ["bonnet", 1], ["casserole", 2], ["bouteille", 1], ["marteau", 1], ["clous", 1],
		["planche", 2], ["ruban", 1], ["corde", 1], ["alcool", 1], ["desinfectant", 1], ["fil", 1], ["radio", 1],
		["montre", 1], ["seau", 1], ["bache", 1], ["thermometre", 1], ["viande", 1], ["croquettes", 1], ["impermeable", 1]],
	"magasin": [["conserve", 6], ["eau", 6], ["pain", 3], ["pomme", 3], ["barre", 4], ["riz", 3], ["soda", 4], ["allumettes", 2],
		["briquet", 2], ["piles", 3], ["ruban", 2], ["corde", 1], ["alcool", 2], ["ouvre_boite", 2], ["croquettes", 2],
		["bandage", 2], ["desinfectant", 1], ["couteau", 1], ["lampe", 1], ["bache", 1], ["seau", 1], ["viande", 2], ["livre", 1]],
	"hopital": [["bandage", 6], ["desinfectant", 5], ["antibiotiques", 4], ["thermometre", 2], ["fil", 3], ["eau", 2], ["alcool", 1], ["livre", 1]],
	"usine": [["marteau", 2], ["scie", 2], ["clous", 3], ["planche", 4], ["corde", 2], ["ruban", 3], ["bache", 2], ["seau", 2], ["hache", 1], ["alcool", 1]],
	"universite": [["livre", 8], ["eau", 2], ["barre", 2], ["piles", 1], ["lampe", 1], ["soda", 2], ["telephone", 1]],
	"caserne": [["conserve", 5], ["eau", 4], ["bandage", 3], ["hache", 1], ["couteau", 2], ["essence", 2], ["radio", 1], ["piles", 2], ["corde", 2], ["lampe", 2], ["veste", 1], ["antibiotiques", 1]],
	"station": [["planche", 2], ["ruban", 1], ["seau", 1], ["bouteille", 2]],
}
## Ce qui s'y trouve à coup sûr.
const BUTIN_SUR := {"hopital": ["echantillon"], "usine": ["reactif"], "universite": ["notes"], "caserne": ["centrifugeuse", "essence"]}

static var _buildings: Array = []
static var _doors: Array = []
static var _furniture: Dictionary = {}


# --- Le lotissement d'origine (l'habillage s'appuie dessus) ---

static func house_centers() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for cz: float in [10.0, -10.0]:
		for cx: float in [-12.0, 0.0, 12.0]:
			out.append(Vector3(cx, 0, cz))
	return out


## Direction de la rue vue depuis le centre de la maison (+1 ou -1 sur l'axe z).
static func street_dir(c: Vector3) -> float:
	return -signf(c.z)


static func table_pos(c: Vector3) -> Vector3:
	return Vector3(c.x - 2.0, 0.4, c.z - street_dir(c) * 2.0)


static func shelf_pos(c: Vector3) -> Vector3:
	return Vector3(c.x + 1.5, 0.9, c.z - street_dir(c) * 3.6)


## Là où un joueur commence la partie : chez lui, dans la maison PLAYER_HOME.
static func player_spawn(id: int) -> Vector3:
	var c := house_centers()[PLAYER_HOME]
	var dir := street_dir(c)
	return Vector3(c.x - 1.5 + float(id % 4), 0.2, c.z + dir * (0.6 + 1.1 * float((id / 4) % 2)))


## Là où arrive un nouveau survivant après une mort : au bout de la rue, d'un côté ou de l'autre.
static func newcomer_spawn(n: int) -> Vector3:
	return Vector3(-52.0 if n % 2 == 0 else 52.0, 0.2, -1.5 + float(n % 3) * 1.5)


# --- Zones ---

## Zones habitées : {id, nom, cx, demi, rect…}. "rect" est en (x, z).
static func zones() -> Array:
	var out := []
	for z: Dictionary in ZONES:
		var zone := z.duplicate()
		zone["rect"] = Rect2(float(z["cx"]) - float(z["demi"]), -ZONE_DEPTH, float(z["demi"]) * 2.0, ZONE_DEPTH * 2.0)
		out.append(zone)
	return out


## La zone qui contient ce point, ou {} (en rase campagne, sur la route).
static func zone_at(pos: Vector3) -> Dictionary:
	if absf(pos.z) > ZONE_DEPTH:
		return {}
	for z: Dictionary in ZONES:
		if absf(pos.x - float(z["cx"])) <= float(z["demi"]):
			return z
	return {}


# --- Bâtiments ---

## Tous les bâtiments : {id, zone, kind, c, w, d, h, dir}. "dir" : côté de la porte sur l'axe z.
static func buildings() -> Array:
	if not _buildings.is_empty():
		return _buildings
	var out := []
	# Les six maisons du lotissement gardent leurs numéros 0 à 5.
	for c in house_centers():
		out.append(_building(out.size(), "tilleuls", "maison", c, HOUSE_W, HOUSE_D))
	for z: Dictionary in ZONES:
		var cx: float = z["cx"]
		if z["id"] != "tilleuls":
			for cz: float in [10.0, -10.0]:
				for dx: float in z["maisons"]:
					out.append(_building(out.size(), z["id"], "maison", Vector3(cx + dx, 0, cz), HOUSE_W, HOUSE_D))
			# Une seconde rangée derrière la première : c'est ce qui fait une ville d'un hameau.
			for cz: float in [26.0, -26.0]:
				for dx: float in z.get("arriere", []):
					out.append(_building(out.size(), z["id"], "maison", Vector3(cx + dx, 0, cz), HOUSE_W, HOUSE_D))
		if z["cle"] != "":
			out.append(_building(out.size(), z["id"], z["cle"], Vector3(cx, 0, 13.0), 18.0, 12.0))
		if z.has("magasin"):
			out.append(_building(out.size(), z["id"], "magasin", Vector3(cx + float(z["magasin"]), 0, -11.0), 10.0, 8.0))
	_buildings = out
	return out


static func _building(id: int, zone: String, kind: String, c: Vector3, w: float, d: float) -> Dictionary:
	return {"id": id, "zone": zone, "kind": kind, "c": c, "w": w, "d": d, "h": HOUSE_H, "dir": street_dir(c)}


static func building(id: int) -> Dictionary:
	var all := buildings()
	if id >= 0 and id < all.size():
		return all[id]
	return {}


static func building_name(b: Dictionary) -> String:
	return NOMS_BATIMENTS.get(b.get("kind", ""), "Bâtiment")


## Le bâtiment d'un certain genre le plus proche, ou {}.
static func nearest_building(kind: String, pos: Vector3) -> Dictionary:
	var best := {}
	var dmin := INF
	for b: Dictionary in buildings():
		if b["kind"] != kind:
			continue
		var d := (b["c"] as Vector3).distance_squared_to(pos)
		if d < dmin:
			dmin = d
			best = b
	return best


## Meubles d'un bâtiment : [{type, size, pos}] (pos = centre du volume).
## Types : table, etagere, lit, evier, comptoir, cuve, generateur.
static func furniture(b: Dictionary) -> Array:
	var id := int(b["id"])
	if _furniture.has(id):
		return _furniture[id]
	var c: Vector3 = b["c"]
	var dir: float = b["dir"]
	var w: float = b["w"]
	var d: float = b["d"]
	var fond := c.z - dir * (d / 2.0 - 0.4)   # contre le mur du fond
	var out := []
	match b["kind"]:
		"maison":
			out.append({"type": "table", "size": Vector3(1.6, 0.8, 0.8), "pos": table_pos(c)})
			out.append({"type": "etagere", "size": Vector3(2.0, 1.8, 0.4), "pos": shelf_pos(c)})
			out.append({"type": "lit", "size": Vector3(0.9, 0.5, 2.0), "pos": Vector3(c.x + 3.3, 0.25, c.z - dir * 1.0)})
			out.append({"type": "evier", "size": Vector3(1.0, 0.9, 0.6), "pos": Vector3(c.x - 3.0, 0.45, c.z - dir * 3.5)})
		"magasin":
			out.append({"type": "comptoir", "size": Vector3(2.4, 1.0, 0.7), "pos": Vector3(c.x - 2.5, 0.5, c.z + dir * 1.5)})
			for k in 3:
				out.append({"type": "etagere", "size": Vector3(2.0, 1.4, 0.4), "pos": Vector3(c.x - 3.0 + 3.0 * k, 0.7, fond)})
		"hopital":
			for k in 3:
				out.append({"type": "lit", "size": Vector3(0.9, 0.5, 2.0), "pos": Vector3(c.x - 6.0 + 2.5 * k, 0.25, c.z - dir * 3.0)})
			out.append({"type": "etagere", "size": Vector3(2.0, 1.8, 0.4), "pos": Vector3(c.x + 4.0, 0.9, fond)})
			out.append({"type": "etagere", "size": Vector3(2.0, 1.8, 0.4), "pos": Vector3(c.x + 6.5, 0.9, fond)})
			out.append({"type": "evier", "size": Vector3(1.0, 0.9, 0.6), "pos": Vector3(c.x + 7.5, 0.45, c.z + dir * 2.0)})
			out.append({"type": "table", "size": Vector3(1.6, 0.8, 0.8), "pos": Vector3(c.x + 2.5, 0.4, c.z)})   # à l'écart des places de standing_spot
		"usine":
			for k in 3:
				out.append({"type": "etagere", "size": Vector3(2.0, 1.8, 0.4), "pos": Vector3(c.x - 6.0 + 4.0 * k, 0.9, fond)})
			out.append({"type": "table", "size": Vector3(2.4, 0.8, 1.0), "pos": Vector3(c.x - 3.0, 0.4, c.z)})
			out.append({"type": "table", "size": Vector3(2.4, 0.8, 1.0), "pos": Vector3(c.x + 4.0, 0.4, c.z)})
		"universite":
			for k in 3:
				out.append({"type": "etagere", "size": Vector3(2.0, 1.8, 0.4), "pos": Vector3(c.x - 6.0 + 3.0 * k, 0.9, fond)})
			out.append({"type": "table", "size": Vector3(1.6, 0.8, 0.8), "pos": Vector3(c.x - 4.0, 0.4, c.z)})
			out.append({"type": "table", "size": Vector3(1.6, 0.8, 0.8), "pos": Vector3(c.x + 4.5, 0.4, c.z)})
		"caserne":
			out.append({"type": "etagere", "size": Vector3(2.0, 1.8, 0.4), "pos": Vector3(c.x - 6.0, 0.9, fond)})
			out.append({"type": "etagere", "size": Vector3(2.0, 1.8, 0.4), "pos": Vector3(c.x - 3.0, 0.9, fond)})
			out.append({"type": "lit", "size": Vector3(0.9, 0.5, 2.0), "pos": Vector3(c.x + 5.0, 0.25, c.z - dir * 3.0)})
			out.append({"type": "lit", "size": Vector3(0.9, 0.5, 2.0), "pos": Vector3(c.x + 7.0, 0.25, c.z - dir * 3.0)})
			out.append({"type": "table", "size": Vector3(1.6, 0.8, 0.8), "pos": Vector3(c.x - 3.0, 0.4, c.z)})   # pas au milieu : c'est là qu'on se tient (standing_spot)
		"station":
			out.append({"type": "cuve", "size": Vector3(3.0, 1.2, 3.0), "pos": Vector3(c.x - 5.0, 0.6, c.z - dir * 2.5)})
			out.append({"type": "generateur", "size": Vector3(1.2, 0.9, 0.7), "pos": Vector3(c.x + 6.0, 0.45, fond + dir * 0.05)})   # 5 cm en avant : il entrait dans le mur du fond
			out.append({"type": "table", "size": Vector3(2.0, 0.8, 0.9), "pos": Vector3(c.x + 2.6, 0.4, c.z)})   # à l'écart des places de standing_spot
			out.append({"type": "etagere", "size": Vector3(2.0, 1.8, 0.4), "pos": Vector3(c.x + 1.0, 0.9, fond)})
	_furniture[id] = out
	return out


## Volumes qu'on ne traverse pas pour un bâtiment : [taille, centre]. La porte reste un trou.
static func building_boxes(b: Dictionary) -> Array:
	var c: Vector3 = b["c"]
	var dir: float = b["dir"]
	var w: float = b["w"]
	var d: float = b["d"]
	var h: float = b["h"]
	var t := WALL
	var front_z := c.z + dir * d / 2.0
	var seg_w := (w - DOOR_W) / 2.0
	var seg_x := DOOR_W / 2.0 + seg_w / 2.0
	var out := [
		[Vector3(w, h, t), Vector3(c.x, h / 2.0, c.z - dir * d / 2.0)],
		[Vector3(t, h, d), Vector3(c.x - w / 2.0, h / 2.0, c.z)],
		[Vector3(t, h, d), Vector3(c.x + w / 2.0, h / 2.0, c.z)],
		[Vector3(seg_w, h, t), Vector3(c.x - seg_x, h / 2.0, front_z)],
		[Vector3(seg_w, h, t), Vector3(c.x + seg_x, h / 2.0, front_z)],
		[Vector3(DOOR_W, h - DOOR_H, t), Vector3(c.x, (h + DOOR_H) / 2.0, front_z)],
		[Vector3(w + 0.6, 0.2, d + 0.6), Vector3(c.x, h + 0.1, c.z)],
	]
	for f: Dictionary in furniture(b):
		out.append([f["size"], f["pos"]])
	return out


## Portes : {id, building, pos (au sol, au milieu de l'ouverture), dir}. Une par bâtiment, même numéro.
static func doors() -> Array:
	if not _doors.is_empty():
		return _doors
	var out := []
	for b: Dictionary in buildings():
		var c: Vector3 = b["c"]
		var dir: float = b["dir"]
		out.append({"id": int(b["id"]), "building": int(b["id"]), "dir": dir,
			"pos": Vector3(c.x, 0.0, c.z + dir * float(b["d"]) / 2.0)})
	_doors = out
	return out


## Vrai si le point (au sol) est à l'intérieur du bâtiment.
static func inside(b: Dictionary, pos: Vector3, marge := 0.0) -> bool:
	var c: Vector3 = b["c"]
	return absf(pos.x - c.x) < float(b["w"]) / 2.0 + marge and absf(pos.z - c.z) < float(b["d"]) / 2.0 + marge


## Bâtiment qui contient ce point, ou {}.
static func building_at(pos: Vector3) -> Dictionary:
	if absf(pos.z) > ZONE_DEPTH:
		return {}
	for b: Dictionary in buildings():
		if inside(b, pos):
			return b
	return {}


## Un endroit libre où se tenir dans un bâtiment (n = 0, 1, 2… pour ne pas s'empiler).
static func standing_spot(b: Dictionary, n: int) -> Vector3:
	var c: Vector3 = b["c"]
	var dir: float = b["dir"]
	return Vector3(c.x - 0.8 + float(n % 3) * 0.9, 0.0, c.z + dir * (0.4 + 1.0 * float((n / 3) % 2)))


## Juste devant la porte, côté rue.
static func doorstep(b: Dictionary, distance := 1.2) -> Vector3:
	var c: Vector3 = b["c"]
	var dir: float = b["dir"]
	return Vector3(c.x, 0.0, c.z + dir * (float(b["d"]) / 2.0 + distance))


# --- Butin ---

## Endroits où un objet peut être posé dans un bâtiment : dessus des meubles, puis le sol.
static func loot_spots(b: Dictionary) -> Array:
	var out := []
	for f: Dictionary in furniture(b):
		var size: Vector3 = f["size"]
		var pos: Vector3 = f["pos"]
		var haut := pos.y + size.y / 2.0
		match f["type"]:
			"table", "comptoir":
				out.append(Vector3(pos.x - size.x * 0.25, haut, pos.z))
				out.append(Vector3(pos.x + size.x * 0.25, haut, pos.z))
			"etagere":
				out.append(Vector3(pos.x - 0.6, haut, pos.z))
				out.append(Vector3(pos.x, haut, pos.z))
				out.append(Vector3(pos.x + 0.6, haut, pos.z))
	var c: Vector3 = b["c"]
	var dir: float = b["dir"]
	out.append(Vector3(c.x + float(b["w"]) / 2.0 - 1.0, 0.0, c.z + dir * 2.5))
	out.append(Vector3(c.x - float(b["w"]) / 2.0 + 1.0, 0.0, c.z + dir * 2.5))
	return out


## Butin présent à la création du monde : [{type, pos}] (+ "vente" dans une épicerie, "livre").
## La maison des joueurs contient de quoi tenir une journée, pas plus.
static func initial_items(graine := 0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = graine * 31 + 7
	var out := []
	for b: Dictionary in buildings():
		var kind: String = b["kind"]
		var spots := loot_spots(b)
		var types: Array = []
		if int(b["id"]) == PLAYER_HOME:
			types = ["conserve", "eau", "pain", "couteau", "casserole", "allumettes", "livre", "pomme"]
			# Huit objets pour sept endroits : sans cela la pomme n'était jamais posée.
			# Elle va au milieu de la table.
			var table := table_pos(b["c"])
			spots.append(Vector3(table.x, table.y * 2.0, table.z))
		else:
			types = (BUTIN_SUR.get(kind, []) as Array).duplicate()
			var combien := spots.size() if kind != "maison" else rng.randi_range(4, spots.size())
			while types.size() < combien:
				types.append(_pick(BUTIN[kind], rng))
		for i in mini(types.size(), spots.size()):
			var def := {"type": types[i], "pos": _resting(types[i], spots[i])}
			if kind == "magasin":
				def["vente"] = true
			out.append(def)
	# La batte : par terre, juste à droite en entrant dans la maison en face de celle des joueurs.
	out.append({"type": "batte", "pos": _resting("batte", Vector3(1.3, 0.0, 6.7))})
	# Le carnet du Dr Aubrac : une photocopie traîne chez un voisin, une autre à l'hôpital.
	out.append({"type": "livre", "livre": "aubrac", "pos": _resting("livre", Vector3(-12.0, 0.0, 8.0))})
	# Une carte routière chez les joueurs, comme dans toutes les maisons.
	var chez_soi := building(PLAYER_HOME)
	out.append({"type": "livre", "livre": "carte", "pos": _resting("livre", standing_spot(chez_soi, 5) + Vector3(1.6, 0.0, 0.0))})
	var hopital := nearest_building("hopital", Vector3(-1040, 0, 0))
	if not hopital.is_empty():
		out.append({"type": "livre", "livre": "aubrac", "pos": _resting("livre", (hopital["c"] as Vector3) + Vector3(0, 0, -2.0))})
	return out


static func _pick(table: Array, rng: RandomNumberGenerator) -> String:
	var total := 0
	for e: Array in table:
		total += int(e[1])
	var tirage := rng.randi() % total
	for e: Array in table:
		tirage -= int(e[1])
		if tirage < 0:
			return e[0]
	return table[0][0]


## Position du centre d'un objet posé sur une surface.
static func _resting(type: String, surface: Vector3) -> Vector3:
	var size: Vector3 = Items.TYPES[type]["taille"]
	return surface + Vector3(0, size.y / 2.0, 0)
