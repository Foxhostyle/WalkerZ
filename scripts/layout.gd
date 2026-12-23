extends RefCounted
## Plan du monde : une vallée traversée par une route (axe x). Au milieu, le lotissement des
## Tilleuls où la partie commence ; à l'est la station des eaux ; plus loin, quatre villes.
## Le décor est le même chez tous les joueurs ; le butin de départ n'est tiré qu'une fois,
## par l'hôte, à la création du monde.

const Items := preload("res://scripts/items.gd")
const Towns := preload("res://scripts/towns.gd")
const Containers := preload("res://scripts/sim/containers.gd")

const HOUSE_W := 8.0
const HOUSE_D := 8.0
const HOUSE_H := 3.0
const WALL := 0.2
const DOOR_W := 1.2
const DOOR_H := 2.1

const PLAYER_HOME := 4   # la maison des joueurs : celle du milieu, côté sud
const ZONE_DEPTH := 34.0 # demi-profondeur d'une zone, de part et d'autre de la route (les villes : "prof")

## Les lieux. "maisons" : décalages en x des maisons (une au nord, une au sud à chaque fois) ;
## "cle" : grand bâtiment ; "magasin" : décalage en x de l'épicerie, côté sud ;
## "prof" : demi-profondeur de la zone si ce n'est pas ZONE_DEPTH.
## Les quatre villes ont un vrai plan (rues, îlots, bâtiments à plusieurs pièces) : scripts/towns.gd.
const ZONES := [
	{"id": "tilleuls", "nom": "Les Tilleuls", "cx": 0.0, "demi": 60.0, "maisons": [-12.0, 0.0, 12.0], "cle": "", "magasin": 30.0},
	{"id": "station", "nom": "La station des eaux", "cx": 170.0, "demi": 36.0, "maisons": [], "cle": "station"},
	{"id": "bremont", "nom": "Brémont", "cx": -520.0, "demi": 70.0, "prof": 46.0, "maisons": [], "cle": "usine"},
	{"id": "sarcy", "nom": "Sarcy", "cx": -1040.0, "demi": 70.0, "prof": 46.0, "maisons": [], "cle": "hopital"},
	{"id": "aurele", "nom": "Saint-Aurèle", "cx": 520.0, "demi": 70.0, "prof": 46.0, "maisons": [], "cle": "universite"},
	{"id": "valdor", "nom": "Valdor", "cx": 1040.0, "demi": 70.0, "prof": 46.0, "maisons": [], "cle": "caserne"},
]
const WORLD_X := 1110.0   # demi-longueur du monde

const NOMS_BATIMENTS := {"maison": "Maison", "magasin": "Épicerie", "station": "Station des eaux", "usine": "Usine Novalys",
	"hopital": "Hôpital de Sarcy", "universite": "Université", "caserne": "Caserne",
	"immeuble": "Immeuble", "superette": "Supérette", "pharmacie": "Pharmacie", "quincaillerie": "Quincaillerie",
	"garage": "Station-service", "ecole": "École", "bar": "Bar-restaurant", "police": "Poste de police", "mairie": "Mairie",
	"entrepot": "Entrepôt"}
## Les bâtiments du remède : les bombes les épargnent.
const BATIMENTS_CLES := ["station", "usine", "hopital", "universite", "caserne"]

## Ce qu'on trouve, selon le lieu. Chaque entrée : [type, poids].
const BUTIN := {
	"maison": [["conserve", 5], ["eau", 4], ["pain", 3], ["pomme", 3], ["barre", 2], ["riz", 2], ["soda", 2], ["bandage", 2],
		["allumettes", 2], ["briquet", 1], ["couteau", 2], ["ouvre_boite", 2], ["livre", 4], ["piles", 2], ["lampe", 1],
		["tissu", 2], ["pull", 2], ["bonnet", 1], ["casserole", 2], ["bouteille", 1], ["marteau", 1], ["clous", 1],
		["planche", 2], ["ruban", 1], ["corde", 1], ["alcool", 1], ["desinfectant", 1], ["fil", 1], ["radio", 1],
		["montre", 1], ["seau", 1], ["bache", 1], ["thermometre", 1], ["viande", 1], ["croquettes", 1], ["impermeable", 1],
		["sac_ecole", 2], ["sac_sport", 1], ["banane", 1], ["antidouleur", 2], ["gants", 1], ["jean_epais", 1], ["bottes", 1],
		["blouson_cuir", 1], ["sel", 2], ["savon", 2], ["bocal", 2], ["pomme_de_terre", 2], ["carotte", 1], ["haricots", 2],
		["graines_tomate", 1], ["pelle", 1], ["jerrican", 1]],
	"magasin": [["conserve", 6], ["eau", 6], ["pain", 3], ["pomme", 3], ["barre", 4], ["riz", 3], ["soda", 4], ["allumettes", 2],
		["briquet", 2], ["piles", 3], ["ruban", 2], ["corde", 1], ["alcool", 2], ["ouvre_boite", 2], ["croquettes", 2],
		["bandage", 2], ["desinfectant", 1], ["couteau", 1], ["lampe", 1], ["bache", 1], ["seau", 1], ["viande", 2], ["livre", 1],
		["sac_rando", 1], ["banane", 1], ["sel", 2], ["savon", 2], ["pomme_de_terre", 3], ["carotte", 2], ["chou", 1], ["tomate", 2],
		["haricots", 2], ["bocal", 1], ["graines_carotte", 1], ["graines_chou", 1]],
	"hopital": [["bandage", 6], ["desinfectant", 5], ["antibiotiques", 4], ["thermometre", 2], ["fil", 3], ["eau", 2], ["alcool", 1], ["livre", 1], ["antidouleur", 4], ["attelle", 1]],
	"usine": [["marteau", 2], ["scie", 2], ["clous", 3], ["planche", 4], ["corde", 2], ["ruban", 3], ["bache", 2], ["seau", 2], ["hache", 1], ["alcool", 1], ["sac_sport", 1], ["gants", 2], ["bottes", 1], ["casque", 2], ["fil_fer", 2], ["tuyau", 1], ["huile", 1], ["pelle", 1]],
	"universite": [["livre", 8], ["eau", 2], ["barre", 2], ["piles", 1], ["lampe", 1], ["soda", 2], ["telephone", 1], ["sac_ecole", 3]],
	"caserne": [["conserve", 5], ["eau", 4], ["bandage", 3], ["hache", 1], ["pied_de_biche", 1], ["couteau", 2], ["essence", 2], ["radio", 1], ["piles", 2], ["corde", 2], ["lampe", 2], ["veste", 1], ["antibiotiques", 1], ["sac_militaire", 2], ["casque", 2], ["bottes", 2], ["gants", 1], ["antidouleur", 1], ["jerrican", 2], ["huile", 1], ["sel", 1], ["pelle", 1]],
	"station": [["planche", 2], ["ruban", 1], ["seau", 1], ["bouteille", 2]],
	"immeuble": [["conserve", 4], ["eau", 4], ["pain", 2], ["barre", 3], ["riz", 2], ["soda", 3], ["livre", 4], ["piles", 2],
		["briquet", 2], ["allumettes", 1], ["couteau", 2], ["ouvre_boite", 2], ["casserole", 2], ["pull", 2], ["bonnet", 1],
		["telephone", 2], ["radio", 1], ["lampe", 1], ["bandage", 1], ["sac_ecole", 2], ["sac_sport", 1], ["tissu", 1]],
	"superette": [["conserve", 8], ["eau", 7], ["pain", 4], ["pomme", 4], ["barre", 4], ["riz", 4], ["soda", 5], ["viande", 3],
		["croquettes", 3], ["allumettes", 2], ["briquet", 2], ["piles", 3], ["ouvre_boite", 2], ["alcool", 3], ["casserole", 1],
		["bouteille", 1], ["bandage", 1], ["desinfectant", 1], ["couteau", 1], ["sac_sport", 1], ["tissu", 1], ["sel", 2], ["savon", 2],
		["pomme_de_terre", 3], ["carotte", 2], ["chou", 2], ["tomate", 2], ["haricots", 3], ["bocal", 2]],
	"pharmacie": [["bandage", 7], ["desinfectant", 6], ["antibiotiques", 3], ["thermometre", 3], ["fil", 2], ["alcool", 2],
		["eau", 2], ["barre", 1], ["lunettes", 1], ["livre", 1], ["antidouleur", 5], ["savon", 3]],
	"quincaillerie": [["marteau", 3], ["pied_de_biche", 1], ["scie", 3], ["clous", 5], ["planche", 4], ["corde", 3], ["ruban", 4], ["bache", 3],
		["seau", 3], ["hache", 2], ["lampe", 2], ["piles", 3], ["allumettes", 1], ["briquet", 1], ["couteau", 1], ["fil", 1], ["gants", 3], ["bottes", 1], ["casque", 1],
		["pelle", 3], ["graines_carotte", 2], ["graines_chou", 2], ["graines_tomate", 2], ["haricots", 1], ["fil_fer", 3], ["tuyau", 2],
		["huile", 2], ["bidon", 2], ["jerrican", 2], ["bocal", 2]],
	"garage": [["essence", 3], ["ruban", 3], ["corde", 2], ["marteau", 1], ["pied_de_biche", 1], ["lampe", 2], ["piles", 2], ["bache", 2], ["seau", 2],
		["soda", 3], ["barre", 3], ["eau", 2], ["briquet", 2], ["tissu", 2], ["bouteille", 1], ["gants", 2], ["casque", 1],
		["blouson_cuir", 1], ["huile", 3], ["tuyau", 3], ["bidon", 3], ["jerrican", 2], ["groupe", 1]],
	"ecole": [["livre", 7], ["barre", 3], ["pomme", 3], ["eau", 3], ["sac_ecole", 4], ["bandage", 1], ["ruban", 1], ["tissu", 1],
		["bonnet", 1], ["impermeable", 1], ["telephone", 1], ["desinfectant", 1]],
	"bar": [["alcool", 6], ["soda", 5], ["eau", 4], ["conserve", 3], ["pain", 3], ["viande", 2], ["allumettes", 2], ["briquet", 2], ["cigarettes", 3],
		["couteau", 2], ["casserole", 2], ["ouvre_boite", 2], ["bouteille", 2], ["riz", 1], ["radio", 1]],
	"police": [["lampe", 3], ["piles", 3], ["radio", 2], ["bandage", 3], ["telephone", 2], ["corde", 2], ["impermeable", 2],
		["veste", 1], ["eau", 3], ["conserve", 2], ["barre", 2], ["couteau", 1], ["desinfectant", 1], ["montre", 1], ["sac_sport", 1]],
	"mairie": [["livre", 5], ["telephone", 2], ["piles", 2], ["lampe", 1], ["eau", 3], ["radio", 1], ["montre", 1], ["soda", 1],
		["barre", 1], ["ruban", 1], ["bandage", 1], ["lunettes", 1]],
	"entrepot": [["conserve", 7], ["eau", 6], ["riz", 5], ["croquettes", 3], ["soda", 3], ["planche", 4], ["clous", 2],
		["bache", 3], ["corde", 3], ["ruban", 2], ["seau", 2], ["piles", 2], ["bouteille", 1], ["tissu", 2], ["sel", 2], ["haricots", 3],
		["pomme_de_terre", 3], ["jerrican", 2], ["bocal", 2]],
}
## Dans les logements des villes, ce qu'on trouve dépend de la pièce : la table de butin d'un
## meuble (clé "butin") passe avant celle du bâtiment.
const BUTIN_PIECES := {
	"cuisine": [["conserve", 6], ["eau", 4], ["pain", 3], ["pomme", 3], ["riz", 3], ["soda", 2], ["barre", 2], ["viande", 1],
		["croquettes", 1], ["couteau", 3], ["ouvre_boite", 3], ["casserole", 3], ["allumettes", 2], ["briquet", 1],
		["bouteille", 1], ["alcool", 1], ["sel", 2], ["bocal", 2], ["pomme_de_terre", 2], ["haricots", 2], ["carotte", 1], ["chou", 1],
		["tomate", 1]],
	"salon": [["livre", 6], ["radio", 1], ["piles", 2], ["lampe", 1], ["telephone", 1], ["montre", 1], ["allumettes", 1],
		["soda", 1], ["lunettes", 1], ["fil", 1], ["sac_ecole", 1], ["banane", 1]],
	"chambre": [["pull", 3], ["bonnet", 2], ["tissu", 2], ["impermeable", 1], ["veste", 1], ["livre", 2], ["bandage", 2],
		["desinfectant", 1], ["thermometre", 1], ["montre", 1], ["lampe", 1], ["piles", 1], ["sac_sport", 1], ["sac_ecole", 1], ["jean_epais", 2], ["blouson_cuir", 1], ["bottes", 1], ["antidouleur", 1], ["savon", 1]],
	"atelier": [["marteau", 2], ["clous", 3], ["planche", 3], ["scie", 1], ["ruban", 2], ["corde", 2], ["bache", 2], ["seau", 2],
		["hache", 1], ["lampe", 1], ["piles", 1], ["gants", 2], ["bottes", 1], ["casque", 1], ["pelle", 2], ["fil_fer", 2], ["tuyau", 1],
		["bidon", 1], ["huile", 1], ["graines_carotte", 1], ["graines_chou", 1], ["graines_tomate", 1], ["jerrican", 1]],
}
## Ce qui s'y trouve à coup sûr.
const BUTIN_SUR := {"hopital": ["echantillon"], "usine": ["reactif"], "universite": ["notes"], "caserne": ["centrifugeuse", "essence", "sac_militaire", "groupe"],
	"garage": ["essence", "huile"], "quincaillerie": ["groupe", "pelle"]}

## Ce sans quoi il n'y a pas de remède : un seul de chaque dans la vallée. Rien ne le détruit, et il n'est
## là qu'une fois l'épidémie annoncée (server.gd, _release_cure).
const REMEDE := ["echantillon", "reactif", "notes", "centrifugeuse", "remede"]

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
		var prof := zone_depth(z)
		zone["rect"] = Rect2(float(z["cx"]) - float(z["demi"]), -prof, float(z["demi"]) * 2.0, prof * 2.0)
		out.append(zone)
	return out


## Demi-profondeur d'une zone : les villes s'étendent plus loin de la route que les hameaux.
static func zone_depth(zone: Dictionary) -> float:
	return float(zone.get("prof", ZONE_DEPTH))


## La zone qui contient ce point, ou {} (en rase campagne, sur la route).
static func zone_at(pos: Vector3) -> Dictionary:
	for z: Dictionary in ZONES:
		if absf(pos.x - float(z["cx"])) <= float(z["demi"]):
			return z if absf(pos.z) <= zone_depth(z) else {}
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
		if Towns.est_ville(z["id"]):
			# Une ville : son plan vient de towns.gd (le grand bâtiment en fait partie).
			for t: Dictionary in Towns.batiments(z["id"], cx):
				var b := _building(out.size(), z["id"], t["kind"], t["c"], t["w"], t["d"])
				b.merge(t, true)
				out.append(b)
			continue
		if z["id"] != "tilleuls":
			for cz: float in [10.0, -10.0]:
				for dx: float in z["maisons"]:
					out.append(_building(out.size(), z["id"], "maison", Vector3(cx + dx, 0, cz), HOUSE_W, HOUSE_D))
		if z["cle"] != "":
			out.append(_building(out.size(), z["id"], z["cle"], Vector3(cx, 0, 13.0), 18.0, 12.0))
		if z.has("magasin"):
			out.append(_building(out.size(), z["id"], "magasin", Vector3(cx + float(z["magasin"]), 0, -11.0), 10.0, 8.0))
	_buildings = out
	return out


static func _building(id: int, zone: String, kind: String, c: Vector3, w: float, d: float) -> Dictionary:
	return {"id": id, "zone": zone, "kind": kind, "c": c, "w": w, "d": d, "h": HOUSE_H, "dir": street_dir(c), "px": 0.0}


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


## Le commerce le plus proche (épicerie, supérette, pharmacie, bar…), ou {}.
static func nearest_shop(pos: Vector3) -> Dictionary:
	var best := {}
	var dmin := INF
	for b: Dictionary in buildings():
		if not Towns.COMMERCES.has(b["kind"]):
			continue
		var d := (b["c"] as Vector3).distance_squared_to(pos)
		if d < dmin:
			dmin = d
			best = b
	return best


## Vrai si on y habite (maison, immeuble).
static func is_home(b: Dictionary) -> bool:
	return Towns.LOGEMENTS.has(b.get("kind", ""))


## Vrai si on y vend (épicerie, supérette, pharmacie, quincaillerie, station-service, bar).
static func is_shop(b: Dictionary) -> bool:
	return Towns.COMMERCES.has(b.get("kind", ""))


## Combien de personnes y vivent ou y travaillent : [au moins, au plus].
static func residents(b: Dictionary) -> Array:
	return Towns.habitants(b)


## Meubles d'un bâtiment : [{type, size, pos}] (pos = centre du volume).
## Types qui servent au jeu : table, etagere, lit, evier, comptoir, cuve, generateur ; les villes
## en ajoutent (frigo, placard, armoire, canape, bureau, rayon, etabli…), avec "var" pour le dessin.
## La plupart s'ouvrent et se fouillent : sim/containers.gd dit lesquels, et leurs compartiments.
static func furniture(b: Dictionary) -> Array:
	var id := int(b["id"])
	if _furniture.has(id):
		return _furniture[id]
	if b.has("plan"):
		_furniture[id] = Towns.meubles(b)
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
			# Le coin cuisine, contre le mur du fond : un placard bas et un frigo.
			out.append({"type": "placard", "size": Vector3(1.8, 0.9, 0.6), "pos": Vector3(c.x - 0.9, 0.45, c.z - dir * 3.6)})
			out.append({"type": "frigo", "size": Vector3(0.7, 1.8, 0.7), "pos": Vector3(c.x + 3.55, 0.9, c.z - dir * 3.55)})
			# La cuisinière, entre l'évier et le placard. Ajoutée en dernier : les numéros des autres meubles ne bougent pas.
			out.append({"type": "cuisiniere", "size": Vector3(0.6, 0.9, 0.6), "pos": Vector3(c.x - 2.15, 0.45, c.z - dir * 3.6), "apres": true, "tard": true})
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
## Dans l'ordre : le fond, les deux côtés, la façade de part et d'autre de la porte, le linteau,
## les cloisons (partitions(b) en dit le nombre), le toit, puis les meubles.
static func building_boxes(b: Dictionary) -> Array:
	var c: Vector3 = b["c"]
	var dir: float = b["dir"]
	var w: float = b["w"]
	var d: float = b["d"]
	var h: float = b["h"]
	var t := WALL
	var front_z := c.z + dir * d / 2.0
	var px: float = c.x + float(b.get("px", 0.0))    # milieu de la porte
	var gauche := px - DOOR_W / 2.0 - (c.x - w / 2.0)
	var droite := c.x + w / 2.0 - (px + DOOR_W / 2.0)
	var out := [
		[Vector3(w, h, t), Vector3(c.x, h / 2.0, c.z - dir * d / 2.0)],
		[Vector3(t, h, d), Vector3(c.x - w / 2.0, h / 2.0, c.z)],
		[Vector3(t, h, d), Vector3(c.x + w / 2.0, h / 2.0, c.z)],
		[Vector3(gauche, h, t), Vector3(c.x - w / 2.0 + gauche / 2.0, h / 2.0, front_z)],
		[Vector3(droite, h, t), Vector3(c.x + w / 2.0 - droite / 2.0, h / 2.0, front_z)],
		[Vector3(DOOR_W, h - DOOR_H, t), Vector3(px, (h + DOOR_H) / 2.0, front_z)],
	]
	out.append_array(partitions(b))
	out.append([Vector3(w + 0.6, 0.2, d + 0.6), Vector3(c.x, h + 0.1, c.z)])
	for f: Dictionary in furniture(b):
		out.append([f["size"], f["pos"]])
	return out


## Cloisons intérieures : [taille, centre]. On passe d'une pièce à l'autre par les trous laissés
## entre deux cloisons (pas de porte intérieure).
static func partitions(b: Dictionary) -> Array:
	return Towns.cloisons(b) if b.has("plan") else []


## Ce qui gêne le passage dans les rues d'une zone (clôtures, voitures, lampadaires, bancs…) :
## [taille, centre]. Rien pour une zone qui n'est pas une ville.
static func street_solids(zone_id: String) -> Array:
	if not Towns.est_ville(zone_id):
		return []
	return Towns.solides(zone_id, _zone_cx(zone_id), _zone_buildings(zone_id))


## Sols, clôtures et mobilier de rue d'une ville, pour le dessin (voir towns.gd, amenagement).
static func street_plan(zone_id: String) -> Dictionary:
	if not Towns.est_ville(zone_id):
		return {"sols": [], "clotures": [], "objets": []}
	return Towns.amenagement(zone_id, _zone_cx(zone_id), _zone_buildings(zone_id))


static func _zone_cx(zone_id: String) -> float:
	for z: Dictionary in ZONES:
		if z["id"] == zone_id:
			return z["cx"]
	return 0.0


static func _zone_buildings(zone_id: String) -> Array:
	return buildings().filter(func(b: Dictionary) -> bool: return b["zone"] == zone_id)


## Portes : {id, building, pos (au sol, au milieu de l'ouverture), dir}. Une par bâtiment, même numéro.
static func doors() -> Array:
	if not _doors.is_empty():
		return _doors
	var out := []
	for b: Dictionary in buildings():
		var c: Vector3 = b["c"]
		var dir: float = b["dir"]
		out.append({"id": int(b["id"]), "building": int(b["id"]), "dir": dir,
			"pos": Vector3(c.x + float(b.get("px", 0.0)), 0.0, c.z + dir * float(b["d"]) / 2.0)})
	_doors = out
	return out


## Vrai si le point (au sol) est à l'intérieur du bâtiment.
static func inside(b: Dictionary, pos: Vector3, marge := 0.0) -> bool:
	var c: Vector3 = b["c"]
	return absf(pos.x - c.x) < float(b["w"]) / 2.0 + marge and absf(pos.z - c.z) < float(b["d"]) / 2.0 + marge


## Bâtiment qui contient ce point, ou {}.
static func building_at(pos: Vector3) -> Dictionary:
	if absf(pos.z) > Towns.PROFONDEUR:
		return {}
	for b: Dictionary in buildings():
		if inside(b, pos):
			return b
	return {}


## Un endroit libre où se tenir dans un bâtiment (n = 0, 1, 2… pour ne pas s'empiler).
static func standing_spot(b: Dictionary, n: int) -> Vector3:
	if b.has("plan"):
		return Towns.tenir(b, n)
	var c: Vector3 = b["c"]
	var dir: float = b["dir"]
	return Vector3(c.x - 0.8 + float(n % 3) * 0.9, 0.0, c.z + dir * (0.4 + 1.0 * float((n / 3) % 2)))


## Juste devant la porte, côté rue.
static func doorstep(b: Dictionary, distance := 1.2) -> Vector3:
	var c: Vector3 = b["c"]
	var dir: float = b["dir"]
	return Vector3(c.x + float(b.get("px", 0.0)), 0.0, c.z + dir * (float(b["d"]) / 2.0 + distance))


# --- Butin ---

## Endroits où un objet peut être posé dans un bâtiment : dessus des meubles, puis le sol.
static func loot_spots(b: Dictionary) -> Array:
	var out := []
	for f: Dictionary in furniture(b):
		var size: Vector3 = f["size"]
		var pos: Vector3 = f["pos"]
		var haut := pos.y + size.y / 2.0
		# Le long du plus grand côté du meuble.
		var long := Vector3(1, 0, 0) if size.x >= size.z else Vector3(0, 0, 1)
		var l := maxf(size.x, size.z)
		match int(Towns.DESSUS.get(f.get("var", f["type"]), 0)):
			1:
				out.append(Vector3(pos.x, haut, pos.z))
			2:
				out.append(Vector3(pos.x, haut, pos.z) - long * (l * 0.25))
				out.append(Vector3(pos.x, haut, pos.z) + long * (l * 0.25))
			3:
				out.append(Vector3(pos.x, haut, pos.z) - long * (l * 0.3))
				out.append(Vector3(pos.x, haut, pos.z))
				out.append(Vector3(pos.x, haut, pos.z) + long * (l * 0.3))
	if b.has("plan"):
		out.append_array(Towns.sols(b))
		return out
	var c: Vector3 = b["c"]
	var dir: float = b["dir"]
	out.append(Vector3(c.x + float(b["w"]) / 2.0 - 1.0, 0.0, c.z + dir * 2.5))
	out.append(Vector3(c.x - float(b["w"]) / 2.0 + 1.0, 0.0, c.z + dir * 2.5))
	return out


## La table de butin de chaque endroit de loot_spots : celle de la pièce si le meuble en a une
## ("cuisine", "chambre"…), sinon celle du bâtiment.
static func loot_tables(b: Dictionary) -> Array:
	var out := []
	for f: Dictionary in furniture(b):
		var table: Array = BUTIN_PIECES[f["butin"]] if f.has("butin") else BUTIN[b["kind"]]
		for i in int(Towns.DESSUS.get(f.get("var", f["type"]), 0)):
			out.append(table)
	while out.size() < loot_spots(b).size():
		out.append(BUTIN[b["kind"]])
	return out


## Numéro d'un meuble dans le monde : celui du bâtiment et son rang dans Layout.furniture.
static func store_key(building_id: int, index: int) -> int:
	return building_id * 100 + index


## Le meuble qui porte ce numéro, qu'il s'ouvre ou non : {b, f}, ou {}. "f" est celui du plan,
## à sa place d'origine : un meuble poussé se demande à Net.furniture_now.
static func furniture_at(key: int) -> Dictionary:
	if key < 0 or key >= VEHICULES:
		return {}
	var b := building(key / 100)
	if b.is_empty():
		return {}
	var meubles := furniture(b)
	var i := key % 100
	if i >= meubles.size():
		return {}
	return {"b": b, "f": meubles[i]}


## Les voitures qu'on fouille portent un numéro à part, au-delà de ceux des meubles ; les corps
## (numéro du personnage + CORPS) n'existent que chez l'hôte, qui sait où ils gisent.
const VEHICULES := 1000000
const CORPS := 2000000

static var _vehicules: Dictionary = {}

## Voitures garées, épaves et ambulance : numéro (à partir de VEHICULES) -> {type (genre : voir
## sim/containers.gd), size, pos (centre du volume)}. Les deux épaves du lotissement d'abord,
## puis celles des rues des villes, dans l'ordre du plan.
static func vehicles() -> Dictionary:
	if not _vehicules.is_empty():
		return _vehicules
	var taille: Vector3 = Towns.OBJETS["voiture"]
	_vehicules[VEHICULES] = {"type": "epave", "size": taille, "pos": Vector3(-6, 0.7, 1.6), "yaw": PI / 2.0, "teinte": 0}
	_vehicules[VEHICULES + 1] = {"type": "epave", "size": taille, "pos": Vector3(7, 0.7, -1.6), "yaw": PI / 2.0, "teinte": 0}
	for zi in ZONES.size():
		var objets: Array = street_plan(ZONES[zi]["id"])["objets"]
		for oi in objets.size():
			var o: Dictionary = objets[oi]
			if o["t"] != "voiture":
				continue
			var s := Towns.volume(o)
			var genre := "ambulance" if o.get("ambulance", false) else ("epave" if o.get("epave", false) else "voiture")
			# "yaw" : son cap (l'avant regarde vers -z, tourné d'autant) ; "teinte" : sa carrosserie.
			_vehicules[VEHICULES + (zi + 1) * 1000 + oi] = {"type": genre, "size": s, "pos": Vector3((o["pos"] as Vector3).x, s.y / 2.0, (o["pos"] as Vector3).z),
				"yaw": PI / 2.0 + float(int(o["rot"])) * PI / 2.0 + float(o.get("cap", 0.0)), "teinte": int(o.get("teinte", 0))}
	return _vehicules


## Le numéro de la voiture dont le volume est centré là, ou -1.
static func vehicle_at(pos: Vector3) -> int:
	for key: int in vehicles():
		if (vehicles()[key]["pos"] as Vector3).distance_to(pos) < 0.05:
			return key
	return -1


## Le meuble (ou la voiture) qui porte ce numéro, s'il s'ouvre : {b, f, genre}, ou {}. Une
## voiture n'est dans aucun bâtiment : "b" est vide.
static func store_at(key: int) -> Dictionary:
	if key >= VEHICULES:
		if not vehicles().has(key):
			return {}
		return {"b": {}, "f": vehicles()[key], "genre": vehicles()[key]["type"]}
	var b := building(key / 100)
	if b.is_empty() or key < 0:
		return {}
	var meubles := furniture(b)
	var i := key % 100
	if i >= meubles.size():
		return {}
	var genre := Containers.genre(meubles[i])
	if genre == "":
		return {}
	return {"b": b, "f": meubles[i], "genre": genre}


## Butin présent à la création du monde, tiré une fois par l'hôte :
##   vue     : ce qui traîne à vue, sur les meubles et au sol : [{type, pos}] (+ "vente" dans un
##             commerce, "livre")
##   meubles : ce qui est rangé dans les meubles : numéro du meuble (store_key) ->
##             [{type, poche, x, y, rot}] (+ "vente") ; voir sim/containers.gd
## La plus grande partie est rangée : la nourriture au placard et au frigo, le linge dans
## l'armoire, les outils à l'établi. La maison des joueurs contient de quoi tenir une journée, pas plus.
static func initial_loot(graine := 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = graine * 31 + 7
	var vue := []
	var rangement := {}
	for b: Dictionary in buildings():
		var kind: String = b["kind"]
		var id := int(b["id"])
		var spots := loot_spots(b)
		var meubles := furniture(b)
		var boutique := is_shop(b)
		var types: Array = []
		if id == PLAYER_HOME:
			# Chez soi : un livre, une pomme et des allumettes sur la table ; le reste est rangé.
			var table := table_pos(b["c"])
			types = ["livre", "allumettes"]
			vue.append({"type": "pomme", "pos": _resting("pomme", Vector3(table.x, table.y * 2.0, table.z))})
			for i in meubles.size():
				var chez_soi: Array = {"placard": ["conserve", "pain", "couteau", "casserole"], "frigo": ["eau"]}.get(Containers.genre(meubles[i]), [])
				if not chez_soi.is_empty():
					rangement[store_key(id, i)] = Containers.pack_types(Containers.genre(meubles[i]), chez_soi)
		else:
			# Ce qu'on vient chercher est posé en évidence ; ailleurs, un endroit sur cinq
			# porte quelque chose (un sur trois dans un commerce).
			types = (BUTIN_SUR.get(kind, []) as Array).duplicate()
			var tables := loot_tables(b)
			var total := types.size()
			while types.size() < spots.size():
				var pose := rng.randf() < (0.34 if boutique else 0.2)
				types.append(_pick(tables[types.size()], rng) if pose else "")
				total += 1 if pose else 0
			for i in meubles.size():
				var genre := Containers.genre(meubles[i])
				if genre == "" or Containers.is_late(genre) or meubles[i].get("apres", false):
					continue    # dessous d'évier et de lit, frigos ajoutés : voir _late_loot
				var base: Array = BUTIN_PIECES[meubles[i]["butin"]] if meubles[i].has("butin") else BUTIN[kind]
				var contenu := Containers.fill(genre, base, rng, boutique)
				total += contenu.size()
				if not contenu.is_empty():
					rangement[store_key(id, i)] = contenu
			# Aucun bâtiment n'est vide, et un commerce montre toujours un peu de marchandise.
			var a_vue := types.size() - types.count("")
			for i in types.size():
				if types[i] == "" and (total < 4 or (boutique and a_vue < 2)):
					types[i] = _pick(tables[i], rng)
					total += 1
					a_vue += 1
		for i in mini(types.size(), spots.size()):
			if types[i] == "":
				continue
			var def := {"type": types[i], "pos": _resting(types[i], spots[i])}
			if boutique:
				def["vente"] = true
			vue.append(def)
	# La batte : par terre, juste à droite en entrant dans la maison en face de celle des joueurs.
	vue.append({"type": "batte", "pos": _resting("batte", Vector3(1.3, 0.0, 6.7))})
	# Le carnet du Dr Aubrac : une photocopie traîne chez un voisin, une autre à l'hôpital.
	vue.append({"type": "livre", "livre": "aubrac", "pos": _resting("livre", Vector3(-12.0, 0.0, 8.0))})
	# Une carte routière chez les joueurs, comme dans toutes les maisons.
	var chez_eux := building(PLAYER_HOME)
	vue.append({"type": "livre", "livre": "carte", "pos": _resting("livre", standing_spot(chez_eux, 5) + Vector3(1.6, 0.0, 0.0))})
	var hopital := nearest_building("hopital", Vector3(-1040, 0, 0))
	if not hopital.is_empty():
		vue.append({"type": "livre", "livre": "aubrac", "pos": _resting("livre", standing_spot(hopital, 1))})
	_late_loot(graine, rangement)
	return {"vue": vue, "meubles": rangement}


## Ce qui a été ajouté au jeu après coup se remplit par un tirage à part, pour que le reste du
## butin ne change pas : le dessous des éviers et des lits, les frigos des immeubles, les voitures.
static func _late_loot(graine: int, rangement: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = graine * 53 + 19
	for b: Dictionary in buildings():
		var id := int(b["id"])
		if id == PLAYER_HOME:
			continue    # chez soi, on sait ce qu'on a : rien de caché
		var meubles := furniture(b)
		for i in meubles.size():
			var genre := Containers.genre(meubles[i])
			if genre == "" or not (Containers.is_late(genre) or meubles[i].get("apres", false)) or meubles[i].get("tard", false):
				continue
			var base: Array = BUTIN_PIECES[meubles[i]["butin"]] if meubles[i].has("butin") else BUTIN[b["kind"]]
			var contenu := Containers.fill(genre, base, rng, is_shop(b))
			if not contenu.is_empty():
				rangement[store_key(id, i)] = contenu
	for key: int in vehicles():
		var contenu := Containers.fill(vehicles()[key]["type"], [], rng, false)
		if not contenu.is_empty():
			rangement[key] = contenu
	# Troisième tirage, pour ce qui est venu encore après ("tard") : le four des cuisinières.
	var tard := RandomNumberGenerator.new()
	tard.seed = graine * 59 + 23
	for b: Dictionary in buildings():
		var id := int(b["id"])
		if id == PLAYER_HOME:
			continue
		var meubles := furniture(b)
		for i in meubles.size():
			var genre := Containers.genre(meubles[i])
			if genre == "" or not meubles[i].get("tard", false):
				continue
			var base: Array = BUTIN_PIECES[meubles[i]["butin"]] if meubles[i].has("butin") else BUTIN[b["kind"]]
			var contenu := Containers.fill(genre, base, tard, is_shop(b))
			if not contenu.is_empty():
				rangement[store_key(id, i)] = contenu


## Ce qui traîne à vue à la création du monde : [{type, pos}] (voir initial_loot).
static func initial_items(graine := 0) -> Array:
	return initial_loot(graine)["vue"]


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
